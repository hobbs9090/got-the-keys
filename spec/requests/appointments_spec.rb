require "rails_helper"

RSpec.describe "Appointments" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:user) }
  let(:owner) { FactoryBot.create(:user) }
  let(:property) { FactoryBot.create(:property, user: owner, address_line_1: "44 Mount Ephraim") }

  describe "GET /properties/:property_id/appointments/new" do
    around do |example|
      travel_to(Time.zone.local(2026, 4, 9, 8, 0)) { example.run }
    end

    before do
      configure_booking_rules!(open_weekdays: %w[1 2 3 4 5], office_opens_at: "09:00", office_closes_at: "17:00")
    end

    it "redirects back to the property booking panel" do
      sign_in(user)

      get new_property_appointment_path(property)

      expect(response).to redirect_to(property_path(property, anchor: "booking-panel"))
    end

    it "preserves the selected slot when redirecting back to the property page" do
      sign_in(user)
      slot = next_booking_slot

      get new_property_appointment_path(property, slot: slot.iso8601)

      expect(response).to redirect_to(property_path(property, slot: slot.iso8601, anchor: "booking-panel"))
    end

    it "redirects signed-out visitors to sign in before booking" do
      get new_property_appointment_path(property)

      expect(response).to redirect_to(new_user_session_path(return_to: property_path(property, anchor: "booking-panel")))
    end

    it "prefills the booking form for signed-in users on the property page" do
      sign_in(user)

      get new_property_appointment_path(property)
      follow_redirect!

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML.parse(response.body)
      email_display = document.at_css('[data-testid="appointment-customer-email-display"]')
      email_input = document.at_css('input[type="hidden"][name="appointment[customer_email]"]')

      expect(response.body).to include(%(value="#{ERB::Util.html_escape(user.full_name)}"))
      expect(response.body).to include(%(value="#{ERB::Util.html_escape(user.mobile_number)}"))
      expect(email_display.text).to include(user.email)
      expect(email_input).to be_present
      expect(email_input["value"]).to eq(user.email)
    end

    it "prevents owners from accessing the booking panel redirect" do
      sign_in(owner)

      get new_property_appointment_path(property)

      expect(response).to redirect_to(property_path(property, anchor: "booking-panel"))
      expect(flash[:alert]).to eq(I18n.t("ui.appointments.new.owner_alert"))
    end

    it "includes later slots that are still within the 21-day booking window" do
      sign_in(user)
      late_slot = booking_time(2026, 4, 20, 9, 0)
      FactoryBot.create(
        :availability_window,
        property:,
        kind: "open",
        starts_at: late_slot,
        ends_at: booking_time(2026, 4, 20, 15, 0)
      )

      get new_property_appointment_path(property)
      follow_redirect!

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(value="#{late_slot.iso8601}"))
    end
  end

  describe "POST /properties/:property_id/appointments" do
    it "marks the booking panel for autoscroll when submitted without a time slot" do
      sign_in(user)

      post property_appointments_path(property), params: {
        appointment: {
          customer_name: "Nina Hughes",
          customer_email: "nina.hughes@example.com",
          customer_phone: "07700 930005",
          requested_time: "",
          notes: ""
        }
      }

      expect(response).to have_http_status(:unprocessable_entity)
      document = Nokogiri::HTML.parse(response.body)
      booking_panel = document.at_css(%([data-testid="booking-panel"]))
      expect(booking_panel["data-autoscroll"]).to eq("true")
    end

    it "creates a pending appointment and redirects to the secure show page" do
      sign_in(user)
      slot = next_booking_slot

      expect do
        post property_appointments_path(property), params: {
          appointment: {
            customer_name: "Nina Hughes",
            customer_email: "nina.hughes@example.com",
            customer_phone: "07700 930005",
            requested_time: slot.iso8601,
            notes: "Please confirm whether parking is allocated."
          }
        }
      end.to change(Appointment, :count).by(1)

      appointment = Appointment.last
      token = CGI.parse(URI.parse(response.location).query.to_s).fetch("token").first

      expect(response).to redirect_to(appointment_path(appointment, token: token))
      expect(appointment.valid_access_token?(token)).to be(true)
      # Manage links are signed, not stored.
      expect(appointment.access_token_digest).to be_nil
      expect(appointment.attributes).not_to have_key("access_token")
      expect(appointment.status).to eq("pending")
    end

    it "adds the property to saved homes for the signed-in user" do
      sign_in(user)
      slot = next_booking_slot

      expect do
        post property_appointments_path(property), params: {
          appointment: {
            customer_name: "Nina Hughes",
            customer_email: "nina.hughes@example.com",
            customer_phone: "07700 930005",
            requested_time: slot.iso8601,
            notes: "Please confirm whether parking is allocated."
          }
        }
      end.to change(SavedProperty, :count).by(1)

      expect(user.saved_properties.find_by(property: property)).to be_present
    end

    it "ignores a tampered customer email for signed-in users" do
      sign_in(user)
      slot = next_booking_slot

      post property_appointments_path(property), params: {
        appointment: {
          customer_name: "Nina Hughes",
          customer_email: "tampered@example.com",
          customer_phone: "07700 930005",
          requested_time: slot.iso8601,
          notes: "Please confirm whether parking is allocated."
        }
      }

      appointment = Appointment.last
      token = CGI.parse(URI.parse(response.location).query.to_s).fetch("token").first

      expect(response).to redirect_to(appointment_path(appointment, token: token))
      expect(Appointment.last.customer_email).to eq(user.email)
    end

    it "does not create duplicate saved homes when already saved" do
      sign_in(user)
      slot = next_booking_slot
      FactoryBot.create(:saved_property, user:, property:)

      expect do
        post property_appointments_path(property), params: {
          appointment: {
            customer_name: "Nina Hughes",
            customer_email: "nina.hughes@example.com",
            customer_phone: "07700 930005",
            requested_time: slot.iso8601,
            notes: "Please confirm whether parking is allocated."
          }
        }
      end.not_to change(SavedProperty, :count)
    end

    it "redirects signed-out visitors to sign in instead of creating an appointment" do
      slot = next_booking_slot

      expect do
        post property_appointments_path(property), params: {
          appointment: {
            customer_name: "Nina Hughes",
            customer_email: "nina.hughes@example.com",
            customer_phone: "07700 930005",
            requested_time: slot.iso8601,
            notes: "Please confirm whether parking is allocated."
          }
        }
      end.not_to change(Appointment, :count)

      expect(response).to redirect_to(new_user_session_path(return_to: property_path(property, anchor: "booking-panel")))
    end

    it "prevents owners from booking a viewing on their own property" do
      sign_in(owner)
      slot = next_booking_slot

      expect do
        post property_appointments_path(property), params: {
          appointment: {
            customer_name: "Nina Hughes",
            customer_email: "nina.hughes@example.com",
            customer_phone: "07700 930005",
            requested_time: slot.iso8601,
            notes: "Please confirm whether parking is allocated."
          }
        }
      end.not_to change(Appointment, :count)

      expect(response).to redirect_to(property_path(property, anchor: "booking-panel"))
      expect(flash[:alert]).to eq(I18n.t("ui.appointments.new.owner_alert"))
    end
  end

  describe "GET /appointments/:public_reference" do
    it "shows the page for signed-out visitors with a valid token" do
      slot = next_booking_slot(hour: 11)
      appointment = FactoryBot.create(
        :appointment,
        property:,
        customer_name: "Owen Clark",
        customer_email: "owen.clark@example.com",
        customer_phone: "07700 930006",
        requested_time: slot,
        scheduled_at: slot
      )
      token = appointment.access_token

      get appointment_path(appointment, token:)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(appointment.public_reference)
    end

    it "drops a valid token from the URL for signed-in appointment customers" do
      appointment = FactoryBot.create(:appointment, property:, customer_email: user.email)
      token = appointment.access_token
      sign_in(user)

      get appointment_path(appointment, token:, source: "email")

      expect(response).to redirect_to("#{appointment_path(appointment)}?source=email")
      expect(response).to have_http_status(:see_other)
    end

    it "shows the page for signed-in appointment customers without a token" do
      appointment = FactoryBot.create(:appointment, property:, customer_email: user.email)
      sign_in(user)

      get appointment_path(appointment)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(appointment.public_reference)
    end

    it "redirects signed-out visitors without a token to sign in" do
      appointment = FactoryBot.create(:appointment, property:)

      get appointment_path(appointment)

      expect(response).to redirect_to(new_user_session_path(return_to: appointment_path(appointment)))
    end

    it "logs and returns not found for tampered tokens" do
      appointment = FactoryBot.create(:appointment, property:)

      expect(Rails.logger).to receive(:warn).with(include("[appointment_access_token]", "token_present=true"))

      get appointment_path(appointment, token: "tampered")

      expect(response).to have_http_status(:not_found)
    end

    it "returns not found for expired tokens" do
      appointment = FactoryBot.create(:appointment, property:)
      token = appointment.manage_token

      travel_to(appointment.scheduled_at + Appointment::MANAGE_TOKEN_GRACE + 1.hour)
      get appointment_path(appointment, token:)

      expect(response).to have_http_status(:not_found)
    end

    it "keeps the booking link working after later status emails" do
      appointment = FactoryBot.create(:appointment, property:)
      original_link_token = appointment.manage_token

      AppointmentNotifier.new(appointment, event_type: "confirmed").deliver
      AppointmentNotifier.new(appointment, event_type: "reminder").deliver

      get appointment_path(appointment, token: original_link_token)
      expect(response).to have_http_status(:ok)
    end

    it "still accepts a legacy emailed token until it expires" do
      appointment = FactoryBot.create(:appointment, property:)
      legacy = "legacy-#{SecureRandom.hex(12)}"
      appointment.update_columns(
        access_token_digest: Appointment.access_token_digest_for(legacy),
        access_token_expires_at: 1.day.from_now
      )

      get appointment_path(appointment, token: legacy)
      expect(response).to have_http_status(:ok)
    end

    it "rejects a manage token minted for a different appointment" do
      appointment = FactoryBot.create(:appointment, property:)
      other = FactoryBot.create(:appointment, property: FactoryBot.create(:property, listing_state: "published"))

      get appointment_path(appointment, token: other.manage_token)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "self-service management" do
    around do |example|
      travel_to(Time.zone.local(2026, 3, 30, 8, 0)) { example.run }
    end

    it "lets the customer open the self-service reschedule page" do
      appointment = FactoryBot.create(
        :appointment,
        property:,
        requested_time: next_booking_slot(hour: 14),
        scheduled_at: next_booking_slot(hour: 14)
      )

      token = appointment.access_token

      get edit_self_service_appointment_path(appointment, token:)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Manage your viewing")
    end

    it "lets the customer reschedule with the secure token" do
      appointment = FactoryBot.create(
        :appointment,
        :confirmed,
        property:,
        requested_time: next_booking_slot(hour: 14),
        scheduled_at: next_booking_slot(hour: 14)
      )
      token = appointment.access_token
      new_slot = property.next_available_slots(limit: 2, excluding_appointment: appointment).last

      patch reschedule_self_service_appointment_path(appointment, token: token), params: {
        appointment: { requested_time: new_slot.starts_at.iso8601 }
      }

      expect(response).to redirect_to(appointment_path(appointment, token: token))
      expect(appointment.reload.status).to eq("rescheduled")
      expect(appointment.scheduled_at).to eq(new_slot.starts_at)
    end

    it "blocks expired self-service links" do
      appointment = FactoryBot.create(
        :appointment,
        property:,
        requested_time: booking_time(2026, 3, 29, 10, 0),
        scheduled_at: booking_time(2026, 3, 29, 10, 0),
        skip_slot_validation: true
      )
      token = appointment.access_token

      get edit_self_service_appointment_path(appointment, token: token)

      expect(response).to redirect_to(appointment_path(appointment, token: token))
    end

    it "blocks stale reschedule submissions inside the two-hour cutoff" do
      appointment = FactoryBot.create(
        :appointment,
        :confirmed,
        property:,
        requested_time: booking_time(2026, 3, 30, 9, 30),
        scheduled_at: booking_time(2026, 3, 30, 9, 30),
        skip_slot_validation: true
      )
      token = appointment.access_token
      new_slot = next_booking_slot(hour: 14)

      patch reschedule_self_service_appointment_path(appointment, token: token), params: {
        appointment: { requested_time: new_slot.iso8601 }
      }

      expect(response).to redirect_to(appointment_path(appointment, token: token))
      expect(flash[:alert]).to eq(I18n.t("ui.appointments.self_service.flash.expired"))
      expect(appointment.reload.scheduled_at).to eq(booking_time(2026, 3, 30, 9, 30))
      expect(appointment.status).to eq("confirmed")
    end

    it "blocks stale cancellation submissions inside the two-hour cutoff" do
      appointment = FactoryBot.create(
        :appointment,
        :confirmed,
        property:,
        requested_time: booking_time(2026, 3, 30, 9, 30),
        scheduled_at: booking_time(2026, 3, 30, 9, 30),
        skip_slot_validation: true
      )
      token = appointment.access_token

      patch cancel_self_service_appointment_path(appointment, token: token)

      expect(response).to redirect_to(appointment_path(appointment, token: token))
      expect(flash[:alert]).to eq(I18n.t("ui.appointments.self_service.flash.expired"))
      expect(appointment.reload.status).to eq("confirmed")
    end
  end
end
