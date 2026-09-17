## Summary

<!-- What changed and why. -->

## Accessibility checklist (WCAG 2.2)

- [ ] Every new form control has a visible `<label>` (or `aria-labelledby`), hints via `form_hint_tag` + `hint_id:`, and `required_label`/`optional_label` markers.
- [ ] Heading levels are sequential and each page has exactly one `<h1>`.
- [ ] New colours were checked at ≥ 4.5:1 for text and ≥ 3:1 for controls and focus indicators, in both themes.
- [ ] Anything that moves, auto-updates or scrolls respects `prefers-reduced-motion` and can be paused.
- [ ] Dynamic changes (Turbo streams, JS updates) announce via `#live-status` or a `role="status"` element and keep keyboard focus in a sensible place.
- [ ] Repeated actions (Details, Remove, Download) have unique accessible names.
- [ ] New strings exist in all five locales (`bin/i18n_health` passes).
- [ ] `bin/rails accessibility:lint` reports no new issues.
