// Warns signed-in users before Devise's idle timeout signs them out and lets them extend the session (WCAG 2.2.1).
const state = { deadline: null, warnAt: null, ticker: null, dialog: null, extendHandler: null };

const fillTemplate = (template, values) =>
  Object.entries(values).reduce((text, [key, value]) => text.split(`%{${key}}`).join(String(value)), template || "");

const remainingText = (dialog) => {
  const secondsLeft = Math.max(0, Math.round((state.deadline - Date.now()) / 1000));
  return fillTemplate(dialog.dataset.sessionTimeoutRemainingTemplate, {
    minutes: Math.floor(secondsLeft / 60),
    seconds: secondsLeft % 60
  });
};

const openWarning = (dialog) => {
  if (dialog.open) return;

  const remaining = dialog.querySelector("[data-session-timeout-remaining]");
  if (remaining) remaining.textContent = remainingText(dialog);

  if (typeof dialog.showModal === "function") {
    dialog.showModal();
  } else {
    dialog.setAttribute("open", "");
  }

  dialog.querySelector("[data-session-timeout-extend]")?.focus();
};

const closeWarning = (dialog) => {
  if (!dialog.open) return;

  if (typeof dialog.close === "function") {
    dialog.close();
  } else {
    dialog.removeAttribute("open");
  }
};

const resetDeadline = (dialog) => {
  const timeoutSeconds = Number.parseInt(dialog.dataset.sessionTimeoutSeconds || "0", 10);
  const warningSeconds = Number.parseInt(dialog.dataset.sessionTimeoutWarningSeconds || "120", 10);
  if (!Number.isFinite(timeoutSeconds) || timeoutSeconds <= 0) return false;

  state.deadline = Date.now() + timeoutSeconds * 1000;
  state.warnAt = state.deadline - Math.min(warningSeconds, timeoutSeconds - 5) * 1000;
  return true;
};

const tick = () => {
  const dialog = state.dialog;
  if (!dialog || !state.deadline) return;

  const now = Date.now();

  if (now >= state.deadline) {
    window.clearInterval(state.ticker);
    state.ticker = null;
    // The server session has expired; reloading lets Devise redirect to sign-in with its own message.
    window.location.reload();
    return;
  }

  if (now >= state.warnAt) {
    openWarning(dialog);
    const remaining = dialog.querySelector("[data-session-timeout-remaining]");
    if (remaining) remaining.textContent = remainingText(dialog);
  }
};

const extendSession = async (dialog) => {
  try {
    const response = await fetch(window.location.href, { method: "HEAD", credentials: "same-origin", cache: "no-store" });
    // An expired session answers with a redirect to sign-in (followed by
    // fetch), so only a direct 2xx means the session really was extended.
    if (!response.ok || response.redirected) return;
  } catch (_error) {
    // A failed ping simply leaves the original deadline in place.
    return;
  }

  resetDeadline(dialog);
  closeWarning(dialog);

  const status = document.querySelector("[data-session-timeout-status]");
  if (status) status.textContent = dialog.dataset.sessionTimeoutExtendedMessage || "";
};

export const bootSessionTimeout = () => {
  teardownSessionTimeout();

  const dialog = document.querySelector("[data-session-timeout]");
  if (!dialog || !resetDeadline(dialog)) return;

  state.dialog = dialog;
  state.extendHandler = () => extendSession(dialog);
  dialog.querySelector("[data-session-timeout-extend]")?.addEventListener("click", state.extendHandler);
  state.ticker = window.setInterval(tick, 15000);
};

export const teardownSessionTimeout = () => {
  if (state.ticker) window.clearInterval(state.ticker);
  if (state.dialog && state.extendHandler) {
    state.dialog.querySelector("[data-session-timeout-extend]")?.removeEventListener("click", state.extendHandler);
  }

  state.ticker = null;
  state.dialog = null;
  state.extendHandler = null;
  state.deadline = null;
  state.warnAt = null;
};
