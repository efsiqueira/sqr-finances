# frozen_string_literal: true

require "selenium-webdriver"
require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

# O Chrome 158 recusa origin "*" na limpeza entre exemplos (teamcapybara/capybara#2865).
# Remover quando sair uma versão do Capybara posterior à 3.40.0 com a correção.
module ChromeStorageResetWithoutWildcard
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    types = params[:storageTypes].to_s.split(",")
    super("Network.clearBrowserCookies") if types.delete("cookies")

    origin = Capybara.current_session.server&.base_url
    super(cmd, params.merge(origin: origin, storageTypes: types.join(","))) if origin && types.any?
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageResetWithoutWildcard)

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
