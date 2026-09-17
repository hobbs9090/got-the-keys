let clickHandler;

const dismissFlash = (flash) => {
  const stack = flash.closest("[data-flash-stack]");
  flash.remove();

  if (stack && stack.querySelectorAll("[data-flash]").length === 0) {
    stack.remove();
  }
};

export const bootFlashes = () => {
  if (clickHandler) return;

  clickHandler = (event) => {
    const button = event.target.closest?.("[data-flash-dismiss]");
    if (!button) return;

    const flash = button.closest("[data-flash]");
    if (flash) dismissFlash(flash);
  };

  document.addEventListener("click", clickHandler);
};

export const teardownFlashes = () => {};
