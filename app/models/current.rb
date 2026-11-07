# frozen_string_literal: true

class Current < ActiveSupport::CurrentAttributes
  attribute :user

  def plan
    user&.plan
  end

  def can_use_feature?(feature_key)
    user&.can_use_feature?(feature_key) || false
  end
end
