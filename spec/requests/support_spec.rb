require "rails_helper"

RSpec.describe "Support & Getting started", type: :request do
  fixtures :accounts, :users

  before { sign_in_as(users(:regular_user)) }

  it "renders the support manual with every nav anchor present" do
    get support_path

    expect(response).to have_http_status(:ok)
    response.body.scan(/href="#([a-z-]+)"/).flatten.uniq.each do |anchor|
      expect(response.body).to include("<section id=\"#{anchor}\""),
        "support nav links to ##{anchor} but no section defines it"
    end
  end

  it "renders the getting started checklist" do
    get getting_started_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Getting started")
  end
end
