class AppointmentNotificationJob < ApplicationJob
  queue_as :default

  discard_on ActiveRecord::RecordNotFound

  # The third argument is ignored: jobs enqueued before signed manage links
  # carried a plaintext token, and must still run after deploy.
  def perform(appointment_id, event_type, _legacy_access_token = nil)
    appointment = Appointment.find(appointment_id)
    AppointmentNotifier.new(appointment, event_type: event_type).deliver
  end
end
