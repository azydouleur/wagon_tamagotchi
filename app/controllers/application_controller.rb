class ApplicationController < ActionController::Base
  before_action :authenticate_user!
  before_action :configure_permitted_parameters, if: :devise_controller?

  private

  # Devise only accepts email + password by default.
  # Allow the Tamagotchi name on sign up and on account edit.
  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:tama_name])
  end
end
