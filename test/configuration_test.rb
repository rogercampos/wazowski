require "test_helper"

class ConfigurationTest < BaseTest
  def define(&block)
    Class.new(Wazowski::Observer) { observable(:config_test, &block) }
  end

  def assert_configuration_error(message, &block)
    error = assert_raises(Wazowski::ConfigurationError) { define(&block) }
    assert_match message, error.message
  end

  test "a dependency without a handler is an error" do
    assert_configuration_error(/has no handler|never registered/) { depends_on Task, :name }
  end

  test "a handler without a dependency is an error" do
    assert_configuration_error(/does not depend on it/) do
      depends_on Task, :name
      handler(Task) {}
      handler(Comment) {}
    end
  end

  test "an observable that depends on nothing is an error" do
    assert_configuration_error(/must depend on something/) {}
  end

  test "a handler for a parent of the dependency runs for the dependency's changes" do
    runs = []
    define do
      depends_on Car, :name
      handler(Vehicle) { |*change| runs << change }
    end

    car = Car.create!(name: "a")

    assert_equal [[car, :insert, {}]], runs
  end

  test ":any cannot be combined with attributes" do
    assert_configuration_error(/cannot be combined/) do
      depends_on Task, :any, :name
      handler(Task) {}
    end
  end

  test ":none cannot be combined with attributes over several depends_on" do
    assert_configuration_error(/cannot be combined/) do
      depends_on Task, :none
      depends_on Task, :name
      handler(Task) {}
    end
  end

  test "an unknown event in only: is an error" do
    assert_configuration_error(/only: must be/) do
      depends_on Task, :name
      handler(Task, only: :create) {}
    end
  end

  test "a dependency on no attributes is an error" do
    assert_configuration_error(/Must depend on some attributes/) do
      depends_on Task
      handler(Task) {}
    end
  end

  test "a second handler for the same class is an error" do
    assert_configuration_error(/Already defined handler for Task/) do
      depends_on Task, :name
      handler(Task, only: :insert) {}
      handler(Task, only: :update) {}
    end
  end

  test "a handler without a block is an error" do
    assert_configuration_error(/needs a block/) do
      depends_on Task, :name
      handler(Task)
    end
  end

  test "a second observable with the same name in the same class is an error" do
    observer = Class.new(Wazowski::Observer) do
      observable(:counts) do
        depends_on Task, :name
        handler(Task) {}
      end
    end

    error = assert_raises(Wazowski::ConfigurationError) do
      observer.observable(:counts) do
        depends_on Comment, :name
        handler(Comment) {}
      end
    end
    assert_match(/already defines observable counts/, error.message)
  end

  # As code reloading does: a new class with the same name.
  test "an observable redefined by another class with the same name replaces the first" do
    model = page_model
    runs = []

    2.times do |i|
      Class.new(Wazowski::Observer) do
        def self.name
          "ReloadedObserver"
        end

        observable(:counts) do
          depends_on model, :title
          handler(model) { runs << i }
        end
      end
    end

    model.create!(title: "Hello")

    assert_equal [1], runs
  end

  # A model of its own for each test, so that what it observes reaches no
  # other test.
  def page_model
    Class.new(ActiveRecord::Base) do
      self.table_name = "pages"
      alias_attribute :heading, :title

      def self.name
        "Article"
      end
    end
  end

  def observe(model, *attrs, &block)
    Class.new(Wazowski::Observer) do
      observable(:attributes_test) do
        depends_on model, *attrs
        handler(model, &block)
      end
    end
  end

  test "an attribute the model does not have is an error the first time a record is saved" do
    model = page_model
    observe(model, :title, :titel) {}

    error = assert_raises(Wazowski::ConfigurationError) { model.create!(title: "Hello") }
    assert_match(/attributes_test depends on Article#titel, which is not an attribute of Article/, error.message)
  end

  test "an attribute given as a string is the same as one given as a symbol" do
    model = page_model
    changesets = []
    observe(model, "title", :title, "heading") { |_, change_type, changeset| changesets << changeset if change_type == :update }

    page = model.create!(title: "Hello")
    page.update!(title: "Bye")

    assert_equal [{ title: ["Hello", "Bye"], heading: ["Hello", "Bye"] }], changesets
  end

  test "\"any\" given as a string observes any attribute" do
    model = page_model
    changesets = []
    observe(model, "any") { |_, change_type, changeset| changesets << changeset if change_type == :update }

    page = model.create!(title: "Hello")
    page.update!(body: "Text")

    assert_equal [{ body: [nil, "Text"] }], changesets
  end

  test "an attribute that is neither a symbol nor a string is an error" do
    assert_configuration_error(/must be given as symbols or strings/) do
      depends_on Task, nil
      handler(Task) {}
    end
  end

  test "the observable block reaches only depends_on and handler" do
    error = assert_raises(NameError) do
      define do
        depends_on Task, :name
        handler(Task) {}
        dependants
      end
    end
    assert_match(/dependants/, error.message)
  end
end
