# frozen_string_literal: true

module ApplicationHelper
  def format_currency(amount)
    number_to_currency(amount.to_d, unit: "R$ ", separator: ",", delimiter: ".")
  end
end
