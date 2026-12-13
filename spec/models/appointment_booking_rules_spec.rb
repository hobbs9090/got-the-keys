require "rails_helper"

RSpec.describe Appointment, "booking rules" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:user) }
  let(:property) { FactoryBot.create(:property, user:, address_line_1: "7 Booking Lane") }

  around do |example|
    # Monday 30 March 2026, 08:00 London time.
    travel_to(Time.zone.local(2026, 3, 30, 8, 0)) { example.run }
  end

  before do
    configure_booking_rules!(lead_time_hours: 4, booking_window_days: 21, buffer_minutes: 15)
  end

  def build_customer_booking(starts_at)
    property.appointments.new(
      customer_name: "Casey Booker",
      customer_email: "casey.booker@example.com",
      customer_phone: "07700 930777",
      requested_time: starts_at,
      scheduled_at: starts_at,
      duration_minutes: BookingConfiguration.current.slot_duration_minutes
    )
  end

  describe "customer bookings" do
    it "rejects a start time in the past" do
      expect(build_customer_booking(booking_time(2026, 3, 27, 10, 0))).not_to be_valid
    end

    it "rejects a start time beyond the booking window" do
      expect(build_customer_booking(booking_time(2026, 4, 30, 10, 0))).not_to be_valid
    end

    it "rejects a start time that is off the slot grid" do
      expect(build_customer_booking(booking_time(2026, 4, 1, 10, 7))).not_to be_valid
    end

    it "accepts an on-grid slot inside the window" do
      expect(build_customer_booking(booking_time(2026, 4, 1, 10, 0))).to be_valid
    end
  end

  describe "admin scheduling" do
    it "keeps the looser rules for off-grid times" do
      appointment = build_customer_booking(booking_time(2026, 4, 1, 10, 30))
      appointment.admin_scheduling = true

      expect(appointment).to be_valid
    end
  end

  describe "edits that do not move the slot" do
    let!(:appointment) do
      FactoryBot.create(:appointment, :confirmed, property:, requested_time: booking_time(2026, 3, 30, 14, 0))
    end

    before do
      # It is now inside the 4h lead time for the 14:00 viewing.
      travel_to(Time.zone.local(2026, 3, 30, 11, 0))
    end

    it "lets admins edit notes on a viewing that is inside the lead time" do
      appointment.admin_scheduling = true

      expect(appointment.update(internal_notes: "Keys with the neighbour.")).to be(true)
    end

    it "mints a manage token without saving or re-running slot checks" do
      expect { @token = appointment.manage_token }.not_to(change { appointment.reload.updated_at })

      expect(appointment.valid_access_token?(@token)).to be(true)
    end

    it "still re-checks availability when the slot moves" do
      expect(appointment.update(scheduled_at: booking_time(2026, 3, 30, 12, 0))).to be(false)
    end
  end

  it "does not enqueue notifications when skip_notifications is set" do
    expect do
      FactoryBot.create(:appointment, property:, skip_notifications: true)
    end.not_to have_enqueued_job(AppointmentNotificationJob)
  end
end
