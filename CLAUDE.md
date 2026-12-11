# Wazowski

## About this library

- Wazowski observes changes on Active Record models (`Wazowski::Observer`, `observable`, `depends_on`, `handler`) and runs the handlers on insert, update or delete of the attributes they depend on, per transaction. `README.md` describes it.
- It is used from git `main`, so what is pushed to `main` is what users get at their next `bundle update wazowski`: a breaking change to the public API is called out in the commit. The public API is `Wazowski::Observer` (`observable`, `depends_on`, `handler`) and `Wazowski::ConfigurationError`; everything else is a private constant (`private_constant` at the end of `lib/wazowski.rb`) and can change freely.
- `Wazowski::VERSION` is the only readable sign of a change in an app's `Gemfile.lock`, since apps pin a git revision. Changes go under `## Unreleased` in `CHANGELOG.md`; a commit that breaks the public API or raises the Ruby or Rails floor also bumps the minor version (`lib/wazowski/version.rb` and `Gemfile.lock`) and renames that heading to the new version.
- Layout: a plain gem at the root (`wazowski.gemspec`, `lib/`, `test/`), with its own `Gemfile` and committed `Gemfile.lock`, and the Ruby in `.ruby-version`. The root `Gemfile.lock` covers the newest supported Rails minor; any older minor the gemspec still allows gets a Gemfile in `gemfiles/` and a step of its own in `config/ci.rb` (written as the commented example there shows), so `bin/ci` runs them all.
- The gemspec caps Active Record at the newest minor `bin/ci` has passed on (`< 8.2`), because `run: :before_commit` relies on Active Record's undocumented model-level `before_commit` callback (`Wazowski::ActiveRecordAdapter.before_commit_hook`). To support a new Rails: raise the cap, update the root `Gemfile.lock` to the new minor, give the previous minor a gemfile in `gemfiles/` and a step in `config/ci.rb` if the floor still allows it, and commit only once `bin/ci` passes.
- In a Rails app, `Wazowski::Railtie` (`lib/wazowski/railtie.rb`) loads every observer under `app/observers` on each `to_prepare`. `test/railtie_test.rb` boots the Rails app in `test/fixtures/rails_app` in a process of its own to cover it.
- The tests need Postgres (thread-safety tests use a real connection pool): the database the `WAZOWSKI_PG_*` variables in `.env` name.

## Running it

- Full verification: `bin/ci` (steps in `config/ci.rb`): the test suite on each supported Rails.
- Tests: `bundle exec rake test`.
- Coverage: `bin/coverage` runs the suite with SimpleCov and leaves the report in `coverage/.resultset.json`.
- A second checkout for an isolated run: `bin/setup-worktree DIR --id ID [--provision]`, which gives it a database of its own (`wazowski_ID`).
