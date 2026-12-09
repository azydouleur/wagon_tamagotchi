class Users::SessionsController < Devise::SessionsController
  # Technical protection against password guessing: 5 attempts per minute per IP
  rate_limit to: 5, within: 1.minute, only: :create,
             by: -> { request.remote_ip },
             with: -> { redirect_to new_user_session_path, status: :see_other, alert: "Too many attempts. Try again in a minute." }
end
