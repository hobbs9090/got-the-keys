import { scrollIntoViewRespectingMotion } from "./motion";

export const bootAutoscroll = () => {
  const target = document.querySelector("[data-autoscroll]");
  if (target) {
    scrollIntoViewRespectingMotion(target, { block: "start" });
  }
};
