# frozen_string_literal: true

class PlansController < ApplicationController
  before_action :require_authentication

  def index
    load_plans_page_data
  end

  def review
    @target_plan = Plan.active.find_by!(key: params[:key].to_s.strip.downcase)
    @plan_diff = Billing::PlanDiff.new(user: Current.user, target_plan: @target_plan)
    @current_plan = Current.user.plan
    @expected_from_plan_id = @current_plan.id
    @conflict_message = nil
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
