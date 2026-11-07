# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    before_action :set_user, only: %i[show toggle_admin]

    def index
      users = User.all.order(created_at: :desc)

      if params[:q].present?
        users = users.search(params[:q])
      end

      if params[:role] == "admin"
        users = users.admins
      elsif params[:role] == "regular"
        users = users.regular
      end

      @pagination = Pagination.new(users, page: params[:page], per_page: 20)
      @users = @pagination.records
    end

    def show
      @transactions_count = @user.transactions.count
      @recurrences_count = @user.recurrences.not_deleted.count
      @total_income = @user.transactions.where(transaction_type: "income").sum(:amount)
      @total_expense = @user.transactions.where(transaction_type: "expense").sum(:amount)
      @balance = @total_income - @total_expense
      @recent_transactions = @user.transactions.order(occurred_at: :desc).limit(10)
      @recurrences = @user.recurrences.not_deleted.order(created_at: :desc).limit(10)
    end

    def toggle_admin
      if @user == Current.user && @user.admin?
        redirect_back fallback_location: admin_users_path, alert: I18n.t("flash.admin.users.cannot_revoke_own_admin", default: "Você não pode revogar seu próprio privilégio de administrador.")
        return
      end

      new_admin_state = !@user.admin?
      @user.update!(admin: new_admin_state)

      action_label = new_admin_state ? "promovido a Administrador" : "alterado para Usuário comum"
      redirect_back fallback_location: admin_users_path, notice: I18n.t("flash.admin.users.status_updated", name: @user.name, action: action_label, default: "Usuário #{@user.name} foi #{action_label} com sucesso.")
    end

    private

    def set_user
      @user = User.find(params[:id])
    end
  end
end
