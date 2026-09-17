const propertySearchFilterState = new WeakMap();

const LISTING_TYPE_HINT_ID = "price_listing_type_hint";
const PRICE_RANGE_HINT_ID = "price_range_hint";

// aria-describedby is a space-separated id list: append and remove ids, never overwrite the attribute.
const describedByIds = (element) =>
  (element.getAttribute("aria-describedby") || "").split(/\s+/).filter(Boolean);

const addDescribedBy = (element, id) => {
  const ids = describedByIds(element);
  if (ids.includes(id)) return;
  ids.push(id);
  element.setAttribute("aria-describedby", ids.join(" "));
};

const removeDescribedBy = (element, id) => {
  const ids = describedByIds(element).filter((value) => value !== id);
  if (ids.length > 0) {
    element.setAttribute("aria-describedby", ids.join(" "));
  } else {
    element.removeAttribute("aria-describedby");
  }
};

const scrollBehavior = () =>
  window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth";

const clearPriceRangeError = (state) => {
  if (!state.priceRangeHint) return;
  state.priceRangeHint.hidden = true;
  [state.minPriceInput, state.maxPriceInput].forEach((input) => {
    input.removeAttribute("aria-invalid");
    removeDescribedBy(input, state.priceRangeHintId);
  });
};

const showPriceRangeError = (state) => {
  state.priceRangeHint.hidden = false;
  [state.minPriceInput, state.maxPriceInput].forEach((input) => {
    input.setAttribute("aria-invalid", "true");
    addDescribedBy(input, state.priceRangeHintId);
  });
  state.priceRangeHint.scrollIntoView({ behavior: scrollBehavior(), block: "nearest" });
  state.minPriceInput.focus({ preventScroll: true });
};

const updatePriceLabels = (form) => {
  const state = propertySearchFilterState.get(form);
  if (!state) return;

  const useRentalLabels = state.saleStatusSelect.value === state.rentalSaleStatusValue;
  const priceDisabled = state.priceRequiresSaleStatus && state.saleStatusSelect.value === "";

  state.minPriceLabel.textContent = useRentalLabels ? state.minPriceLabel.dataset.rentalLabel : state.minPriceLabel.dataset.defaultLabel;
  state.maxPriceLabel.textContent = useRentalLabels ? state.maxPriceLabel.dataset.rentalLabel : state.maxPriceLabel.dataset.defaultLabel;
  state.minPriceInput.removeAttribute("placeholder");
  state.maxPriceInput.removeAttribute("placeholder");
  state.minPriceInput.disabled = priceDisabled;
  state.maxPriceInput.disabled = priceDisabled;
  state.priceHints.forEach((hint) => {
    hint.hidden = !priceDisabled;
  });

  [state.minPriceInput, state.maxPriceInput].forEach((input) => {
    if (priceDisabled) {
      input.value = "";
      addDescribedBy(input, state.listingTypeHintId);
    } else {
      removeDescribedBy(input, state.listingTypeHintId);
    }
  });

  if (priceDisabled) clearPriceRangeError(state);
};

const parsePriceValue = (input) => {
  const raw = input.value.replace(/[,\s]/g, "");
  const n = parseInt(raw, 10);
  return Number.isFinite(n) ? n : null;
};

const setupPropertySearchFilters = (form) => {
  if (propertySearchFilterState.has(form)) return;

  const saleStatusSelect = form.querySelector("[data-property-search-sale-status]");
  const minPriceLabel = form.querySelector("[data-property-search-min-price-label]");
  const maxPriceLabel = form.querySelector("[data-property-search-max-price-label]");
  const minPriceInput = form.querySelector("[data-property-search-min-price-input]");
  const maxPriceInput = form.querySelector("[data-property-search-max-price-input]");
  const priceHints = Array.from(form.querySelectorAll("[data-property-search-price-hint]"));
  const priceRangeHint = form.querySelector("[data-property-search-price-range-hint]");

  if (!saleStatusSelect || !minPriceLabel || !maxPriceLabel || !minPriceInput || !maxPriceInput) return;

  const rentalSaleStatusValue = saleStatusSelect.dataset.propertySearchRentalValue;
  if (!rentalSaleStatusValue) return;

  const changeHandler = () => updatePriceLabels(form);
  saleStatusSelect.addEventListener("change", changeHandler);

  const submitHandler = (event) => {
    const state = propertySearchFilterState.get(form);
    if (!state || !state.priceRangeHint) return;

    const min = parsePriceValue(minPriceInput);
    const max = parsePriceValue(maxPriceInput);
    if (min !== null && max !== null && min > max) {
      event.preventDefault();
      showPriceRangeError(state);
    } else {
      clearPriceRangeError(state);
    }
  };
  form.addEventListener("submit", submitHandler);

  // Editing either price clears the stale range error so the fields are not left flagged invalid.
  const inputHandler = () => {
    const state = propertySearchFilterState.get(form);
    if (state && state.priceRangeHint && !state.priceRangeHint.hidden) clearPriceRangeError(state);
  };
  minPriceInput.addEventListener("input", inputHandler);
  maxPriceInput.addEventListener("input", inputHandler);

  const state = {
    saleStatusSelect,
    minPriceLabel,
    maxPriceLabel,
    minPriceInput,
    maxPriceInput,
    priceHints,
    rentalSaleStatusValue,
    priceRequiresSaleStatus: minPriceInput.dataset.propertySearchPriceRequiresSaleStatus === "true",
    listingTypeHintId: priceHints[0]?.id || LISTING_TYPE_HINT_ID,
    priceRangeHintId: priceRangeHint?.id || PRICE_RANGE_HINT_ID,
    changeHandler,
    submitHandler,
    inputHandler,
    priceRangeHint
  };

  propertySearchFilterState.set(form, state);

  form.dataset.propertySearchFiltersReady = "true";
  updatePriceLabels(form);
};

export const bootPropertySearchFilters = () => {
  document.querySelectorAll("[data-property-search-filters]").forEach(setupPropertySearchFilters);
};

export const teardownPropertySearchFilters = () => {
  document.querySelectorAll("[data-property-search-filters]").forEach((form) => {
    const state = propertySearchFilterState.get(form);
    if (!state) return;

    state.saleStatusSelect.removeEventListener("change", state.changeHandler);
    form.removeEventListener("submit", state.submitHandler);
    state.minPriceInput.removeEventListener("input", state.inputHandler);
    state.maxPriceInput.removeEventListener("input", state.inputHandler);
    delete form.dataset.propertySearchFiltersReady;
    propertySearchFilterState.delete(form);
  });
};
