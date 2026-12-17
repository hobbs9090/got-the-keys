class RentalApplicationsController < ApplicationController
  include PropertyScoped

  before_action :set_property, except: :show
  before_action :set_rental_application_by_reference, only: :show
  before_action :authorize_rental_application_viewer!, only: :show
  before_action :authenticate_user!, except: :show
  before_action :ensure_property_is_publicly_visible!, only: [:new, :create]
  before_action :ensure_rental_listing!, except: :show
  before_action :set_rental_application, only: :withdraw
  before_action :ensure_current_user_owns_rental_application!, only: :withdraw

  def show
  end

  def new
    @rental_application = @property.rental_applications.new(prefilled_rental_application_attributes)
  end

  def create
    @rental_application = @property.rental_applications.new(rental_application_params)
    @rental_application.confirmation_required = true

    if @rental_application.save
      redirect_after_customer_submission(rental_application_path(@rental_application.public_reference),
                                         notice: t("ui.rental_applications.flash.created"))
    else
      render :new, status: :unprocessable_entity
    end
  end

  def withdraw
    unless @rental_application.withdrawable?
      redirect_to mine_properties_path, alert: t("ui.rental_applications.alerts.cannot_withdraw")
      return
    end

    @rental_application.update!(status: "withdrawn")
    redirect_to mine_properties_path, notice: t("ui.rental_applications.flash.withdrawn")
  end

  private

  def rental_application_params
    permitted = params.require(:rental_application).permit(:applicant_name, :applicant_email, :applicant_phone, :move_in_date, :guarantor_required, :affordability_notes, :notes, :confirmed)
    return permitted unless current_user.present?

    permitted.merge(applicant_email: current_user.email)
  end

  def prefilled_rental_application_attributes
    return {} unless user_signed_in?

    {
      applicant_name: current_user.full_name,
      applicant_email: current_user.email,
      applicant_phone: current_user.mobile_number
    }
  end

  def ensure_rental_listing!
    return if @property.sale_status == Property::SALE_STATUSES[:for_rent]

    redirect_to property_path(@property), alert: t("ui.rental_applications.alerts.rental_only")
  end

  def set_rental_application
    @rental_application = @property.rental_applications.find(params[:id])
  end

  def set_rental_application_by_reference
    @rental_application = RentalApplication.includes(:property, :rental_application_events).find_by!(public_reference: params[:public_reference])
  end

  def authorize_rental_application_viewer!
    authorize_transaction_viewer!(customer_email: @rental_application.applicant_email, property: @rental_application.property)
  end

  def ensure_current_user_owns_rental_application!
    return if current_user.owns_customer_email?(@rental_application.applicant_email)

    redirect_to mine_properties_path, alert: t("ui.rental_applications.alerts.not_your_application")
  end
end
