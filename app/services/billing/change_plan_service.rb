# frozen_string_literal: true

module Billing
  class ChangePlanService
    RECONCILIATION_REASON = "Reconciliação automática de divergência entre usuário e assinatura (PEND-01)"

    def self.call(**kwargs)
      new(**kwargs).call
    end

    def initialize(user:, target_plan:, actor:, source:, reason: nil, expected_from_plan_id: nil)
      @user = user
      @target_plan = target_plan
      @actor = actor
      @source = source.to_s
      @reason = reason.to_s.strip.presence
      @expected_from_plan_id = expected_from_plan_id
    end

    def call
      validation_error = validate_request
      return validation_error if validation_error

      result = nil
      telemetry_payload = nil

      user.with_lock do
        from_plan = user.plan

        if expected_from_plan_id.present? && from_plan.id.to_i != expected_from_plan_id.to_i
          result = Billing::Result.conflict(
            error_code: :plan_changed_concurrently,
            error_message: I18n.t(
              "billing.errors.plan_changed_concurrently",
              default: "O plano atual foi alterado enquanto você revisava."
            ),
            subscription: user.active_subscription
          )
          next
        end

        if from_plan.id == target_plan.id
          reconciled_subscription = reconcile_subscription_if_divergent!(target_plan)
          result = Billing::Result.noop(subscription: reconciled_subscription)
          next
        end

        active_subscription = ensure_active_subscription!(from_plan)
        gateway_response = Billing::Gateway.for(active_subscription.provider).change_plan(
          subscription: active_subscription,
          target_plan: target_plan,
          actor: actor
        )

        had_custom_features = user.custom_features_override?
        previous_custom_features = had_custom_features ? user.custom_features.deep_dup : nil

        active_subscription.update!(
          plan: target_plan,
          status: gateway_response.status,
          provider: gateway_response.provider,
          external_subscription_id: gateway_response.external_subscription_id,
          current_period_starts_at: gateway_response.current_period_starts_at || Time.current,
          current_period_ends_at: gateway_response.current_period_ends_at,
          canceled_at: nil
        )

        user_attributes = { plan: target_plan }
        user_attributes[:custom_features] = {} if had_custom_features
        user.update!(user_attributes)

        log_metadata = { "provider" => active_subscription.provider }
        log_metadata["previous_custom_features"] = previous_custom_features if had_custom_features

        plan_change_log = PlanChangeLog.create!(
          user: user,
          subscription: active_subscription,
          from_plan: from_plan,
          to_plan: target_plan,
          changed_by: actor,
          source: source,
          reason: reason,
          custom_features_cleared: had_custom_features,
          previous_price_cents: from_plan.price_cents,
          new_price_cents: target_plan.price_cents,
          metadata: log_metadata
        )

        telemetry_payload = {
          from_plan: from_plan.key,
          to_plan: target_plan.key,
          source: source,
          custom_features_cleared: had_custom_features
        }

        result = Billing::Result.ok(
          subscription: active_subscription,
          plan_change_log: plan_change_log,
          checkout_url: gateway_response.checkout_url
        )
      end

      if result.ok? && telemetry_payload.present?
        TelemetryService.capture("plan_changed", telemetry_payload, user: user)
      end

      result
    end

    private

    attr_reader :user, :target_plan, :actor, :source, :reason, :expected_from_plan_id

    def validate_request
      unless user.is_a?(User) && user.persisted?
        return invalid_result(:invalid_user, "Usuário inválido para alteração de plano.")
      end

      unless target_plan.is_a?(Plan) && target_plan.persisted?
        return invalid_result(:invalid_target_plan, "Plano de destino inválido.")
      end

      unless PlanChangeLog::SOURCES.include?(source)
        return invalid_result(:invalid_source, "Origem da alteração de plano inválida.")
      end

      if reason.present? && reason.length > PlanChangeLog::MAX_REASON_LENGTH
        return invalid_result(
          :reason_too_long,
          "O motivo deve ter no máximo #{PlanChangeLog::MAX_REASON_LENGTH} caracteres."
        )
      end

      case source
      when "self_service"
        validate_self_service
      when "admin"
        validate_admin
      end
    end

    def validate_self_service
      unless actor.is_a?(User) && actor.id == user.id
        return invalid_result(:unauthorized_actor, "Apenas o titular da conta pode alterar o próprio plano.")
      end

      unless target_plan.active?
        return invalid_result(:inactive_target_plan, "O plano selecionado não está disponível para autoatendimento.")
      end

      nil
    end

    def validate_admin
      unless actor.is_a?(User) && actor.admin?
        return invalid_result(:unauthorized_actor, "Apenas administradores podem realizar esta alteração.")
      end

      if reason.blank?
        return invalid_result(:reason_required, "Informe o motivo da alteração de plano.")
      end

      nil
    end

    def invalid_result(error_code, default_message)
      Billing::Result.invalid(
        error_code: error_code,
        error_message: I18n.t("billing.errors.#{error_code}", default: default_message)
      )
    end

    def ensure_active_subscription!(current_plan)
      subscription = user.subscriptions.active_lifecycle.recent_first.first ||
                     user.subscriptions.create!(
                       plan: current_plan,
                       status: "active",
                       provider: ENV.fetch("BILLING_PROVIDER", Subscription::DEFAULT_PROVIDER).presence || Subscription::DEFAULT_PROVIDER,
                       current_period_starts_at: user.created_at || Time.current
                     )
      user.association(:active_subscription).target = subscription
      subscription
    end

    def reconcile_subscription_if_divergent!(expected_plan)
      subscription = user.subscriptions.active_lifecycle.recent_first.first

      if subscription.present? && subscription.plan_id == expected_plan.id
        user.association(:active_subscription).target = subscription
        return subscription
      end

      if subscription.nil?
        reconciled = ensure_active_subscription!(expected_plan)
        PlanChangeLog.create!(
          user: user,
          subscription: reconciled,
          from_plan: expected_plan,
          to_plan: expected_plan,
          changed_by: nil,
          source: "system",
          reason: RECONCILIATION_REASON,
          custom_features_cleared: false,
          previous_price_cents: expected_plan.price_cents,
          new_price_cents: expected_plan.price_cents,
          metadata: {
            "reconciled" => true,
            "reference" => "PEND-01",
            "provider" => reconciled.provider,
            "missing_subscription" => true
          }
        )
        return reconciled
      end

      divergent_plan = subscription.plan
      subscription.update!(plan: expected_plan)
      user.association(:active_subscription).target = subscription

      PlanChangeLog.create!(
        user: user,
        subscription: subscription,
        from_plan: divergent_plan,
        to_plan: expected_plan,
        changed_by: nil,
        source: "system",
        reason: RECONCILIATION_REASON,
        custom_features_cleared: false,
        previous_price_cents: divergent_plan.price_cents,
        new_price_cents: expected_plan.price_cents,
        metadata: {
          "reconciled" => true,
          "reference" => "PEND-01",
          "provider" => subscription.provider
        }
      )

      subscription
    end
  end
end
