// Shared helpers so every script honours the user's reduced-motion preference (WCAG 2.3.3).
export const prefersReducedMotion = () => {
  try {
    return Boolean(window.matchMedia?.("(prefers-reduced-motion: reduce)").matches);
  } catch (_error) {
    return false;
  }
};

export const preferredScrollBehavior = () => (prefersReducedMotion() ? "auto" : "smooth");

export const scrollIntoViewRespectingMotion = (element, options = {}) => {
  element?.scrollIntoView({ behavior: preferredScrollBehavior(), ...options });
};

// Moves keyboard focus to an element that is not natively focusable (headings, panels, summaries).
export const focusElement = (element, { preventScroll = false } = {}) => {
  if (!element) return;

  if (!element.hasAttribute("tabindex")) {
    element.setAttribute("tabindex", "-1");
  }

  try {
    element.focus({ preventScroll });
  } catch (_error) {
    element.focus();
  }
};

export const announce = (message) => {
  const region = document.querySelector("[data-live-status]");
  if (!region || !message) return;

  region.textContent = "";
  window.setTimeout(() => {
    region.textContent = message;
  }, 50);
};
