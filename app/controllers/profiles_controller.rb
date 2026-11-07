# frozen_string_literal: true

class ProfilesController < ApplicationController
  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    update_params = user_params
    if update_params[:password].blank?
      update_params = update_params.except(:password, :password_confirmation)
    end

    if @user.update(update_params)
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to root_path, notice: I18n.t("flash.profiles.updated", default: "Perfil atualizado com sucesso.") }
      end
    else
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("profile_form", partial: "profiles/form", locals: { user: @user }),
                 status: :unprocessable_content
        end
        format.html { render :edit, status: :unprocessable_content }
      end
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :username, :email, :password, :password_confirmation)
  end
end
