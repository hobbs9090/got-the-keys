require "rails_helper"

RSpec.describe Appointment do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:user) }
  let(:admin) { FactoryBot.create(:admin, email: "steven@gotthekeys.uk") }
  let(:property) { FactoryBot.create(:property, user:, address_line_1: "18 Cedar Road") }

  before do
    clear_enqueued_jobs
    clear_performed_jobs
  end

  it "generates public access fields and records a creation event" do
    appointment = nil

    expect do
      appointment = FactoryBot.create(
        :appointment,
        property:,
        customer_name: "Ruby Owen",
        customer_email: "ruby.owen@example.com",
        customer_phone: "07700 930001",
        requested_time: next_booking_slot,
        notes: "Please confirm parking arrangements."
      )
    end.to have_enqueued_job(AppointmentNotificationJob).with(kind_of(Integer), "created")

    expect(appointment.public_reference).to start_with("GTK-")
    expect(appointment.manage_token).to be_present
    expect(appointment.manage_token).to match(/\A[A-Za-z0-9_\-]+\z/)
    # Nothing secret is persisted for new manage links.
    expect(appointment.access_token_digest).to be_nil
    expect(appointment.access_token_expires_at).to be_nil
    expect(appointment.appointment_events.count).to eq(1)
    expect(appointment.appointment_events.first.event_type).to eq("created")
  end

  it "prevents overlapping active appointments on the same property" do
    slot = next_booking_slot(hour: 11)

    FactoryBot.create(
      :appointment,
      :confirmed,
      property:,
      admin: admin,
      customer_name: "Alice Morgan",
      customer_email: "alice.morgan@example.com",
      customer_phone: "07700 930002",
      requested_time: slot,
      scheduled_at: slot,
      duration_minutes: 45
    )

    overlapping = FactoryBot.build(
      :appointment,
      :confirmed,
      property:,
      admin: admin,
      customer_name: "Ben Storey",
      customer_email: "ben.storey@example.com",
      customer_phone: "07700 930003",
      requested_time: slot,
      scheduled_at: slot,
      duration_minutes: 45
    )

    expect(overlapping).not_to be_valid
    expect(overlapping.errors[:scheduled_at]).to include("is not available because it conflicts with another appointment or falls outside the booking rules")
  end

  it "treats pending appointments as blocking capacity" do
    slot = next_booking_slot(hour: 11)
    FactoryBot.create(:appointment, :pending, property:, requested_time: slot, scheduled_at: slot)

    overlapping = FactoryBot.build(
      :appointment,
      :pending,
      property:,
      requested_time: slot,
      scheduled_at: slot
    )

    expect(overlapping).not_to be_valid
    expect(overlapping.errors[:scheduled_at]).to include("is not available because it conflicts with another appointment or falls outside the booking rules")
  end

  it "rechecks capacity while holding the property lock before saving" do
    appointment = FactoryBot.build(:appointment, property:, requested_time: next_booking_slot, scheduled_at: next_booking_slot)

    expect(property).to receive(:with_lock).and_call_original

    expect(appointment.save).to be(true)
  end

  it "creates a status event when the appointment is updated" do
    slot = next_booking_slot(hour: 12)
    appointment = FactoryBot.create(
      :appointment,
      property:,
      customer_name: "Chloe White",
      customer_email: "chloe.white@example.com",
      customer_phone: "07700 930004",
      requested_time: slot,
      scheduled_at: slot,
      duration_minutes: 45
    )

    expect do
      appointment.update!(status: "confirmed", admin: admin)
    end.to have_enqueued_job(AppointmentNotificationJob).with(appointment.id, "confirmed")

    expect(appointment.appointment_events.count).to eq(2)
    expect(appointment.appointment_events.order(:created_at).last.event_type).to eq("confirmed")
  end

  it "requires a customer phone number" do
    appointment = FactoryBot.build(
      :appointment,
      property:,
      customer_name: "Mia Hart",
      customer_email: "mia.hart@example.com",
      customer_phone: "",
      requested_time: next_booking_slot(hour: 13)
    )

    expect(appointment).not_to be_valid
    expect(appointment.errors[:customer_phone]).to include("can't be blank")
  end

  it "rejects an invalid customer phone number" do
    appointment = FactoryBot.build(
      :appointment,
      property:,
      customer_name: "Mia Hart",
      customer_email: "mia.hart@example.com",
      customer_phone: "invalid-number",
      requested_time: next_booking_slot(hour: 13)
    )

    expect(appointment).not_to be_valid
    expect(appointment.errors[:customer_phone]).to include("must be a valid phone number")
  end

  it "only allows supported appointment durations" do
    appointment = FactoryBot.build(
      :appointment,
      property:,
      customer_name: "Mia Hart",
      customer_email: "mia.hart@example.com",
      customer_phone: "07700 930009",
      requested_time: next_booking_slot(hour: 13),
      scheduled_at: next_booking_slot(hour: 13),
      duration_minutes: 50
    )

    expect(appointment).not_to be_valid
    expect(appointment.errors[:duration_minutes]).to include("is not included in the list")
  end

  it "supports customer self-service before the appointment expires" do
    appointment = FactoryBot.create(
      :appointment,
      property:,
      requested_time: next_booking_slot(hour: 15),
      scheduled_at: next_booking_slot(hour: 15)
    )

    expect(appointment.manageable_by_customer?).to be(true)
    expect(appointment.valid_access_token?(appointment.access_token)).to be(true)
  end

  describe "manage links" do
    include ActiveSupport::Testing::TimeHelpers

    let(:appointment) do
      FactoryBot.create(:appointment, property:, requested_time: next_booking_slot(hour: 15), scheduled_at: next_booking_slot(hour: 15))
    end

    it "keeps earlier links valid when later emails mint new ones" do
      first = appointment.manage_token
      appointment.update_columns(scheduled_at: appointment.scheduled_at + 2.days)
      second = appointment.manage_token

      expect(second).not_to eq(first)
      expect(appointment.valid_access_token?(first)).to be(true)
      expect(appointment.valid_access_token?(second)).to be(true)
    end

    it "expires a day after the viewing" do
      token = appointment.manage_token

      travel_to(appointment.scheduled_at + 23.hours)
      expect(appointment.valid_access_token?(token)).to be(true)
      travel_to(appointment.scheduled_at + 25.hours)
      expect(appointment.valid_access_token?(token)).to be(false)
    end

    it "is bound to one appointment" do
      other = FactoryBot.create(:appointment, property:, requested_time: next_booking_slot(hour: 11), scheduled_at: next_booking_slot(hour: 11))

      expect(other.valid_access_token?(appointment.manage_token)).to be(false)
    end

    it "rejects tampered or blank tokens" do
      expect(appointment.valid_access_token?("#{appointment.manage_token}x")).to be(false)
      expect(appointment.valid_access_token?("")).to be(false)
    end

    it "still honours an unexpired legacy digest token" do
      legacy = "legacy-token-#{SecureRandom.hex(8)}"
      appointment.update_columns(access_token_digest: described_class.access_token_digest_for(legacy), access_token_expires_at: 1.day.from_now)

      expect(appointment.valid_access_token?(legacy)).to be(true)
    end

    it "rejects an expired legacy digest token" do
      legacy = "legacy-token-#{SecureRandom.hex(8)}"
      appointment.update_columns(access_token_digest: described_class.access_token_digest_for(legacy), access_token_expires_at: 1.minute.ago)

      expect(appointment.valid_access_token?(legacy)).to be(false)
    end
  end

  it "sets the customer self-service deadline two hours before the scheduled start" do
    scheduled_at = Time.zone.local(2026, 5, 7, 9, 0)
    appointment = FactoryBot.build(:appointment, scheduled_at:, requested_time: scheduled_at)

    expect(appointment.self_service_expires_at).to eq(Time.zone.local(2026, 5, 7, 7, 0))
  end

  it "keeps the two-hour self-service deadline stable across spring DST" do
    scheduled_at = Time.zone.local(2026, 3, 29, 10, 0)
    appointment = FactoryBot.build(:appointment, scheduled_at:, requested_time: scheduled_at)

    expect(appointment.self_service_expires_at).to eq(Time.zone.local(2026, 3, 29, 8, 0))
  end

  it "keeps the two-hour self-service deadline stable across autumn DST" do
    scheduled_at = Time.zone.local(2026, 10, 25, 10, 0)
    appointment = FactoryBot.build(:appointment, scheduled_at:, requested_time: scheduled_at)

    expect(appointment.self_service_expires_at).to eq(Time.zone.local(2026, 10, 25, 8, 0))
  end

  it "closes self-service for same-day bookings already inside the two-hour cutoff" do
    travel_to(Time.zone.local(2026, 5, 7, 8, 0)) do
      scheduled_at = Time.zone.local(2026, 5, 7, 9, 30)
      appointment = FactoryBot.build(:appointment, :confirmed, scheduled_at:, requested_time: scheduled_at)

      expect(appointment.self_service_expires_at).to eq(Time.zone.local(2026, 5, 7, 7, 30))
      expect(appointment).not_to be_manageable_by_customer
    end
  end

  it "allows customer self-service at the exact two-hour cutoff" do
    travel_to(Time.zone.local(2026, 5, 7, 7, 30)) do
      scheduled_at = Time.zone.local(2026, 5, 7, 9, 30)
      appointment = FactoryBot.build(:appointment, :confirmed, scheduled_at:, requested_time: scheduled_at)

      expect(appointment).to be_manageable_by_customer
    end
  end

  it "records events for all changed fields in a single save, not just the first" do
    slot = next_booking_slot(hour: 12)
    new_slot = next_booking_slot(hour: 14)
    appointment = FactoryBot.create(:appointment, property:, admin:, requested_time: slot, scheduled_at: slot)
    event_count_before = appointment.appointment_events.count

    appointment.update!(status: "confirmed", scheduled_at: new_slot, admin:)

    new_events = appointment.appointment_events.order(:created_at).offset(event_count_before)
    event_types = new_events.pluck(:event_type)
    expect(event_types).to include("confirmed", "rescheduled")
  end

  it "records a visit outcome event when follow-up progress is updated" do
    appointment = FactoryBot.create(
      :appointment,
      :completed,
      property:,
      admin: admin,
      requested_time: next_booking_slot(hour: 10, from: Time.zone.local(2026, 3, 29, 8, 0)),
      scheduled_at: next_booking_slot(hour: 10, from: Time.zone.local(2026, 3, 29, 8, 0))
    )

    appointment.update!(visit_outcome: "feedback_requested", admin: admin)

    expect(appointment.timeline.last.event_type).to eq("feedback_requested")
    expect(appointment.timeline.last.message).to include(I18n.t("ui.appointments.visit_outcomes.feedback_requested"))
  end

  it "does not create a visit outcome event when the outcome is cleared to blank" do
    slot = next_booking_slot(hour: 12)
    appointment = FactoryBot.create(
      :appointment,
      property:,
      admin: admin,
      requested_time: slot,
      scheduled_at: slot,
      visit_outcome: "attended"
    )

    expect do
      appointment.update!(visit_outcome: "", admin: admin)
    end.not_to raise_error

    expect(appointment.timeline.pluck(:event_type)).not_to include("")
    expect(appointment.timeline.pluck(:event_type)).not_to include(nil)
  end

  it "rejects completed and no-show statuses for future appointments" do
    future_slot = next_booking_slot(hour: 14)
    appointment = FactoryBot.build(
      :appointment,
      property:,
      requested_time: future_slot,
      scheduled_at: future_slot,
      status: "completed"
    )

    expect(appointment).not_to be_valid
    expect(appointment.errors[:status]).to include("can only be marked once the appointment time has passed")

    appointment.status = "no_show"

    expect(appointment).not_to be_valid
    expect(appointment.errors[:status]).to include("can only be marked once the appointment time has passed")
  end

  it "does not allow a completed appointment to be changed back to confirmed" do
    appointment = FactoryBot.create(
      :appointment,
      :completed,
      property:,
      requested_time: next_booking_slot(hour: 10, from: Time.zone.local(2026, 3, 29, 8, 0)),
      scheduled_at: next_booking_slot(hour: 10, from: Time.zone.local(2026, 3, 29, 8, 0))
    )

    expect(appointment.update(status: "confirmed")).to be(false)
    expect(appointment.errors[:status]).to include("cannot be changed back to confirmed once completed")
  end

  it "prefers the matched user's current email for display and history" do
    matched_user = FactoryBot.create(
      :user,
      first_name: "Zoe",
      last_name: "Bates",
      email: "zoe.bates@example.com",
      mobile_number: "07700 930099"
    )
    primary = FactoryBot.create(
      :appointment,
      property:,
      customer_name: matched_user.full_name,
      customer_email: "zoe.bates@exmaple.com",
      customer_phone: matched_user.mobile_number,
      requested_time: next_booking_slot(hour: 10),
      scheduled_at: next_booking_slot(hour: 10)
    )
    sibling = FactoryBot.create(
      :appointment,
      property:,
      customer_name: matched_user.full_name,
      customer_email: "zoe.bates@older.example",
      customer_phone: matched_user.mobile_number,
      requested_time: next_booking_slot(hour: 12),
      scheduled_at: next_booking_slot(hour: 12)
    )

    expect(primary.display_customer_email).to eq(matched_user.email)
    expect(primary.customer_history).to include(sibling)
  end
end
