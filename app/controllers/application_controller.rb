class ApplicationController < ActionController::Base
  around_action :with_user_language
  before_action :normalize_timeout_flash_locale
  before_action :configure_permitted_parameters, if: :devise_controller?
  before_action :persist_pending_saved_property_request
  rescue_from ActionController::InvalidAuthenticityToken, with: :log_invalid_authenticity_token
  rescue_from PropertyCatalogueQuery::UnknownTown, with: :render_unknown_catalogue_town

  helper AppVersionHelper
  helper_method :available_languages, :booking_configuration, :chinese_locale?,
                :cookie_consent_choice, :cookie_consent_pending?, :cookie_consent_all?,
                :cookie_consent_essential_only?, :homepage_from_admin_referrer?,
                :pending_return_to_path, :pending_save_property_id, :pending_saved_property_params

  protected

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_in, keys: %i[otp_attempt])
    devise_parameter_sanitizer.permit(
      :sign_up,
      keys: %i[first_name last_name mobile_number email password password_confirmation language terms_of_service]
    )
    devise_parameter_sanitizer.permit(
      :account_update,
      keys: %i[first_name last_name mobile_number email password password_confirmation language]
    )
  end

  private

  def after_sign_in_path_for(resource)
    return admin_root_path if resource.is_a?(Admin)

    path = return_path_after_user_authentication(resource)
    path.presence || super
  end

  def after_sending_reset_password_instructions_path_for(resource_name)
    return super unless resource_name.to_sym == :user
    return super unless pending_saved_property_request?

    new_user_session_path(pending_saved_property_params)
  end

  def after_resetting_password_path_for(resource)
    return super unless resource.is_a?(User)
    return super unless pending_saved_property_request?

    new_user_session_path(pending_saved_property_params)
  end

  def cookie_consent_choice
    value = cookies[:gotthekeys_cookie_consent].presence
    %w[all essential].include?(value) ? value : nil
  end

  def cookie_consent_pending?
    cookie_consent_choice.blank?
  end

  def cookie_consent_all?
    cookie_consent_choice == "all"
  end

  def cookie_consent_essential_only?
    cookie_consent_choice == "essential"
  end

  def available_languages
    AppSettings.available_languages
  end

  def chinese_locale?
    I18n.locale.to_sym == :zh
  end

  def booking_configuration
    BookingConfiguration.current
  end

  # Scope the locale to this request: assigning I18n.locale directly would leave it set on the server thread
  # for whatever that thread runs next.
  def with_user_language(&)
    preferred_language = current_user&.language || current_admin&.language || session[:language]
    locale = available_languages.include?(preferred_language.to_s) ? preferred_language : I18n.default_locale

    I18n.with_locale(locale, &)
  end

  def normalize_timeout_flash_locale
    return unless flash[:timedout]

    flash[:alert] = t("devise.failure.timeout")
  end

  def homepage_from_admin_referrer?
    return false unless controller_path == "welcome"
    return false if request.referer.blank?

    URI.parse(request.referer).path.match?(%r{\A/admin(?:/|$)})
  rescue URI::InvalidURIError
    false
  end

  def save_requested_property_for(resource)
    property_id = pending_save_property_id
    return if property_id.blank?

    property = Property.publicly_visible.find_by(id: property_id)
    clear_pending_saved_property_request
    return if property.blank? || property.user == resource

    resource.saved_properties.find_or_create_by!(property:)
  end

  def return_path_after_user_authentication(resource)
    return unless resource.is_a?(User)

    save_requested_property_for(resource)

    if (explicit = requested_return_path).present?
      session.delete(:pending_return_to)
      return explicit
    end

    stored_location_for(resource)
  end

  def requested_return_path
    path = pending_return_to_path.to_s
    return if path.blank?
    # Only same-site paths: "//host" and "/\host" are protocol-relative URLs
    # that would otherwise raise UnsafeRedirectError after sign-in.
    return if path.start_with?("//") || path.include?("\\")
    return path if path.start_with?("/")

    nil
  end

  def persist_pending_saved_property_request
    session[:pending_save_property_id] = params[:save_property_id] if params[:save_property_id].present?
    session[:pending_return_to] = params[:return_to] if params[:return_to].present?
  end

  def pending_save_property_id
    params[:save_property_id].presence || session[:pending_save_property_id].presence
  end

  def pending_return_to_path
    params[:return_to].presence || session[:pending_return_to].presence
  end

  def pending_saved_property_request?
    pending_return_to_path.present? || pending_save_property_id.present?
  end

  def pending_saved_property_params
    {}.tap do |params|
      params[:return_to] = requested_return_path if requested_return_path.present?
      params[:save_property_id] = pending_save_property_id if pending_save_property_id.present?
    end
  end

  def clear_pending_saved_property_request
    session.delete(:pending_save_property_id)
    session.delete(:pending_return_to)
  end

  def log_invalid_authenticity_token(exception)
    Rails.logger.error(
      "[csrf-debug] InvalidAuthenticityToken request_id=#{request.request_id} method=#{request.request_method} " \
      "path=#{request.fullpath} referer=#{request.referer.inspect} origin=#{request.headers['Origin'].inspect} " \
      "user_agent=#{request.user_agent.inspect} filtered_params=#{request.filtered_parameters.except('authenticity_token').inspect}"
    )
    raise exception
  end

  def render_unknown_catalogue_town(error)
    render plain: t("ui.properties.filters.unknown_town", town: error.town), status: :unprocessable_entity
  end
end
