module Api
  module V1
    class MeController < BaseController
      # GET /api/v1/me
      def show
        render json: { user: UserResource.render(current_user) }
      end

      # PATCH /api/v1/me
      def update
        if current_user.update(profile_params)
          render json: { user: UserResource.render(current_user) }
        else
          render_validation_error(current_user)
        end
      end

      # DELETE /api/v1/me
      # Soft-delete: anonymize PII and revoke all refresh tokens. Properties,
      # appointments, offers, applications stay (for admin/seller continuity)
      # but with the user record anonymized.
      def destroy
        ActiveRecord::Base.transaction do
          anonymized_email = "deleted-#{current_user.id}@deleted.gotthekeys.invalid"
          # Scramble the password and lock the account so the old credentials
          # (with the predictable anonymised email) can never sign in again.
          current_user.update_columns(
            email:              anonymized_email,
            first_name:         "Deleted",
            last_name:          "User",
            mobile_number:      nil,
            encrypted_password: Devise::Encryptor.digest(User, SecureRandom.hex(32)),
            locked_at:          Time.current,
            unlock_token:       nil,
            updated_at:         Time.current
          )
          current_user.saved_searches.update_all(email: anonymized_email, updated_at: Time.current)
          current_user.revoke_api_sessions!(reason: "account_deleted")
        end

        render json: { deleted: true }, status: :ok
      end

      private

      def profile_params
        params.permit(:first_name, :last_name, :mobile_number, :language)
      end
    end
  end
end
