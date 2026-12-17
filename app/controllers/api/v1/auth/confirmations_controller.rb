module Api
  module V1
    module Auth
      # Resends the email-confirmation link. The link itself opens the web
      # confirmation page (/users/confirmation?confirmation_token=...), which
      # works for app users too. Until confirmed, the user's offers, viewings,
      # applications and enquiries are not linked to their account.
      class ConfirmationsController < BaseController
        # POST /api/v1/auth/confirmation
        # Always 202 so the response doesn't reveal which emails are registered
        # or already confirmed.
        def create
          email = params[:email].to_s.strip.downcase.presence
          user = email && User.find_by("lower(email) = ? OR lower(unconfirmed_email) = ?", email, email)
          user.send_confirmation_instructions if user && (!user.confirmed? || user.pending_reconfirmation?)

          render json: {
            accepted: true,
            message: I18n.t("devise.confirmations.send_paranoid_instructions")
          }, status: :accepted
        end
      end
    end
  end
end
