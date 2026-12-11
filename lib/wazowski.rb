# frozen_string_literal: true

require 'active_support/concern'
require 'active_record'

require "wazowski/version"
require 'wazowski/active_record_adapter'
require 'wazowski/railtie' if defined?(Rails::Railtie)

module Wazowski
  # The public API is Observer (with observable, depends_on and handler) and
  # ConfigurationError. Everything else is internal and private, and may change
  # without notice.
  ConfigurationError = Class.new(StandardError)

  class Observer
    class << self
      # `run:` is when the handlers run: :after_commit (the default), once the
      # transaction has committed, or :before_commit, inside it, just before it
      # commits. Use :before_commit for derived data that has to be written in
      # the same transaction as the change it derives from, so that nobody can
      # read the change without it.
      def observable(name, run: :after_commit, &block)
        node = Node.new("#{self.name || object_id}/#{name}", self, block, run: run)
        Registry.add(node)
        ActiveRecordAdapter.register_node(node.name, node.dependants)
      end
    end
  end

  # Every observable defined, by id. The adapter keeps ids and looks the nodes
  # up when it needs them, so that redefining an observable (code reloading)
  # replaces it. A reloaded observer is a new class, so a second observable of
  # the same name in the same class is a mistake: its node would take over the
  # tracking of the first one.
  module Registry
    @nodes = {}

    def self.add(node)
      existing = @nodes[node.name]
      if existing&.observer_klass.equal?(node.observer_klass)
        raise ConfigurationError, "#{node.observer_klass} already defines observable #{node.name.split('/', 2).last}"
      end

      @nodes[node.name] = node
    end

    def self.find(node_id)
      @nodes.fetch(node_id)
    end
  end

  # What an `observable` block runs on: it exposes only the DSL, depends_on and
  # handler, and fills in the dependencies and handlers of the node it is given.
  class Definition
    def initialize(depends_on, handlers)
      @depends_on = depends_on
      @handlers = handlers
    end

    def depends_on(klass, *attrs)
      if attrs.empty?
        raise ConfigurationError, 'Must depend on some attributes. You can also use `:none` and `:any`'
      end

      unless attrs.all? { |attr| attr.is_a?(Symbol) || attr.is_a?(String) }
        raise ConfigurationError, "Attributes of #{klass} must be given as symbols or strings, got #{attrs.inspect}"
      end

      # "name" and :name are the same attribute, and "any" is :any.
      attrs = (@depends_on[klass] ||= []).concat(attrs.map(&:to_sym))
      attrs.uniq!

      if attrs.size > 1 && attrs.intersect?(%i[none any])
        raise ConfigurationError, "`:none` and `:any` cannot be combined with other attributes of #{klass}"
      end
    end

    def handler(klass, only: nil, &block)
      raise ConfigurationError, "Already defined handler for #{klass}" if @handlers[klass]
      raise ConfigurationError, "The handler for #{klass} needs a block" unless block

      events = only.nil? ? Node::EVENTS : Array(only)
      if events.empty? || !(events - Node::EVENTS).empty?
        raise ConfigurationError, "only: must be one or more of #{Node::EVENTS.inspect}, got #{only.inspect}"
      end

      @handlers[klass] = { block: block, only: events }
    end
  end

  class Node
    TIMINGS = %i[after_commit before_commit].freeze
    EVENTS = %i[insert update delete].freeze

    attr_reader :name, :timing, :observer_klass

    def initialize(name, klass, block, run: :after_commit)
      raise ConfigurationError, "run: must be one of #{TIMINGS.inspect}" unless TIMINGS.include?(run)

      @name = name
      @observer_klass = klass
      @timing = run
      @depends_on = {}
      @handlers = {}
      Definition.new(@depends_on, @handlers).instance_eval(&block)
      validate!
    end

    def dependants
      @depends_on
    end

    def inspect
      "<Wazowski::Node #{@name}>"
    end

    # The handler for klass or, failing that, for the closest class it inherits from.
    def lookup_handler(klass)
      handler_klass = klass
      handler_klass = handler_klass.superclass until handler_klass.nil? || @handlers.key?(handler_klass)

      if handler_klass.nil?
        raise(ConfigurationError, "Cannot run handler for klass #{klass}, it has been never "\
                                  'registered! Check your definitions.')
      end

      @handlers[handler_klass]
    end

    # Runs the handlers over the changes of one transaction, all with the same
    # new instance of the observer class as context. The context is local to
    # the call: the node is shared by every thread.
    def run(changes)
      context = @observer_klass.new

      changes.each do |change_type, klass, object, changeset|
        handler = lookup_handler(klass)
        next unless handler[:only].include?(change_type)

        context.instance_exec(object, change_type, changeset || {}, &handler[:block])
      end
    end

    private

    # Mistakes in the definition would otherwise only show up later, once some
    # transaction commits.
    def validate!
      raise ConfigurationError, "#{@name} must depend on something, use `depends_on`" if @depends_on.empty?

      @depends_on.each_key { |klass| lookup_handler(klass) }

      @handlers.each_key do |klass|
        next if @depends_on.each_key.any? { |dependant| dependant <= klass }

        raise ConfigurationError, "#{@name} has a handler for #{klass} but does not depend on it"
      end
    end
  end

  private_constant :Registry, :Definition, :Node, :ActiveRecordAdapter
  private_constant :Railtie if defined?(Railtie)
end
