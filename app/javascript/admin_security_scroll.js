import { focusElement, scrollIntoViewRespectingMotion } from "./motion";

const SCROLL_SELECTOR = "[data-scroll-into-view-on-load='true']";

export const bootAdminSecurityScroll = () => {
  const panel = document.querySelector(SCROLL_SELECTOR);
  if (!panel) return;

  scrollIntoViewRespectingMotion(panel, { block: "start" });
  // Keyboard and screen-reader users need focus to move too, not just the viewport (WCAG 2.4.3).
  focusElement(panel, { preventScroll: true });
};

export const teardownAdminSecurityScroll = () => {};
