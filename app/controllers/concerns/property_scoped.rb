module PropertyScoped
  extend ActiveSupport::Concern

  private

  def set_property
    @property = Property.find(params[:property_id] || params[:id])
  end

  def authorize_property_owner!
    return if @property.user == current_user

    redirect_to root_path, alert: t(:not_authorised)
  end

  # Seller workspace links are also shown on admin property edits; allow staff without a seller session.
  def authenticate_user_or_admin!
    return if user_signed_in? || admin_signed_in?

    authenticate_user!
  end

  def authorize_property_owner_or_admin!
    return if current_admin.present?
    return if @property.user == current_user

    redirect_to root_path, alert: t(:not_authorised)
  end

  # Customer-facing transactions (offers, applications, viewings, enquiries)
  # may only be started on live listings. Owners and staff can still act on
  # drafts so they can test their own listing.
  def ensure_property_is_publicly_visible!
    return if @property.publicly_visible?
    return if current_admin.present?
    return if current_user.present? && @property.user_id == current_user.id

    redirect_to properties_path, alert: t("ui.properties.flash.not_public")
  end

  # Offer, rental-application and enquiry pages carry the customer's contact
  # details, so only that customer, the listing's seller or staff may see them.
  def authorize_transaction_viewer!(customer_email:, property:)
    return if current_admin.present?
    return redirect_to(new_user_session_path(return_to: request.fullpath)) unless current_user.present?
    return if current_user.owns_customer_email?(customer_email)
    return if property.user_id == current_user.id

    redirect_to mine_properties_path, alert: t(:not_authorised)
  end

  # After a signed-in customer creates an offer/application/enquiry, show it —
  # unless their email is unconfirmed, in which case the record can't be
  # linked to them yet: send them back to the listing with a reminder.
  def redirect_after_customer_submission(record_path, notice:)
    if current_user.nil? || current_user.verified_customer_email.present?
      redirect_to record_path, notice: notice
    else
      flash[:alert] = t("ui.account.confirm_email_to_view_records")
      redirect_to property_path(@property), notice: notice
    end
  end
end
