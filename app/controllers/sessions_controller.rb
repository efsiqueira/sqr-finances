# frozen_string_literal: true

class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  before_action :redirect_if_authenticated, only: %i[new create]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to login_path, alert: I18n.t("flash.sessions.rate_limited", default: "Muitas tentativas. Tente novamente mais tarde.") }

  def new; end

  def create
    if (user = User.authenticate_by_login(params[:login], params[:password]))
      start_new_session_for(user)
      TelemetryService.identify(user)
      TelemetryService.capture("user_logged_in", { auth_method: "password" }, user: user)
      redirect_to root_path, notice: I18n.t("flash.sessions.created", default: "Login realizado com sucesso.")
    else
      flash.now[:alert] = I18n.t("flash.sessions.invalid", default: "Credenciais inválidas.")
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    TelemetryService.capture("user_logged_out", {}, user: Current.user)
    terminate_session
    redirect_to login_path, status: :see_other, notice: I18n.t("flash.sessions.destroyed", default: "Sessão encerrada.")
  end
end
