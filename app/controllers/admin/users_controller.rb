# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    before_action :set_user, only: %i[show toggle_admin update]

    def index
      @available_plans = Plan.active.ordered
      users = User.includes(:plan).order(created_at: :desc)

      if params[:q].present?
        users = users.search(params[:q])
      end

      if params[:role] == "admin"
        users = users.admins
      elsif params[:role] == "regular"
        users = users.regular
      end

      if params[:plan].present?
        plan_key = params[:plan].to_s.strip.downcase
        @selected_plan = Plan.find_by(key: plan_key)
        users = if @selected_plan.nil?
          users.none
        elsif @selected_plan.free?
          users.where(plan_id: [ @selected_plan.id, nil ])
        else
          users.where(plan_id: @selected_plan.id)
        end
      end

      @pagination = Pagination.new(users, page: params[:page], per_page: 20)
      @users = @pagination.records
      user_ids = @users.map(&:id)
      @transactions_counts = Transaction.where(user_id: user_ids).group(:user_id).count
      @recurrences_counts = Recurrence.not_deleted.where(user_id: user_ids).group(:user_id).count
    end

    def show
      load_show_context
    end

    def update
      if concurrent_plan_mismatch?
        render_concurrent_plan_conflict
        return
      end

      if params[:reset_features].present?
        handle_reset_features
        return
      end

      target_plan_id = user_params[:plan_id].presence
      if target_plan_id.present? && target_plan_id.to_i != @user.plan.id
        handle_plan_change(target_plan_id)
        return
      end

      handle_custom_features_update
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

    def handle_plan_change(target_plan_id)
      target_plan = Plan.find_by(id: target_plan_id)

      unless target_plan
        @selected_plan_id = @user.plan.id
        @reason = user_params[:reason].to_s
        @plan_change_error_title = t("admin.users.plan_card.error_banner_title")
        @plan_change_error = t("admin.users.plan_card.invalid_plan_error")
        @reason_error = nil
        load_show_context(preserve_form: true)
        render :show, status: :unprocessable_content
        return
      end

      result = Billing::ChangePlanService.call(
        user: @user,
        target_plan: target_plan,
        actor: Current.user,
        source: "admin",
        reason: user_params[:reason],
        expected_from_plan_id: user_params[:expected_from_plan_id].presence
      )

      if result.ok?
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.plan_updated", default: "Plano e funcionalidades atualizados com sucesso.")
      elsif result.noop?
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.plan_unchanged", default: "O usuário já está neste plano.")
      else
        @user.reload
        @selected_plan_id = target_plan.id
        @reason = user_params[:reason].to_s
        @plan_change_error_title = t("admin.users.plan_card.error_banner_title")
        @plan_change_error = plan_change_banner_message(result)
        @reason_error = plan_change_reason_inline_error(result)
        load_show_context(preserve_form: true, target_plan: target_plan)
        render :show, status: :unprocessable_content
      end
    end

    def handle_reset_features
      conflict = false

      @user.with_lock do
        if concurrent_plan_mismatch?
          conflict = true
          next
        end

        @user.update!(custom_features: {})
      end

      if conflict
        render_concurrent_plan_conflict
      else
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.features_reset", default: "Funcionalidades restauradas para os padrões do plano com sucesso.")
      end
    end

    def handle_custom_features_update
      user_attributes = build_custom_features_attributes
      conflict = false
      updated = false

      @user.with_lock do
        if concurrent_plan_mismatch?
          conflict = true
          next
        end

        updated = @user.update(user_attributes)
      end

      if conflict
        render_concurrent_plan_conflict
      elsif updated
        redirect_to admin_user_path(@user), notice: t("flash.admin.users.plan_updated", default: "Plano e funcionalidades atualizados com sucesso.")
      else
        load_show_context(preserve_form: true)
        render :show, status: :unprocessable_content
      end
    end

    def build_custom_features_attributes
      if user_params[:custom_features_enabled] == "1"
        selected_features = Array(user_params[:features]).map(&:to_s)
        {
          custom_features: Plan::AVAILABLE_FEATURES.index_with do |feature|
            selected_features.include?(feature)
          end
        }
      elsif user_params[:custom_features_enabled] == "0"
        { custom_features: {} }
      elsif user_params[:custom_features].present?
        { custom_features: user_params[:custom_features] }
      else
        {}
      end
    end

    def expected_from_plan_id_param
      return nil unless params[:user].is_a?(ActionController::Parameters)

      user_params[:expected_from_plan_id].presence
    end

    def concurrent_plan_mismatch?
      expected_from_plan_id = expected_from_plan_id_param
      expected_from_plan_id.present? && expected_from_plan_id.to_i != @user.plan.id
    end

    def render_concurrent_plan_conflict
      @user.reload
      @selected_plan_id = @user.plan.id
      @reason = params[:user].is_a?(ActionController::Parameters) ? user_params[:reason].to_s : ""
      @plan_change_error_title = t("admin.users.plan_card.error_banner_title")
      @plan_change_error = t("admin.users.plan_card.error_banner_conflict_hint")
      @reason_error = nil
      load_show_context(preserve_form: true)
      render :show, status: :unprocessable_content
    end

    def plan_change_banner_message(result)
      case result.error_code
      when :reason_required
        t("admin.users.plan_card.error_banner_reason_hint")
      when :reason_too_long
        t("admin.users.plan_card.reason_too_long_inline")
      when :plan_changed_concurrently
        t("admin.users.plan_card.error_banner_conflict_hint")
      else
        result.error_message || t("admin.users.plan_card.error_banner_generic_hint")
      end
    end

    def plan_change_reason_inline_error(result)
      case result.error_code
      when :reason_required
        t("admin.users.plan_card.reason_required_inline")
      when :reason_too_long
        t("admin.users.plan_card.reason_too_long_inline")
      end
    end

    def load_show_context(preserve_form: false, target_plan: nil)
      @transactions_count = @user.transactions.count
      @recurrences_count = @user.recurrences.not_deleted.count
      @active_recurrences_count = @user.recurrences.not_deleted.where(active: true).count
      @total_income = @user.transactions.where(transaction_type: "income").sum(:amount)
      @total_expense = @user.transactions.where(transaction_type: "expense").sum(:amount)
      @balance = @total_income - @total_expense
      @recent_transactions = @user.transactions.order(occurred_at: :desc).limit(10)
      @recurrences = @user.recurrences.not_deleted.order(created_at: :desc).limit(10)
      @available_plans = Plan.ordered
      @plan_change_logs = @user.plan_change_logs.includes(:from_plan, :to_plan, :changed_by).recent_first

      unless preserve_form
        @selected_plan_id = @user.plan.id
        @reason = nil
        @plan_change_error = nil
        @plan_change_error_title = nil
        @reason_error = nil
      end

      effective_target = target_plan || @available_plans.find { |p| p.id == @selected_plan_id } || @user.plan
      @selected_plan_diff = Billing::PlanDiff.new(user: @user, target_plan: effective_target)
    end

    def user_params
      params.require(:user).permit(
        :plan_id,
        :reason,
        :expected_from_plan_id,
        :custom_features_enabled,
        features: [],
        custom_features: {}
      )
    end
  end
end
