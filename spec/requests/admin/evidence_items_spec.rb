require "rails_helper"

RSpec.describe "Admin evidence items", type: :request do
  fixtures :accounts, :users, :pilot_profiles, :competitor_programs, :evidence_items

  let(:profile) { pilot_profiles(:default_profile) }

  describe "POST /admin/pilot_profiles/:pilot_profile_id/evidence_items" do
    context "as an admin" do
      before { sign_in_as(users(:admin_user)) }

      it "records permissioned evidence without fetching its URL" do
        expect {
          post admin_pilot_profile_evidence_items_path(profile), params: {
            evidence_item: {
              competitor_program_id: competitor_programs(:alpha).id,
              source_url: "https://archive.example/email-123",
              comparison_url: "https://archive.example/email-100",
              captured_at: "2026-08-10T14:00:00Z",
              observation: "The welcome series added a second educational message.",
              collection_method: "customer_forward"
            }
          }
        }.to change(profile.account.evidence_items, :count).by(1)

        expect(response).to redirect_to(admin_pilot_profile_path(profile))
      end

      it "rejects a competitor from another account" do
        expect {
          post admin_pilot_profile_evidence_items_path(profile), params: {
            evidence_item: valid_attributes.merge(
              competitor_program_id: competitor_programs(:other_program).id
            )
          }
        }.not_to change(EvidenceItem, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "rejects an unpermissioned source method" do
        expect {
          post admin_pilot_profile_evidence_items_path(profile), params: {
            evidence_item: valid_attributes.merge(collection_method: "automated_signup")
          }
        }.not_to change(EvidenceItem, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("is not a permitted collection method")
      end
    end

    context "as a guest" do
      it "redirects away from evidence intake" do
        post admin_pilot_profile_evidence_items_path(profile)

        expect(response).to have_http_status(:redirect)
      end
    end
  end

  describe "PATCH /admin/pilot_profiles/:pilot_profile_id/evidence_items/:id" do
    it "updates evidence through the profile account scope" do
      sign_in_as(users(:admin_user))
      evidence = evidence_items(:welcome_change)

      patch admin_pilot_profile_evidence_item_path(profile, evidence), params: {
        evidence_item: { observation: "Updated observation" }
      }

      expect(response).to redirect_to(admin_pilot_profile_path(profile))
      expect(evidence.reload.observation).to eq("Updated observation")
    end
  end

  def valid_attributes
    {
      competitor_program_id: competitor_programs(:alpha).id,
      source_url: "https://archive.example/email-456",
      captured_at: "2026-08-10T14:00:00Z",
      observation: "The welcome sequence changed.",
      collection_method: "public_archive"
    }
  end
end
