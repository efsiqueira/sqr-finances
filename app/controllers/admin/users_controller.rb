# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    before_action :set_user, only: %i[show toggle_admin update]

    def index
      users = User.includes(:plan).order(created_at: :desc)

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
      user_ids = @users.map(&:id)
      @transactions_counts = Transaction.where(user_id: user_ids).group(:user_id).count
      @recurrences_counts = Recurrence.not_deleted.where(user_id: user_ids).group(:user_id).count
    end

    def show
      load_user_metrics
      @available_plans = Plan.order(:price_cents)
    end

    def update
      if params[:reset_features].present?
        @user.update!(custom_features: {})
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.features_reset", default: "Funcionalidades restauradas para os padrões do plano com sucesso.")
        return
      end

      user_attributes = {}
      user_attributes[:plan_id] = user_params[:plan_id] if user_params[:plan_id].present?

      if user_params[:custom_features_enabled] == "1"
        selected_features = Array(user_params[:features]).map(&:to_s)
        user_attributes[:custom_features] = Plan::AVAILABLE_FEATURES.index_with do |feature|
          selected_features.include?(feature)
        end
      elsif user_params[:custom_features_enabled] == "0"
        user_attributes[:custom_features] = {}
      elsif user_params[:custom_features].present?
        user_attributes[:custom_features] = user_params[:custom_features]
      end

      if @user.update(user_attributes)
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.plan_updated", default: "Plano e funcionalidades atualizados com sucesso.")
      else
        load_user_metrics
        @available_plans = Plan.order(:price_cents)
        render :show, status: :unprocessable_content
      end
    end

    def toggle_admin
      if @user == Current.user && @user.admin?
        redirect_back fallback_location: admin_users_path, alert: I18n.t("flash.admin.users.cannot_revoke_own_admin", default: "Você não pode revogar seu próprio privilégio de administrador.")
        return
      end

      new_admin_state = !@user.admin?
      @user.update!(admin: new_admin_state)

      action_label = if new_admin_state
        I18n.t("flash.admin.users.actions.promoted", default: "promovido a Administrador")
      else
        I18n.t("flash.admin.users.actions.demoted", default: "alterado para Usuário comum")
      end
      redirect_back fallback_location: admin_users_path, notice: I18n.t("flash.admin.users.status_updated", name: @user.name, action: action_label, default: "Usuário #{@user.name} foi #{action_label} com sucesso.")
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def load_user_metrics
      @transactions_count = @user.transactions.count
      @recurrences_count = @user.recurrences.not_deleted.count
      @total_income = @user.transactions.where(transaction_type: "income").sum(:amount)
      @total_expense = @user.transactions.where(transaction_type: "expense").sum(:amount)
      @balance = @total_income - @total_expense
      @recent_transactions = @user.transactions.order(occurred_at: :desc).limit(10)
      @recurrences = @user.recurrences.not_deleted.order(created_at: :desc).limit(10)
    end

    def user_params
      params.require(:user).permit(:plan_id, :custom_features_enabled, features: [], custom_features: {})
    end
  end
end
