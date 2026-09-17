import { prefersReducedMotion } from "./motion";

const carouselState = new WeakMap();
const AUTOPLAY_INTERVAL = 6000;

const fillTemplate = (template, values) =>
  Object.entries(values).reduce((text, [key, value]) => text.split(`%{${key}}`).join(String(value)), template || "");

const syncToggle = (carousel) => {
  const state = carouselState.get(carousel);
  if (!state?.toggle) return;

  const playing = Boolean(state.timer);
  const label = state.toggle.querySelector("[data-carousel-toggle-label]");
  const icon = state.toggle.querySelector("[data-carousel-toggle-icon]");
  const nextLabel = playing ? state.toggle.dataset.labelPause : state.toggle.dataset.labelPlay;

  if (label && nextLabel) label.textContent = nextLabel;
  if (icon) icon.textContent = playing ? "❚❚" : "▶︎";
  state.toggle.dataset.carouselPlaying = playing ? "true" : "false";
};

const activateSlide = (carousel, nextIndex, { announce = false } = {}) => {
  const state = carouselState.get(carousel);
  if (!state) return;

  state.index = (nextIndex + state.slides.length) % state.slides.length;
  state.track.style.transform = `translateX(-${state.index * 100}%)`;

  state.slides.forEach((slide, index) => {
    const active = index === state.index;
    slide.classList.toggle("is-active", active);
    slide.setAttribute("aria-hidden", active ? "false" : "true");
  });

  state.bullets.forEach((bullet, index) => {
    const active = index === state.index;
    bullet.classList.toggle("is-active", active);
    if (active) {
      bullet.setAttribute("aria-current", "true");
    } else {
      bullet.removeAttribute("aria-current");
    }
  });

  if (announce && state.status) {
    state.status.textContent = fillTemplate(carousel.dataset.carouselStatusTemplate, {
      number: state.index + 1,
      total: state.slides.length
    });
  }
};

const stopAutoplay = (carousel) => {
  const state = carouselState.get(carousel);
  if (!state?.timer) return;

  window.clearInterval(state.timer);
  state.timer = null;
  syncToggle(carousel);
};

const startAutoplay = (carousel) => {
  const state = carouselState.get(carousel);
  if (!state || state.autoPlay !== "true" || state.slides.length < 2 || state.timer) return;
  if (state.userPaused || prefersReducedMotion()) return;

  state.timer = window.setInterval(() => {
    activateSlide(carousel, state.index + 1);
  }, AUTOPLAY_INTERVAL);
  syncToggle(carousel);
};

const setupCarousel = (carousel) => {
  if (carouselState.has(carousel)) return;

  const slides = Array.from(carousel.querySelectorAll("[data-carousel-slide]"));
  const bullets = Array.from(carousel.querySelectorAll("[data-carousel-bullet]"));
  const previousButton = carousel.querySelector("[data-carousel-prev]");
  const nextButton = carousel.querySelector("[data-carousel-next]");
  const toggle = carousel.querySelector("[data-carousel-toggle]");
  const status = carousel.querySelector("[data-carousel-status]");
  const track = carousel.querySelector(".hero-carousel__track");

  if (slides.length === 0 || !track) return;

  const state = {
    autoPlay: carousel.dataset.autoPlay,
    bullets,
    cleanup: [],
    index: slides.findIndex((slide) => slide.classList.contains("is-active")),
    slides,
    status,
    toggle,
    track,
    timer: null,
    userPaused: false
  };

  if (state.index < 0) {
    state.index = 0;
  }

  carouselState.set(carousel, state);

  const bind = (element, eventName, handler) => {
    if (!element) return;
    element.addEventListener(eventName, handler);
    state.cleanup.push([element, eventName, handler]);
  };

  bind(previousButton, "click", () => activateSlide(carousel, state.index - 1, { announce: true }));
  bind(nextButton, "click", () => activateSlide(carousel, state.index + 1, { announce: true }));
  bullets.forEach((bullet, index) => bind(bullet, "click", () => activateSlide(carousel, index, { announce: true })));

  // A visible pause/play control is required for anything that auto-updates (WCAG 2.2.2).
  bind(toggle, "click", () => {
    if (state.timer) {
      state.userPaused = true;
      stopAutoplay(carousel);
    } else {
      state.userPaused = false;
      startAutoplay(carousel);
    }
  });

  // Pause while the pointer or keyboard focus is inside the carousel; only the pointer leaving resumes it.
  bind(carousel, "pointerenter", () => stopAutoplay(carousel));
  bind(carousel, "pointerleave", () => {
    if (!carousel.contains(document.activeElement)) startAutoplay(carousel);
  });
  bind(carousel, "focusin", () => stopAutoplay(carousel));

  activateSlide(carousel, state.index);
  startAutoplay(carousel);
  syncToggle(carousel);
};

export const bootCarousels = () => {
  document.querySelectorAll("[data-carousel]").forEach(setupCarousel);
};

export const teardownCarousels = () => {
  document.querySelectorAll("[data-carousel]").forEach((carousel) => {
    const state = carouselState.get(carousel);
    if (!state) return;

    stopAutoplay(carousel);
    state.cleanup.forEach(([element, eventName, handler]) => {
      element.removeEventListener(eventName, handler);
    });
    carouselState.delete(carousel);
  });
};
