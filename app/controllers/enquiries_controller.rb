class EnquiriesController < ApplicationController
  include PropertyScoped

  before_action :set_property, except: :show
  before_action :set_enquiry_by_reference, only: :show
  before_action :authorize_enquiry_viewer!, only: :show
  before_action :ensure_property_is_publicly_visible!, except: :show

  def show
  end

  def new
    @enquiry = @property.enquiries.new(prefilled_enquiry_attributes)
  end

  def create
    @enquiry = @property.enquiries.new(enquiry_params)

    if @enquiry.save
      # Guests cannot view the lead page (it holds contact details), so send
      # them back to the listing instead of a sign-in wall.
      if user_signed_in?
        redirect_after_customer_submission(enquiry_path(@enquiry.lead_reference), notice: t("ui.enquiries.flash.created"))
      else
        redirect_to property_path(@property), notice: t("ui.enquiries.flash.created")
      end
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def enquiry_params
    permitted = params.require(:enquiry).permit(:customer_name, :customer_email, :customer_phone, :source_type, :message)
    return permitted unless current_user.present?

    permitted.merge(customer_email: current_user.email)
  end

  def prefilled_enquiry_attributes
    {
      source_type: params[:source_type].presence || "general_enquiry",
      customer_name: current_user&.full_name,
      customer_email: current_user&.email,
      customer_phone: current_user&.mobile_number
    }.compact
  end

  def set_enquiry_by_reference
    @enquiry = Enquiry.includes(:property).find_by!(lead_reference: params[:lead_reference])
  end

  def authorize_enquiry_viewer!
    authorize_transaction_viewer!(customer_email: @enquiry.customer_email, property: @enquiry.property)
  end
end
