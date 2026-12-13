require "rails_helper"

RSpec.describe AppointmentAvailability do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:user) }
  let(:admin) { FactoryBot.create(:admin, email: "scheduler@gotthekeys.test") }
  let(:property) { FactoryBot.create(:property, user:, address_line_1: "18 Cedar Road") }
  let(:configuration) { BookingConfiguration.current }

  before do
    configure_booking_rules!
  end

  around do |example|
    travel_to(Time.zone.local(2026, 3, 30, 8, 0)) { example.run }
  end

  describe "limit behaviour" do
    it "returns all available slots when no limit is given" do
      unlimited = described_class.new(property: property, configuration: configuration).next_slots
      # Default config opens Mon–Fri 9–17 for 21 days; without a cap we get every
      # slot in the booking window (well above the old hard-coded default of 12).
      expect(unlimited.length).to be > 12
    end

    it "caps results when an explicit limit is given" do
      slots = described_class.new(property: property, configuration: configuration).next_slots(limit: 3)
      expect(slots.length).to eq(3)
    end
  end

  it "returns slots from explicit open windows on otherwise closed days" do
    FactoryBot.create(
      :availability_window,
      property:,
      kind: "open",
      starts_at: booking_time(2026, 4, 5, 10, 0),
      ends_at: booking_time(2026, 4, 5, 12, 0)
    )

    sunday_morning = booking_time(2026, 4, 5, 9, 0)
    slots = described_class.new(property: property, configuration: configuration, from: sunday_morning).next_slots(limit: 2, days_ahead: 0)

    expect(slots.map(&:starts_at)).to eq(
      [
        booking_time(2026, 4, 5, 10, 0),
        booking_time(2026, 4, 5, 11, 0)
      ]
    )
  end

  it "offers on-the-hour start times within each available window" do
    FactoryBot.create(
      :availability_window,
      property:,
      kind: "open",
      starts_at: booking_time(2026, 4, 1, 10, 0),
      ends_at: booking_time(2026, 4, 1, 12, 0)
    )

    slots = described_class.new(property: property, configuration: configuration, from: booking_time(2026, 4, 1, 9, 0)).next_slots(limit: 4, days_ahead: 0)

    expect(slots.map(&:starts_at)).to eq(
      [
        booking_time(2026, 4, 1, 10, 0),
        booking_time(2026, 4, 1, 11, 0)
      ]
    )
  end

  it "rounds the first available slot up to the next hour" do
    slots = described_class.new(
      property: property,
      configuration: configuration,
      from: booking_time(2026, 4, 1, 9, 7) + 23.seconds
    ).next_slots(limit: 1, days_ahead: 0)

    expect(slots.first.starts_at).to eq(booking_time(2026, 4, 1, 10, 0))
  end

  it "includes the currently running slot when zero lead time is configured" do
    configuration.update!(lead_time_hours: 0)

    slots = described_class.new(
      property: property,
      configuration: configuration,
      from: booking_time(2026, 4, 1, 9, 15)
    ).next_slots(limit: 2, days_ahead: 0)

    expect(slots.map(&:starts_at)).to eq(
      [
        booking_time(2026, 4, 1, 9, 0),
        booking_time(2026, 4, 1, 10, 0)
      ]
    )
  end

  it "uses the configured booking window by default" do
    configuration.update!(booking_window_days: 14)

    slots = described_class.new(property: property, configuration: configuration, from: booking_time(2026, 4, 1, 8, 0)).next_slots(limit: 500)

    expect(slots.map { |slot| slot.starts_at.to_date }.uniq.last).to eq(Date.new(2026, 4, 15))
  end

  it "rejects future slots that fall inside the lead time" do
    availability = described_class.new(property: property, configuration: configuration)

    expect(availability.slot_available?(booking_time(2026, 3, 30, 11, 0), duration_minutes: 45)).to be(false)
    expect(availability.slot_available?(booking_time(2026, 3, 30, 12, 0), duration_minutes: 45)).to be(true)
  end

  it "rejects slots that overlap blackouts" do
    FactoryBot.create(
      :availability_window,
      :blackout,
      property:,
      starts_at: booking_time(2026, 3, 30, 13, 0),
      ends_at: booking_time(2026, 3, 30, 14, 0)
    )

    availability = described_class.new(property: property, configuration: configuration)

    expect(availability.slot_available?(booking_time(2026, 3, 30, 13, 15), duration_minutes: 45)).to be(false)
    expect(availability.slot_available?(booking_time(2026, 3, 30, 14, 0), duration_minutes: 45)).to be(true)
  end

  it "treats blocking appointments as unavailable unless they are excluded" do
    appointment = FactoryBot.create(
      :appointment,
      :confirmed,
      property:,
      admin: admin,
      customer_name: "Nina Hughes",
      customer_email: "nina.hughes@example.com",
      customer_phone: "07700 930005",
      requested_time: booking_time(2026, 3, 30, 14, 0),
      scheduled_at: booking_time(2026, 3, 30, 14, 0),
      duration_minutes: 45
    )

    availability = described_class.new(property: property, configuration: configuration)
    rescheduled_start = booking_time(2026, 3, 30, 14, 45)

    expect(availability.slot_available?(rescheduled_start, duration_minutes: 45)).to be(false)
    expect(availability.slot_available?(rescheduled_start, duration_minutes: 45, excluding_appointment: appointment)).to be(true)
  end

  it "allows grouped viewing slots up to the configured window capacity" do
    slot = booking_time(2026, 4, 4, 10, 0)
    FactoryBot.create(
      :availability_window,
      :group_viewing,
      property:,
      starts_at: booking_time(2026, 4, 4, 10, 0),
      ends_at: booking_time(2026, 4, 4, 12, 0),
      capacity: 3
    )

    2.times do |index|
      FactoryBot.create(
        :appointment,
        :confirmed,
        property:,
        admin: admin,
        customer_name: "Group Viewer #{index + 1}",
        customer_email: "group#{index + 1}@example.com",
        customer_phone: format("07700 9301%02d", index),
        requested_time: slot,
        scheduled_at: slot,
        duration_minutes: 45
      )
    end

    availability = described_class.new(property: property, configuration: configuration, from: booking_time(2026, 4, 4, 8, 0))

    expect(availability.slot_available?(slot, duration_minutes: 45)).to be(true)

    FactoryBot.create(
      :appointment,
      :confirmed,
      property:,
      admin: admin,
      customer_name: "Group Viewer 3",
      customer_email: "group3@example.com",
      customer_phone: "07700 930199",
      requested_time: slot,
      scheduled_at: slot,
      duration_minutes: 45
    )

    expect(availability.slot_available?(slot, duration_minutes: 45)).to be(false)
  end

  it "requires a gap of exactly one buffer between viewings, not two" do
    FactoryBot.create(
      :appointment,
      :confirmed,
      property:,
      requested_time: booking_time(2026, 3, 31, 10, 0),
      scheduled_at: booking_time(2026, 3, 31, 10, 0),
      duration_minutes: 45
    )

    availability = described_class.new(property: property, configuration: configuration)

    # 10:00-10:45 plus a 15 minute buffer leaves 11:00 free...
    expect(availability.slot_available?(booking_time(2026, 3, 31, 11, 0), duration_minutes: 45)).to be(true)
    # ...but not a slot that starts inside the buffer.
    expect(availability.slot_available?(booking_time(2026, 3, 31, 10, 50), duration_minutes: 45)).to be(false)
  end

  describe "customer booking rules" do
    let(:availability) { described_class.new(property: property, configuration: configuration) }

    it "rejects past, out-of-window and off-grid starts only when enforced" do
      past = booking_time(2026, 3, 27, 10, 0)
      beyond_window = booking_time(2026, 4, 30, 10, 0)
      off_grid = booking_time(2026, 4, 1, 10, 7)

      [past, beyond_window, off_grid].each do |starts_at|
        expect(availability.slot_available?(starts_at, duration_minutes: 45, enforce_booking_rules: true)).to be(false)
      end

      expect(availability.slot_available?(off_grid, duration_minutes: 45)).to be(true)
      expect(availability.slot_available?(booking_time(2026, 4, 1, 10, 0), duration_minutes: 45, enforce_booking_rules: true)).to be(true)
    end

    it "accepts every slot the picker offers" do
      slots = availability.next_slots(limit: 20)

      expect(slots).to all(satisfy { |slot| availability.slot_available?(slot.starts_at, duration_minutes: configuration.slot_duration_minutes, enforce_booking_rules: true) })
    end
  end
end
