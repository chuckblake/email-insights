require "rails_helper"

RSpec.describe "Admin::InviteCodes", type: :request do
  fixtures :accounts, :users, :invite_codes

  let(:admin) { users(:admin_user) }
  let(:regular) { users(:regular_user) }
  let(:active_code) { invite_codes(:active_code) }

  describe "authorization" do
    context "as a guest" do
      it "redirects away from the index" do
        get admin_invite_codes_path
        expect(response).to have_http_status(:redirect)
      end
    end

    context "as a regular user" do
      before { sign_in_as(regular) }

      it "redirects away from the index" do
        get admin_invite_codes_path
        expect(response).to have_http_status(:redirect)
      end
    end
  end

  context "as an admin" do
    before { sign_in_as(admin) }

    describe "GET /admin/invite_codes" do
      it "renders the index" do
        get admin_invite_codes_path
        expect(response).to have_http_status(:ok)
      end

      it "shows the active code" do
        get admin_invite_codes_path
        expect(response.body).to include(active_code.code)
      end

      it "filters by status" do
        get admin_invite_codes_path, params: { statuses: [ "consumed" ] }
        expect(response.body).to include(invite_codes(:spent_code).code)
        expect(response.body).not_to include(active_code.code)
      end

      it "searches by code" do
        get admin_invite_codes_path, params: { search: active_code.code }
        expect(response.body).to include(active_code.code)
      end
    end

    describe "GET /admin/invite_codes/:id" do
      it "renders the show page" do
        get admin_invite_code_path(active_code)
        expect(response).to have_http_status(:ok)
      end
    end

    describe "GET /admin/invite_codes/new" do
      it "renders the new form" do
        get new_admin_invite_code_path
        expect(response).to have_http_status(:ok)
      end
    end

    describe "POST /admin/invite_codes" do
      it "creates a code" do
        expect {
          post admin_invite_codes_path, params: { invite_code: { label: "fresh" } }
        }.to change(InviteCode, :count).by(1)
      end

      it "assigns created_by_user to the current admin" do
        post admin_invite_codes_path, params: { invite_code: { label: "fresh" } }
        expect(InviteCode.last.created_by_user).to eq(admin)
      end

      it "redirects to the show page" do
        post admin_invite_codes_path, params: { invite_code: { label: "fresh" } }
        expect(response).to redirect_to(admin_invite_code_path(InviteCode.last))
      end

      it "renders new with 422 on invalid params" do
        post admin_invite_codes_path, params: { invite_code: { expires_at: 1.day.ago } }
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    describe "PATCH /admin/invite_codes/:id" do
      it "updates the label" do
        patch admin_invite_code_path(active_code), params: { invite_code: { label: "renamed" } }
        expect(active_code.reload.label).to eq("renamed")
      end
    end

    describe "DELETE /admin/invite_codes/:id" do
      it "destroys the code" do
        expect {
          delete admin_invite_code_path(active_code)
        }.to change(InviteCode, :count).by(-1)
      end
    end
  end
end
