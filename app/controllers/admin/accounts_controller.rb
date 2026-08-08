# frozen_string_literal: true

module Admin
  class AccountsController < BaseController
    def index
      sort_state = Account.sort_state(params)

      @accounts = Account.sorted_by(params).page(params[:page]).per(20)

      @sort_column = sort_state[:column]
      @sort_direction = sort_state[:direction]
    end

    def show
      @account = Account.find(params[:id])
    end

    def edit
      @account = Account.find(params[:id])
    end

    def update
      @account = Account.find(params[:id])
      if @account.update(account_params)
        redirect_to admin_account_path(@account), notice: "Account updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @account = Account.find(params[:id])
      if @account.destroy
        redirect_to admin_accounts_path, notice: "Account deleted."
      else
        # dependent: :restrict_with_error — accounts with users refuse to delete.
        redirect_to admin_account_path(@account),
          alert: @account.errors.full_messages.to_sentence
      end
    end

    private

    def account_params
      params.require(:account).permit(:name)
    end
  end
end
