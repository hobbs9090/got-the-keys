let passwordStrengthHandlers = [];
const ANNOUNCE_DELAY_MS = 300;

const passwordInputs = () => Array.from(document.querySelectorAll("[data-password-strength-input]"));

const scorePassword = (value) => {
  let score = 0;

  if (value.length >= 6) score += 1;
  if (value.length >= 10) score += 1;
  if (/[A-Za-z]/.test(value) && /\d/.test(value)) score += 1;
  if (/[a-z]/.test(value) && /[A-Z]/.test(value)) score += 1;
  if (/[^A-Za-z0-9]/.test(value)) score += 1;

  return Math.min(score, 4);
};

export const bootPasswordStrengthMeters = () => {
  teardownPasswordStrengthMeters();

  passwordInputs().forEach((input) => {
    const meter = document.querySelector(`[data-password-strength-meter="${input.id}"]`);
    const label = document.querySelector(`[data-password-strength-label="${input.id}"]`);
    if (!meter || !label) return;

    const labels = JSON.parse(input.dataset.passwordStrengthLabels || "[]");
    let announceTimer = null;

    const applyScore = () => {
      const score = scorePassword(input.value);
      meter.value = score;
      meter.dataset.strength = String(score);

      // The label is a role="status" live region: debounce so it is announced once the user pauses,
      // not on every keystroke. The meter itself updates immediately.
      window.clearTimeout(announceTimer);
      announceTimer = window.setTimeout(() => {
        const nextLabel = labels[score] || "";
        if (label.textContent !== nextLabel) label.textContent = nextLabel;
      }, ANNOUNCE_DELAY_MS);
    };

    const handleInput = () => applyScore();
    const cancelPending = () => window.clearTimeout(announceTimer);

    input.addEventListener("input", handleInput);
    applyScore();

    passwordStrengthHandlers.push({ input, handleInput, cancelPending });
  });
};

export const teardownPasswordStrengthMeters = () => {
  passwordStrengthHandlers.forEach(({ input, handleInput, cancelPending }) => {
    input.removeEventListener("input", handleInput);
    cancelPending();
  });

  passwordStrengthHandlers = [];
};
