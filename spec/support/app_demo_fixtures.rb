RSpec.configure do |config|
  config.include ActiveRecord::TestFixtures

  config.before(:all) do
    self.class.set_fixture_class app_demo_messages: AppDemo::Message
  end
end
