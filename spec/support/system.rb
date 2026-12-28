# frozen_string_literal: true

# Testes de tela com Chrome headless. No contêiner o navegador é o Chromium do
# Dockerfile.dev; no CI é o Chrome já instalado no runner.
RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1440, 900 ] do |options|
      # O Chrome não inicia como root com sandbox, e o /dev/shm do Docker é pequeno.
      options.add_argument("--no-sandbox") if Process.uid.zero?
      options.add_argument("--disable-dev-shm-usage")
    end
  end
end
