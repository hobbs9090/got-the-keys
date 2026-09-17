import "@hotwired/turbo-rails";

import { bootAppointmentSlotPickers, teardownAppointmentSlotPickers } from "./appointment_slot_picker";
import { bootCarousels, teardownCarousels } from "./carousels";
import { bootModals, teardownModals } from "./modals";
import { bootNativeValidations, teardownNativeValidations } from "./native_validations";
import { bootOfferAmountInputs, teardownOfferAmountInputs } from "./offer_amount_input";
import { bootOverlayRecovery, teardownOverlayRecovery } from "./overlay_recovery";
import { bootPaginationScroll, teardownPaginationScroll } from "./pagination_scroll";
import { bootPasswordStrengthMeters, teardownPasswordStrengthMeters } from "./password_strength_meter";
import { bootPropertyListingForms, teardownPropertyListingForms } from "./property_listing_form";
import { bootPropertyMaps, teardownPropertyMaps } from "./property_maps";
import { bootPropertySearchFilters, teardownPropertySearchFilters } from "./property_search_filters";
import { bootPropertyFilterSave, teardownPropertyFilterSave } from "./property_filter_save";
import { bootAccountDeleteConfirm, teardownAccountDeleteConfirm } from "./account_delete_confirm";
import { bootAutoscroll } from "./autoscroll";
import { bootResponsiveTables, teardownResponsiveTables } from "./responsive_tables";
import { bootThemePreference, teardownThemePreference } from "./theme_preference";
import { bootFlashes, teardownFlashes } from "./flashes";
import { bootFocusManagement, teardownFocusManagement } from "./focus_management";
import { bootSessionTimeout, teardownSessionTimeout } from "./session_timeout";

const bootApplication = () => {
  bootAutoscroll();
  bootThemePreference();
  bootFlashes();
  bootFocusManagement();
  bootSessionTimeout();
  bootAppointmentSlotPickers();
  bootCarousels();
  bootModals();
  bootNativeValidations();
  bootOfferAmountInputs();
  bootOverlayRecovery();
  bootPaginationScroll();
  bootPasswordStrengthMeters();
  bootPropertyListingForms();
  bootPropertyMaps();
  bootPropertySearchFilters();
  bootPropertyFilterSave();
  bootAccountDeleteConfirm();
  bootResponsiveTables();
};

const teardownApplication = () => {
  teardownThemePreference();
  teardownFlashes();
  teardownFocusManagement();
  teardownSessionTimeout();
  teardownAppointmentSlotPickers();
  teardownCarousels();
  teardownModals();
  teardownNativeValidations();
  teardownOfferAmountInputs();
  teardownOverlayRecovery();
  teardownPaginationScroll();
  teardownPasswordStrengthMeters();
  teardownPropertyListingForms();
  teardownPropertyMaps();
  teardownPropertySearchFilters();
  teardownPropertyFilterSave();
  teardownAccountDeleteConfirm();
  teardownResponsiveTables();
};

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", bootApplication, { once: true });
} else {
  bootApplication();
}

document.addEventListener("turbo:load", bootApplication);
document.addEventListener("turbo:before-cache", teardownApplication);
