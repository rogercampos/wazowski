# Verification steps for the whole repo. Run them with `bin/ci`.
#
# The gemspec caps Active Record at the newest minor these steps run on (see
# Wazowski::ActiveRecordAdapter.before_commit_hook). The root Gemfile.lock covers
# that newest minor. To support a new Rails, raise the cap and update the root
# Gemfile.lock to it; if the floor still allows the previous minor, give it a
# gemfile in gemfiles/ (pinning activerecord and activesupport to "~> 8.1.0",
# then `eval_gemfile "../Gemfile"`) and a step of its own, written like this:
#
#   # Without the environment bin/ci's own bundler/setup exports (BUNDLE_LOCKFILE
#   # among it), which would resolve this Rails into the root Gemfile.lock.
#   Bundler.with_unbundled_env do
#     step "Tests: Rails 8.1", "env", "BUNDLE_GEMFILE=gemfiles/8.1.gemfile", "bundle", "exec", "rake", "test"
#   end

CI.run "Wazowski CI", "Tests" do
  step "Tests: Rails 8.1", "bundle", "exec", "rake", "test"

  if success?
    step "Signoff: All systems go. Ready for merge.", "echo", "The gem is in good shape."
  else
    failure "Signoff: Failed. Do not merge.", "Fix the issues above and run bin/ci again."
  end
end
