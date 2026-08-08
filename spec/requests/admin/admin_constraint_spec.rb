require "rails_helper"

# AdminConstraint (defined in config/routes.rb) gates engine mounts
# (/jobs, /railspress) on the STAFF flag — not the role enum.
#
# The class only exists once routes have been loaded, so this spec describes
# it by name and forces route loading before touching the constant.
RSpec.describe "AdminConstraint" do
  fixtures :accounts, :users

  before(:all) { Rails.application.reload_routes! unless defined?(AdminConstraint) }

  subject(:constraint) { AdminConstraint }

  def request_for(session_record)
    ActionDispatch::TestRequest.create.tap do |request|
      request.cookie_jar.signed[:session_id] = session_record.id if session_record
    end
  end

  it "matches a session belonging to a staff user" do
    session = users(:admin_user).sessions.create!
    expect(constraint.matches?(request_for(session))).to be true
  end

  it "does not match an admin-role user without staff" do
    users(:regular_user).update!(role: :admin, staff: false)
    session = users(:regular_user).sessions.create!

    expect(constraint.matches?(request_for(session))).to be false
  end

  it "matches a staff user regardless of role" do
    users(:regular_user).update!(role: :user, staff: true)
    session = users(:regular_user).sessions.create!

    expect(constraint.matches?(request_for(session))).to be true
  end

  it "does not match a regular user" do
    session = users(:regular_user).sessions.create!
    expect(constraint.matches?(request_for(session))).to be false
  end

  it "does not match without a session cookie" do
    expect(constraint.matches?(request_for(nil))).to be false
  end
end
