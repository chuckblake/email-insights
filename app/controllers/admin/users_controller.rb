# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    def index
      sort_state = User.sort_state(params)

      @users = User.search(params[:search])
                    .filter_by(params)
                    .sorted_by(params)
                    .page(params[:page]).per(20)

      @sort_column = sort_state[:column]
      @sort_direction = sort_state[:direction]
    end

    def show
      @user = User.find(params[:id])
    end

    def new
      @user = User.new
    end

    def create
      @user = User.create_with_account(user_params)
      if @user.persisted?
        redirect_to admin_user_path(@user), notice: "User created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
      @user = User.find(params[:id])
    end

    def update
      @user = User.find(params[:id])
      params_to_update = user_params
      params_to_update = params_to_update.except(:password, :password_confirmation) if params_to_update[:password].blank?
      if @user.update(params_to_update)
        redirect_to admin_user_path(@user), notice: "User updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def search
      @users = User.search(params[:q]).limit(10)
    end

    def destroy
      @user = User.find(params[:id])
      @user.destroy
      redirect_to admin_users_path, notice: "User deleted."
    end

    private

    def user_params
      permitted = params.require(:user).permit(:email_address, :first_name, :last_name, :role, :staff, :account_id, :password, :password_confirmation)
      # Staff cannot change their own staff bit — prevents accidental
      # self-demotion (locking yourself out of this very controller).
      permitted = permitted.except(:staff) if params[:id].present? && params[:id].to_s == Current.true_user&.id.to_s
      permitted
    end
  end
end
