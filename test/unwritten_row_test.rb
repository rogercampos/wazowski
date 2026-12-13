require "test_helper"

# A save whose statement touches no row (the row was deleted by someone else
# after it was loaded) gets no after_commit callback from Active Record. Its
# changes still belong to its own transaction, and are handled when it commits.
class UnwrittenRowTest < BaseTest
  def setup
    super
    Tally.create!
  end

  test "an update that touches no row is handled when its own transaction commits" do
    entry = Entry.create!(amount: 1)
    Entry.where(id: entry.id).delete_all

    entry.update!(amount: 3)
    assert_equal [[entry, :insert, false], [entry, :update, false]], StubReceiver.data[:after_commit]

    other = Entry.create!(amount: 5)
    assert_equal [[other, :insert, false]], StubReceiver.data[:after_commit].drop(2)
  end

  test "a destroy that touches no row is handled when its own transaction commits" do
    entry = Entry.create!(amount: 1)
    Entry.where(id: entry.id).delete_all

    entry.destroy!
    assert_equal [[entry, :insert, false], [entry, :delete, false]], StubReceiver.data[:after_commit]

    other = Entry.create!(amount: 5)
    assert_equal [[other, :insert, false]], StubReceiver.data[:after_commit].drop(2)
  end
end
