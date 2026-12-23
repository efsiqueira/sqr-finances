# frozen_string_literal: true

class SubscriptionsController < ApplicationController
  before_action :require_authentication

  def update
    target_plan = Plan.active.find_by(key: params[:target_plan_key].to_s.strip.downcase)
    return head :not_found unless target_plan

    @result = Billing::ChangePlanService.call(
      user: Current.user,
      target_plan: target_plan,
      actor: Current.user,
      source: "self_service",
      expected_from_plan_id: params[:expected_from_plan_id]
    )

    if @result.conflict?
      Current.user.reload
      @target_plan = target_plan
      @current_plan = Current.user.plan
      @plan_diff = Billing::PlanDiff.new(user: Current.user, target_plan: @target_plan)
      @expected_from_plan_id = @current_plan.id
      @conflict_message = @result.error_message
      @conflict = true

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "plan_change_drawer_frame",
            partial: "plans/review_drawer",
            locals: {
              current_plan: @current_plan,
              target_plan: @target_plan,
              plan_diff: @plan_diff,
              expected_from_plan_id: @expected_from_plan_id,
              conflict_message: @conflict_message
            }
          ), status: :unprocessable_entity
        end
        format.html { render "plans/review", status: :unprocessable_entity }
      end
      return
    end

    if @result.invalid?
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.prepend(
            "flash_messages",
            partial: "shared/ui/flash_toast",
            locals: { type: :alert, message: @result.error_message }
          ), status: :unprocessable_entity
        end
        format.html { redirect_to plans_path, alert: @result.error_message }
      end
      return
    end

    Current.user.reload
    load_plans_page_data
    plan_label = I18n.t("plans.names.#{@current_plan.key}", default: @current_plan.name)

    if @result.noop?
      @toast_type = :warning
      @toast_message = I18n.t("plans.toast.noop", plan: plan_label)
    else
      @toast_type = :notice
      @toast_message = I18n.t("plans.toast.changed", plan: plan_label)
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to plans_path, notice: @toast_message }
    end
  end

  private

  def load_plans_page_data
    @current_plan = Current.user.plan
    @active_subscription = Current.user.active_subscription
    @plans = Plan.active.ordered
    @plan_change_logs = Current.user.plan_change_logs
                               .includes(:from_plan, :to_plan, :changed_by)
                               .recent_first
  end
end
