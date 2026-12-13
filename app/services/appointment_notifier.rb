class AppointmentNotifier
  # The mailer mints a fresh signed manage link for every email, so nothing
  # token-related needs to be passed in or persisted here.
  def initialize(appointment, event_type:)
    @appointment = appointment
    @event_type = event_type
  end

  def deliver
    mail = appointment_mailer.status_update
    preview = mail.body.encoded.to_s.truncate(750)

    if delivery_configured?
      mail.deliver_now
      log_notification(status: "sent", body_preview: preview, subject: mail.subject)
    else
      log_notification(
        status: "skipped",
        body_preview: preview,
        subject: mail.subject,
        error_message: "SMTP is not configured for this environment."
      )
    end
  rescue StandardError => error
    log_notification(
      status: "failed",
      body_preview: nil,
      subject: built_subject(mail) || fallback_subject,
      error_message: "#{error.class}: #{error.message}"
    )
  end

  private

  attr_reader :appointment, :event_type

  def delivery_configured?
    return true if Rails.env.development? || Rails.env.test?

    ENV["SMTP_ADDRESS"].present?
  end

  def built_subject(mail)
    mail&.subject.presence
  rescue StandardError
    nil
  end

  def fallback_subject
    "Appointment #{event_type.to_s.tr('_', ' ')} (#{appointment.public_reference})"
  end

  def log_notification(status:, body_preview:, subject:, error_message: nil)
    NotificationLog.create!(
      appointment:,
      recipient_email: appointment.customer_email,
      subject:,
      body_preview:,
      event_type:,
      status:,
      error_message:,
      metadata: {
        appointment_reference: appointment.public_reference,
        property_id: appointment.property_id
      }
    )
  end

  def appointment_mailer
    AppointmentMailer.with(appointment:, event_type:)
  end
end
