# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ProfilesController", type: :request do
  let(:user) { create(:user, name: "Ada Lovelace", username: "adalovelace", email: "ada@sqrfinance.dev", password: "InitialPass123!") }

  def sign_in(user_to_sign_in)
    post login_path, params: { login: user_to_sign_in.email, password: user_to_sign_in.password }
  end

  describe "Authentication requirement" do
    it "redirects unauthenticated user to login on GET /profile/edit" do
      get edit_profile_path
      expect(response).to redirect_to(login_path)
    end

    it "redirects unauthenticated user to login on PATCH /profile" do
      patch profile_path, params: { user: { name: "New Name" } }
      expect(response).to redirect_to(login_path)
    end
  end

  describe "Authenticated user profile editing" do
    before do
      sign_in(user)
    end

    describe "GET /profile/edit" do
      it "renders the edit profile modal frame successfully" do
        get edit_profile_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('<turbo-frame id="modal">')
        expect(response.body).to include("Meu Perfil")
        expect(response.body).to include("AL") # Ada Lovelace initials
        expect(response.body).to include("adalovelace")
        expect(response.body).to include("ada@sqrfinance.dev")
        expect(response.body).to include("A senha deve conter no mínimo 8 caracteres (ambiente local).")
        expect(response.body).to include("Gratuito")
        expect(response.body).to include("Plano atual")
        expect(response.body).to include("Alterar plano")
        expect(response.body).to include(plans_path)
      end

      it "displays strong password hint in production environment" do
        allow(Rails.env).to receive(:production?).and_return(true)
        get edit_profile_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("A senha deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial.")
      end
    end

    describe "PATCH /profile" do
      context "with valid attributes" do
        it "updates name, username and email without changing password" do
          patch profile_path, params: {
            user: {
              name: "Ada King Countess",
              username: "ada_king",
              email: "ada.king@sqrfinance.dev",
              password: "",
              password_confirmation: ""
            }
          }

          expect(response).to redirect_to(root_path)
          follow_redirect!
          expect(flash[:notice]).to eq("Perfil atualizado com sucesso.")

          user.reload
          expect(user.name).to eq("Ada King Countess")
          expect(user.username).to eq("ada_king")
          expect(user.email).to eq("ada.king@sqrfinance.dev")
          expect(user.authenticate("InitialPass123!")).to eq(user)
          expect(user.initials).to eq("AC")
        end

        it "supports turbo_stream format and updates avatar, header info, and modal" do
          patch profile_path, params: {
            user: {
              name: "John Doe",
              username: "john_doe",
              email: "john@sqrfinance.dev"
            }
          }, as: :turbo_stream

          expect(response).to have_http_status(:ok)
          expect(response.media_type).to eq(Mime[:turbo_stream])
          expect(response.body).to include('target="modal"')
          expect(response.body).to include('target="header_user_avatar"')
          expect(response.body).to include("JD") # John Doe initials
          expect(response.body).to include('target="header_user_info"')
          expect(response.body).to include("john_doe")
          expect(response.body).to include("Gratuito")
          expect(response.body).to include('target="flash_messages"')
          expect(response.body).to include("Perfil atualizado com sucesso.")

          user.reload
          expect(user.initials).to eq("JD")
        end

        it "updates password when valid new password and confirmation are provided" do
          patch profile_path, params: {
            user: {
              name: user.name,
              username: user.username,
              email: user.email,
              password: "NewSecurePass456!",
              password_confirmation: "NewSecurePass456!"
            }
          }

          expect(response).to redirect_to(root_path)
          user.reload
          expect(user.authenticate("NewSecurePass456!")).to eq(user)
        end
      end

      context "with invalid attributes" do
        it "fails when username is already taken by another user" do
          create(:user, username: "existing_user")

          patch profile_path, params: {
            user: {
              username: "existing_user"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("já está em uso")
        end

        it "fails when email is already taken by another user" do
          create(:user, email: "other@sqrfinance.dev")

          patch profile_path, params: {
            user: {
              email: "other@sqrfinance.dev"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("já está em uso")
        end

        it "fails when username format is invalid" do
          patch profile_path, params: {
            user: {
              username: "invalid username!"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("permite apenas letras, números, ponto e sublinhado")
        end

        it "fails when new password confirmation does not match" do
          patch profile_path, params: {
            user: {
              password: "NewPassword123!",
              password_confirmation: "DifferentPass999!"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("não confere com Senha")
        end

        it "fails when new password is too short" do
          patch profile_path, params: {
            user: {
              password: "short",
              password_confirmation: "short"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include("é muito curto")
        end

        it "fails in production environment when new password violates strong password policy" do
          allow(Rails.env).to receive(:production?).and_return(true)

          patch profile_path, params: {
            user: {
              password: "WeakPassword1234", # Missing special character
              password_confirmation: "WeakPassword1234"
            }
          }

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.body).to include(
            "deve conter no mínimo 10 caracteres, pelo menos uma letra maiúscula e um caractere especial"
          )
        end

        it "succeeds in production environment when new password satisfies strong password policy" do
          allow(Rails.env).to receive(:production?).and_return(true)

          patch profile_path, params: {
            user: {
              password: "StrongPass456#",
              password_confirmation: "StrongPass456#"
            }
          }

          expect(response).to redirect_to(root_path)
          expect(user.reload.authenticate("StrongPass456#")).to eq(user)
        end

        it "allows updating with an 8-character simple password in local/development environment" do
          patch profile_path, params: {
            user: {
              password: "simplepassword",
              password_confirmation: "simplepassword"
            }
          }

          expect(response).to redirect_to(root_path)
          expect(user.reload.authenticate("simplepassword")).to eq(user)
        end

        it "renders turbo_stream replacement with validation errors and 422 status" do
          create(:user, username: "existing_user")

          patch profile_path, params: {
            user: {
              username: "existing_user"
            }
          }, as: :turbo_stream

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.media_type).to eq(Mime[:turbo_stream])
          expect(response.body).to include('action="replace"')
          expect(response.body).to include('target="profile_form"')
          expect(response.body).to include("Nome de usuário já está em uso")
        end
      end
    end
  end
end
