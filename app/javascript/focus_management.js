import { focusElement } from "./motion";

let summaryLinkHandler;
let streamRenderHandler;

// After a failed submit, move focus to the error summary so the errors are read immediately (WCAG 3.3.1 / 2.4.3).
const focusErrorSummary = () => {
  const summary = document.querySelector("[data-error-summary]");
  if (!summary) return;

  focusElement(summary);
};

const isFocusable = (element) => {
  if (!element || element.hidden || element.type === "hidden" || element.disabled) return false;
  if (element.getAttribute("aria-hidden") === "true") return false;

  return element.offsetParent !== null || element === document.activeElement;
};

// Error summary links jump to the offending field; if the field itself cannot take focus (hidden input behind a
// custom widget), focus the inline error message instead.
const handleSummaryLinkClick = (event) => {
  const link = event.target.closest?.("[data-error-summary-link]");
  if (!link) return;

  const fieldId = link.getAttribute("href")?.replace(/^#/, "");
  const field = fieldId ? document.getElementById(fieldId) : null;
  const errorMessage = link.dataset.errorId ? document.getElementById(link.dataset.errorId) : null;
  const target = isFocusable(field) ? field : errorMessage;
  if (!target) return;

  event.preventDefault();
  target.scrollIntoView({ block: "center" });
  focusElement(target, { preventScroll: true });
};

// When a Turbo Stream removes the element that currently has focus, move focus to the nearest surviving heading
// instead of letting it fall back to <body> (WCAG 2.4.3).
const handleStreamRender = (event) => {
  const stream = event.target;
  if (!stream || stream.action !== "remove") return;

  const removed = stream.targetElements?.[0] || document.getElementById(stream.target);
  if (!removed || !removed.contains(document.activeElement)) return;

  const container = removed.closest("section, article, main, [data-focus-after-remove]");
  const explicitTarget = removed.dataset.focusAfterRemove ? document.getElementById(removed.dataset.focusAfterRemove) : null;
  const fallback = container?.querySelector("h1, h2, h3, h4") || document.querySelector("main, #admin-main-content");
  const focusTarget = explicitTarget || fallback;

  const originalRender = event.detail.render;
  event.detail.render = (streamElement) => {
    originalRender(streamElement);
    window.requestAnimationFrame(() => focusElement(focusTarget, { preventScroll: true }));
  };
};

export const bootFocusManagement = () => {
  focusErrorSummary();

  if (!summaryLinkHandler) {
    summaryLinkHandler = (event) => handleSummaryLinkClick(event);
    document.addEventListener("click", summaryLinkHandler);
  }

  if (!streamRenderHandler) {
    streamRenderHandler = (event) => handleStreamRender(event);
    document.addEventListener("turbo:before-stream-render", streamRenderHandler);
  }
};

export const teardownFocusManagement = () => {};
