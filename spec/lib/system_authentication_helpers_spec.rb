# frozen_string_literal: true

require "rails_helper"

RSpec.describe SystemAuthenticationHelpers do
  include SystemAuthenticationHelpers
  fixtures :accounts, :users

  let(:user) { users(:admin_user) }
  let(:server) { instance_double(Capybara::Server, host: "127.0.0.1") }
  let(:page) { instance_double(Capybara::Session, server: server, driver: driver) }
  let(:attributes) { { domain: server.host, path: "/", httponly: true, samesite: "Lax" } }

  def verify_cookie(value)
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar[:session_id] = Rack::Utils.unescape(value)
    expect(jar.signed[:session_id]).to eq(user.sessions.order(:created_at).last.id)
  end

  context "when the driver exposes set_cookie" do
    let(:driver) { instance_double(Class.new { def set_cookie(name, value, options); end }) }

    it "installs one signed cookie before loading the requested page" do
      expect(driver).to receive(:set_cookie).once.ordered do |name, value, options|
        expect(name).to eq("session_id")
        expect(options).to eq(attributes)
        verify_cookie(value)
      end
      expect(page).to receive(:visit).with("/admin").ordered
      expect { sign_in_as(user, path: "/admin") }.to change(user.sessions, :count).by(1)
    end
  end

  context "when the driver exposes only browser.cookies" do
    let(:cookies) { instance_double(Class.new { def set(options); end }) }
    let(:driver) { Struct.new(:browser).new(Struct.new(:cookies).new(cookies)) }

    it "installs the same signed cookie through the browser jar before reloading" do
      expect(cookies).to receive(:set).once.ordered do |options|
        expect(options.except(:value)).to eq(attributes.merge(name: "session_id"))
        verify_cookie(options.fetch(:value))
      end
      expect(page).to receive(:visit).with("/").ordered
      expect { sign_in_as(user, path: "/") }.to change(user.sessions, :count).by(1)
    end
  end
end
