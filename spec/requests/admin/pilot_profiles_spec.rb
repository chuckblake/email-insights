require "rails_helper"

RSpec.describe "Admin pilot profiles", type: :request do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items

  let(:profile) { pilot_profiles(:default_profile) }

  context "as an admin" do
    before { sign_in_as(users(:admin_user)) }

    it "lists the pilot accounts" do
      get admin_pilot_profiles_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(profile.account.name)
    end

    it "shows lifecycle context, watchlist, and permissioned evidence" do
      get admin_pilot_profile_path(profile)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Welcome")
      expect(response.body).to include(competitor_programs(:alpha).name)
      expect(response.body).to include(evidence_items(:welcome_change).observation)
    end

    it "updates normalized lifecycle context" do
      patch admin_pilot_profile_path(profile), params: {
        pilot_profile: {
          lifecycle_lead_email: "new-lead@example.com",
          lifecycle_flows_text: "Welcome\nPost-purchase\nWelcome",
          priorities_text: "Increase repeat purchase",
          constraints_text: "No discounts\nOne live test",
          preferred_metrics_text: "Repeat purchase rate"
        }
      }

      expect(response).to redirect_to(admin_pilot_profile_path(profile))
      expect(profile.reload.lifecycle_flows).to eq([ "Welcome", "Post-purchase" ])
      expect(profile.priorities).to eq([ "Increase repeat purchase" ])
    end

    it "captures pilot closeout intent" do
      patch admin_pilot_profile_path(profile), params: {
        pilot_profile: { paid_or_budgeted: "1", asked_to_continue: "1" }
      }

      expect(profile.reload).to be_paid_or_budgeted
      expect(profile).to be_asked_to_continue
    end

    it "adds and deactivates account-scoped competitor programs" do
      alpha = competitor_programs(:alpha)

      expect {
        patch admin_pilot_profile_path(profile), params: {
          pilot_profile: {
            competitor_programs: {
              "0" => { id: alpha.id, name: alpha.name, active: "0" },
              "1" => { name: "Zeta Commerce", active: "1", source_notes: "Customer approved" }
            }
          }
        }
      }.to change(profile.account.competitor_programs, :count).by(1)

      expect(response).to redirect_to(admin_pilot_profile_path(profile))
      expect(alpha.reload).not_to be_active
      expect(profile.account.competitor_programs.find_by!(name: "Zeta Commerce")).to be_active
    end

    it "cannot update a competitor from another account" do
      other = competitor_programs(:other_program)

      patch admin_pilot_profile_path(profile), params: {
        pilot_profile: {
          competitor_programs: {
            "0" => { id: other.id, name: "Cross-tenant edit", active: "0" }
          }
        }
      }

      expect(response).to have_http_status(:unprocessable_content)
      expect(other.reload.name).to eq("Other Brand")
      expect(other).to be_active
    end
  end

  context "as a regular user" do
    it "denies access" do
      sign_in_as(users(:regular_user))

      get admin_pilot_profiles_path

      expect(response).to redirect_to(root_path)
    end
  end

  context "as a guest" do
    it "redirects away from the pilot" do
      get admin_pilot_profiles_path

      expect(response).to have_http_status(:redirect)
    end
  end
end
