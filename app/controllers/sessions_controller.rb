# frozen_string_literal: true

class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to login_path, alert: "Muitas tentativas. Tente novamente mais tarde." }

  def new; end

  def create
    if (user = User.authenticate_by_login(params[:login], params[:password]))
      start_new_session_for(user)
      redirect_to root_path, notice: "Login realizado com sucesso."
    else
      flash.now[:alert] = "Credenciais inválidas."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    terminate_session
    redirect_to login_path, status: :see_other, notice: "Sessão encerrada."
  end
end
