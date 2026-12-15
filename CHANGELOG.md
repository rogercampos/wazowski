# Changelog

## Unreleased

- An `observable` block runs on an object that has only `depends_on` and `handler`, instead of on the internal node
  that also runs the handlers, so the block can no longer reach the node's runtime methods (`run`, `dependants`, …).
- Two observables with the same name in one observer class raise `Wazowski::ConfigurationError` when the class is
  loaded. The second used to replace the first silently, taking over its tracking: its handler ran for the first one's
  changes, or a `ConfigurationError` was raised at commit time for a model it did not observe.
- Fix: after-commit handlers run when the transaction commits, from `ActiveRecord::Transaction#after_commit`, instead
  of from the after_commit callback of the observed models. Active Record skips that callback for a record whose
  `UPDATE` or `DELETE` touched no row (the row was deleted after it was loaded), so the change it reported stayed on
  the connection and was handled in whichever transaction next committed an observed record on it. After-commit
  handlers now run after the models' own after_commit callbacks of the transaction, not among them.
- Fix: a record updated and then deleted in the same transaction reports the delete with the changeset of its updates
  (`{ attr => [value before the transaction, value when deleted] }`) instead of `{}`. The record holds the values it was
  deleted with, so a handler had no way to know the values that were committed, and one keeping a counter by them
  decremented the wrong one. Handlers that ignore `changes` on delete are unaffected.

## 0.5.0

- Requires Ruby 4.0+ and Rails (Active Record and Active Support) 8.1. Ruby 3.3 and 3.4 and Rails 8.0 are no longer
  supported or tested.
- A Railtie loads every observer under `app/observers` at boot and after every code reload, so apps no longer list
  their observers in a `to_prepare` initializer, and an observer added there can't be left out by mistake. Observers
  elsewhere still need loading by hand.
- Active Record and Active Support are capped below 8.2. `run: :before_commit` relies on Active Record's undocumented
  model-level `before_commit` callback, so each new Rails minor is allowed only once the test suite has passed on it.
- Pending changes are kept by the adapter, per connection, instead of in instance variables of each record, and each
  change goes only to the timing of the node that observes it: a save observed only by `run: :before_commit` nodes no
  longer builds a changeset for after-commit handlers that is then thrown away. Observed models no longer get
  `__wazowski_*` methods.
- The public API is `Wazowski::Observer` (`observable`, `depends_on`, `handler`) and `Wazowski::ConfigurationError`.
  The rest is now private: `Wazowski::Node` and `Wazowski::ActiveRecordAdapter` are private constants, and
  `Wazowski::Config`, `Wazowski::Observable`, `Wazowski::NoSuchNode`, `Wazowski.find_node` and `Wazowski.run_handlers`
  are gone. The README no longer documents an adapter API.
- Fix: a record saved more than once in a transaction reports the attribute's value from before the transaction as the
  old value also when that value was `nil` (a later save used to replace it with its own old value).

## 0.4.0

- Requires Ruby 3.3+ and Rails 8.0+. Tested on Ruby 3.3, 3.4 and 4.0.
- `run: :before_commit` option on `observable`, to run handlers inside the transaction.
- Definitions are validated when loaded: observed models without a handler, handlers without an observed model,
  `:any`/`:none` mixed with attributes and unknown `only:` events raise `Wazowski::ConfigurationError`.
  `handler` takes `only:` as a keyword, so unknown options raise `ArgumentError`.
- Fix: changes are tracked per connection of the observed model. A commit on another database no longer runs the
  handlers of a transaction still open on the primary one.
- Fix: two instances of the same row changed in one transaction both report their changes, and a rollback forgets
  the changes of all of them (they used to leak into a later commit).
- Fix: observing an STI subclass no longer observes its parent (saving the parent raised `ConfigurationError`), and
  observing a parent after its subclass no longer raises a class variable error.
- Fix: handlers of concurrent transactions no longer share their observer instance across threads.
- Removed `Node#wrapping` and `Node#after_commit_on_{create,update,delete}`, replaced by `Node#run`.
