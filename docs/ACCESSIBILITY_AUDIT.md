# Accessibility Audit and Remediation Plan

Audit date: 2026-09-17. Codebase at commit `ca39d01`. Remediation applied 2026-09-17 (see section 8 for what changed and what remains). Target: WCAG 2.2 Level AAA where achievable, with Level AA as the mandatory floor (the level referenced by EN 301 549 and the UK Equality Act guidance). This document is the working backlog; tick items off as they land.

## 1. Scope and method

- Static review of every ERB view under `app/views` (116 files), all JavaScript behaviours under `app/javascript`, every SCSS file under `app/assets/stylesheets`, and the markup helpers in `app/helpers`.
- Rendered-HTML checks against a local server (`bin/rails server`, seeded development database) for 44 guest pages, 38 signed-in member pages and 39 admin pages: duplicate IDs, unlabelled fields, heading order, landmarks, empty link/button names, `aria-hidden` containing focusable content, `target="_blank"`, repeated link text.
- Colour-contrast ratios computed from the design tokens in `theme.scss` for light and dark themes (see Appendix A).
- Not performed (see section 6): screen-reader walkthroughs, axe-core/Lighthouse runs, 200 % zoom and 320 px reflow checks, forced-colours (Windows High Contrast) checks. Those need a browser session and are listed as to-dos.

Severity scale: **Critical** blocks a task for some users. **Serious** fails a Level A/AA criterion on many pages. **Moderate** fails A/AA on a few pages or is a substantial usability barrier. **Minor** is AAA-only, best practice, or low impact.

## 2. Executive summary

The app has a strong foundation: consistent single `<h1>` per page, real `<label>` elements almost everywhere, i18n on nearly all copy, a modal with focus trap and focus restoration, native `<details>` accordions, badges that always carry text, accessible authentication (no CAPTCHA, `autocomplete="one-time-code"`), and dark-theme colours that pass 7:1 across the board.

It does not currently conform to WCAG 2.2 Level AA. The blockers are concentrated in a small number of global systems rather than spread across pages, so the remediation is tractable:

1. **Focus indicators are effectively invisible** in the light theme (a 16 % alpha ring, 1.3:1 contrast) and `outline: none` is set globally.
2. **Colour contrast** fails for button gradients (white text on `#3a7cff` etc.), status badges (`accent` 2.2:1, `warning` 3.7:1) and the Foundation-default `success hollow` / `warning hollow` admin buttons (~1.8:1).
3. **No skip link** on either layout, and the admin layout has **no `<main>` landmark**.
4. **Flash messages are not announced** (no `role="status"`) and notices **auto-dismiss after 5 s** with no way to extend.
5. **No `prefers-reduced-motion` support** anywhere in CSS, and the hero carousel **auto-plays with no pause control**.
6. **Custom widgets mis-report state**: the slot picker toggles `aria-selected` on buttons while markup uses `aria-pressed`; time slots have no state at all; the theme toggle exposes two competing controls.
7. **Duplicate IDs on every page** (cookie banner hidden fields) and across repeated per-item forms (photos, floor plans, documents, booking weekdays), which breaks `<label for>` association.
8. **Devise 30-minute idle timeout with no warning**, and legal/financial submissions (offers, rental applications) with no review or confirm step.
9. **Turbo Stream removals drop keyboard focus to `<body>`** and announce nothing.

Estimated effort to reach AA: roughly 4 to 6 focused engineering days, most of it in `theme.scss`, the two layouts, `_flashes`, the slot picker, and the form helpers. AAA items are a further 3 to 5 days plus ongoing process changes.

## 3. Findings

Each finding: location, WCAG success criterion, severity, problem, fix.

### 3.1 Global layout and chrome

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| G1 | `app/views/layouts/application.html.erb:30`, `admin.html.erb:26` | 2.4.1 Bypass Blocks | Serious | No "Skip to content" link. `main#main-content` already has `tabindex="-1"`, so only the link is missing. | Add `<a class="skip-link" href="#main-content">Skip to main content</a>` as the first child of `<body>`, visually hidden until focused. Same for admin (`#admin-main-content`). |
| G2 | `app/views/layouts/admin.html.erb:65` | 1.3.1, 2.4.1 | Serious | Content region is a `<div>`; admin pages have no `main` landmark (confirmed on all 39 crawled admin pages). | Change to `<main class="admin-main" id="admin-main-content" tabindex="-1">`. |
| G3 | `app/views/layouts/_flashes.html.erb:4-9` | 4.1.3 Status Messages | Serious | Flash container has no live-region role, so screen readers are not told about "Saved", "Signed in", errors, etc. after a redirect. | Render `flash--notice`/`success` inside `role="status"`, `flash--alert`/`error` inside `role="alert"`. Keep the container in the DOM on every page (empty) so injected messages are announced. |
| G4 | `app/views/layouts/_flashes.html.erb:13-27` | 2.2.1 Timing Adjustable | Serious | Notices are removed after 5 s with no way to pause, extend or turn off. | Remove auto-dismiss, or add a visible Dismiss button and only auto-dismiss after ≥ 20 s and never while hovered/focused. |
| G5 | `app/views/layouts/_theme_toggle.html.erb:4-56` | 4.1.2, 1.3.1 | Moderate | Three competing controls: a `show-for-sr` `<label>` for the select, a hidden native `<select>` that is still in the tab order, and three `aria-pressed` buttons. `aria-label` on the `theme-toggle__segments` `<div>` is ignored (no role). Keyboard users tab through four stops for one setting and hear the theme twice. | Keep one mechanism. Recommended: buttons in `<div role="group" aria-labelledby="theme-label">`, remove the native select (or make it the only control on no-JS via `<noscript>`). |
| G6 | `app/views/layouts/_language_dropdown.html.erb:3-10,12` | 4.1.2, 2.4.6 | Moderate | `aria-label` on the menu `<div>` has no role; the `<summary>` `aria-label` replaces its visible text ("EN") so voice-control users saying "click EN" may fail. `aria-current="true"` on a language link should be `aria-current="true"` only on the current locale (it is) but the menu has no list semantics. | Use `<ul>`/`<li>`, give the menu `role="group" aria-labelledby`, keep the summary visible text as the name with a visually-hidden expansion ("Language: English"). Add `lang` and `hreflang` on each option link. |
| G7 | `app/views/layouts/_cookie_consent.html.erb:4` | 4.1.2 | Minor | `role="dialog"` on a non-modal banner plus `aria-live="polite"`; the dialog is not focused, so the role is misleading. | Use `<section aria-labelledby="cookie-banner-title">` (a region) and drop `aria-live`, or make it a real dialog and move focus to it on first visit. |
| G8 | `app/views/cookie_policy/_preferences_actions.html.erb:3-4,9-10` | 4.1.1 / 1.3.1 | Serious | `hidden_field_tag :preference` and `:return_to` are rendered in two forms, so `id="preference"` and `id="return_to"` are duplicated on **every public page** (confirmed by the crawl). | Pass `id: nil` or unique ids (`preference_all`, `preference_essential`). |
| G9 | `app/views/shared/_modal.html.erb:9` | 1.3.1 | Minor | Dialog title is always `<h4>` regardless of the host page's outline. | Accept a `heading_level:` local (default `h2`). |
| G10 | `app/javascript/modals.js:19-21` | 2.4.3 | Minor | Initial focus lands on the "×" close button, so the dialog body is only read if the user navigates backwards. | Focus the `.site-modal__dialog` (already `tabindex="-1"`) or the heading; add `aria-describedby` for the body copy. |
| G11 | `app/views/layouts/_footer.html.erb`, `application.html.erb` | 3.1.2 / SEO | Minor | No `<link rel="alternate" hreflang>` for the five locales. | Emit alternate links in `<head>`. |
| G12 | `app/views/layouts/mailer.html.erb:2` | 3.1.1 Language of Page | Serious | Mail `<html>` has no `lang`, no `<head>`, no `<title>`, no charset. | `<html lang="<%= I18n.locale %>">`, add head with title = subject. Add `.text.erb` twins for every mail (none exist). |
| G13 | `app/views/*_mailer/*.html.erb`, `devise/mailer/*` | 1.3.1, 2.4.6 | Minor | No headings in any email body. | Add an `<h1>` matching the subject. |

### 3.2 Colour, contrast and focus (stylesheets)

Measured ratios are in Appendix A. AA requires 4.5:1 for text under 24 px (or 18.7 px bold), 3:1 for UI components and focus indicators. AAA requires 7:1 / 4.5:1.

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| C1 | `theme.scss:301-309` and `:275-280`, `:2104-2108`, `:4130-4135`, `components/_site_chrome.scss:280-284,359-364,445-449`, `_property_trust.scss:99-102` | 2.4.7 Focus Visible, 1.4.11 Non-text Contrast, 2.4.13 Focus Appearance (AAA) | **Critical** | Global `outline: none` on `a`, `.button`, `select`, `textarea`, inputs; replaced by `box-shadow: 0 0 0 4px var(--color-focus-ring)` where the ring is `rgba(20,87,214,0.16)` = **1.28:1** on white (dark theme 1.74:1). Keyboard focus is essentially invisible. | Define one `:focus-visible` rule: `outline: 3px solid var(--color-primary-strong); outline-offset: 2px;` (8.7:1 light) and remove every `outline: none`. Keep the soft ring as decoration only. Add a `forced-colors` fallback (`outline-color: Highlight`). |
| C2 | `theme.scss:124-129` (`--button-*-end`), `:58-63` dark | 1.4.3 Contrast (Minimum) | Serious | White button text on gradient ends: primary end `#3a7cff` **3.81:1**, secondary `#0f8b8d`→`#1fb7b8` **4.12 / 2.46:1**, alert end `#e05a4f` **3.66:1**. Dark theme: primary **4.48 / 2.90**, secondary **3.47 / 2.10**, alert **3.90 / 2.52**. Button text is ~15 px bold, so 4.5:1 applies. | Flatten gradients to a single colour that passes (light primary `#1457d6` 6.2:1, secondary `#0f7577`, alert `#b83226`), or keep gradients only as a hover effect on a passing base. For dark theme use dark text on the light-blue buttons or darker fills. |
| C3 | `theme.scss:4255-4258` (`.badge--accent`), tokens `:90` | 1.4.3 | Serious | Accent badge text `#ff7a18` at 12.8 px: **2.24:1** on its tint, 2.61:1 on white. Used for "For sale", "Rescheduled", "Completed", "Contacted", "Referencing", "Alerts on". | Add `--color-accent-text: #9a3f00` (≥ 4.5:1) for text; keep orange for fills. |
| C4 | `theme.scss:4240-4248` | 1.4.3 | Moderate | `.badge--warning` `#b06a00` **3.74:1** on tint; `.badge--success` `#117d57` **4.24:1** on tint. | Darken to `#8a5200` / `#0d5f43`, or raise badge text to 14 px bold with the same colours checked. |
| C5 | Foundation defaults via `_foundation_runtime.scss:6`; used at `admin/appointments/index.html.erb:93`, `show.html.erb:72,74` | 1.4.3 | **Critical** (admin) | `button success hollow` / `button warning hollow` are never restyled, so Foundation's `#3adb76` / `#ffae00` text renders at ~1.8:1. The "Confirm" and "No-show" actions are nearly unreadable. | Add `.button.success.hollow` and `.button.warning.hollow` rules using `--color-success` / `--color-warning` (then C4 colours), or set `$foundation-palette` before importing Foundation. |
| C6 | `theme.scss:74` (`--color-muted #5b6477`) used in ~45 places for hints, eyebrows, meta text | 1.4.6 Contrast (Enhanced) | Minor (AAA) | 5.7–5.9:1 passes AA, fails 7:1. Same for `--color-primary` link text (6.0:1), footer muted (6.2:1), placeholders (4.7:1). | For AAA: muted `#4a5266`, primary text `#0d42a3`, placeholder `#5a6478`. |
| C7 | `theme.scss:110-112` (`--color-line`, `--color-field-border`) | 1.4.11 Non-text Contrast | Moderate | Input borders are `rgba(20,37,63,0.16)` = **1.38:1** against white, so field boundaries are not perceivable for low-vision users. | Use ≥ 3:1 border (`rgba(20,37,63,0.55)` ≈ 3.2:1) or a solid `#6b7891`. Dark theme border 1.79:1 needs the same. |
| C8 | `theme.scss:610-621`, `:3776-3779`, `components/_admin_shell.scss:403-413,675-681`, `_qa_version_box.scss:36-43` | 1.4.4 / 1.4.12 / readability | Minor | Uppercase, letter-spaced eyebrow/pill text at 0.72–0.78 rem (11.5–12.5 px). Combined with C6 colours this is the least legible text on the site. | Minimum 0.8125 rem (13 px) and heading colour for anything that carries information. |
| C9 | `theme.scss:1250`, `:382`, `:2357` | 1.4.1 Use of Color | Moderate | Body links have no underline (`a` rule sets colour only; underline exists on one class). Primary blue vs ink is 2.5:1, so links in prose are identified by colour alone. | `a:not(.button):not([class*="card"]) { text-decoration: underline; text-underline-offset: .15em }` in running text. |
| C10 | `components/_admin_security.scss:99-101` | 1.4.3 | Minor (latent) | `opacity: 0.56` on inactive control text will drop below 4.5:1 if used. | Use a passing colour instead of opacity. |

### 3.3 Motion and timing

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| M1 | Entire `app/assets/stylesheets` | 2.3.3 Animation from Interactions (AAA), 2.2.2 | Serious | No `@media (prefers-reduced-motion: reduce)` anywhere. Hero track slides (`_hero_carousel.scss:19`), `rise-in` keyframes (`theme.scss:4479`), hover translateY transitions, body colour transitions. JS `scrollIntoView({behavior:"smooth"})` in `autoscroll.js`, `appointment_slot_picker.js:79`, `admin_security_scroll.js`, and `property_search_filters.js` ignore the preference (only `pagination_scroll.js` checks it). | Add a global reduced-motion block that sets `animation: none; transition-duration: .01ms; scroll-behavior: auto`. Add a shared `preferredScrollBehavior()` helper (already in `pagination_scroll.js`) and use it in all four scripts. |
| M2 | `app/views/welcome/_hero_carousel.html.erb:1`, `app/javascript/carousels.js:2,32-39,87-108` | 2.2.2 Pause, Stop, Hide | **Critical** | Carousel auto-advances every 6 s. It pauses on hover/focus but **resumes on focusout**, and there is no visible Pause/Play control. | Add a Pause/Play `<button aria-pressed>` inside the region; do not auto-resume after focus leaves; do not start autoplay at all under `prefers-reduced-motion`; announce slide changes only when user-initiated. |
| M3 | `app/models/user.rb:27`, `app/models/admin.rb:6`, `config/initializers/devise.rb:141` | 2.2.1 Timing Adjustable, 2.2.6 Timeouts (AAA) | Serious | Devise `:timeoutable` with default 30-minute idle timeout; no warning, no extend, no draft persistence for long forms (property listing, rental application, offer). | Either state the timeout on long forms and persist drafts, or add a warning dialog ≥ 2 min before expiry with an "extend session" button. For AAA (2.2.6) also tell users that data is kept for at least 20 h or persist drafts server-side. |
| M4 | `app/views/layouts/_flashes.html.erb` | 2.2.1 | Serious | See G4. | See G4. |

### 3.4 Forms

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| F1 | `app/helpers/application_helper.rb:415-428` | 1.3.1, 3.3.2 | Moderate | `form_control_options` overwrites any caller-supplied `aria-describedby` with the error id and has no hint support, so **no hint paragraph anywhere is programmatically associated** with its input (password rules, phone format, image requirements, OTP help, etc.). | Append rather than replace; add `hint_id:` param; render hints with ids. Affected views: `devise/registrations/new:76`, `edit:60-72`, `passwords/edit:36`, `sessions/new:44,84`, `enquiries/new:29`, `offers/new:38`, `rental_applications/new:38`, `properties/_form:108,110,149`, `admin/booking_configurations/show:41,46`. |
| F2 | `app/helpers/application_helper.rb:430-435` and every form | 3.3.2 | Moderate | `required` is set on inputs but there is no visible required/optional indicator or form-level note anywhere. | Render "(required)" or "(optional)" in `form_label_options`, plus a note at the top of forms. |
| F3 | `app/views/enquiries/new.html.erb:15,20,25`, `offers/new.html.erb:15,27,33`, `rental_applications/new.html.erb:15,27,33`, `contact_us/index.html.erb:86-112` | 1.3.5 Identify Input Purpose | Serious | Name, email and phone fields lack `autocomplete` tokens (`appointments/new` has them and is the model to copy). Contact form fields also lack `name` attributes. | Add `autocomplete="name" / "email" / "tel"`. |
| F4 | `app/views/contact_us/index.html.erb:86` | 3.3.1, 4.1.3 | Serious | The contact `<form>` has no `action`, `method` or JS handler; Submit reloads the page silently with no success or error feedback. | Wire to a real endpoint with a `role="status"` confirmation, or label it clearly as a demo form and disable submit. |
| F5 | `app/views/viewing_times/new.html.erb:16-22` | 1.3.1, 4.1.2 | Serious | `f.datetime_select` renders five `<select>`s each with ids `_1i…_5i`; `f.label :start_time` matches none, so ten selects have no accessible name. | Replace with `f.datetime_local_field :start_time, step: 900` (single labelled control), or wrap each group in `<fieldset><legend>` and `aria-label` each select. |
| F6 | `app/views/photos/index.html.erb:20-54,110-142`, `floor_plans/index.html.erb:20-77`, `property_documents/index.html.erb:63-95`, `admin/booking_configurations/show.html.erb:51-55` | 4.1.1, 1.3.1 | Serious | The add form and every per-item edit form use the same model name, so ids like `photo_caption` repeat once per form; `<label for>` binds only to the first. Booking rules weekday checkboxes all share `booking_configuration_open_weekdays_` (confirmed in crawl). | `form_with ..., namespace: dom_id(record)` per form; explicit `id:` per weekday checkbox. |
| F7 | `app/views/appointments/_slot_picker.html.erb:48` vs `app/javascript/appointment_slot_picker.js:27` | 4.1.2 Name, Role, Value | Serious | Markup sets `aria-pressed` on date buttons; JS toggles `aria-selected` (invalid on `<button>`). After the first click the announced state is wrong. | In `setSelectedDate` set `aria-pressed`; delete `aria-selected`. |
| F8 | `_slot_picker.html.erb:79-91`, `appointment_slot_picker.js:41-43` | 4.1.2, 1.4.1 | Serious | Time-slot buttons carry no state attribute; selection is shown by background tint only. | Add and toggle `aria-pressed`, or implement as `role="radiogroup"` with roving tabindex. |
| F9 | `_slot_picker.html.erb:11,17-23,27` with `appointments/new.html.erb:42,55` | 1.3.1, 3.3.1, 4.1.3 | Moderate | Visible label targets the hidden input; summary text is replaced via `innerHTML` with no live region; `aria-label` on a plain `<div>` is ignored; errors on `requested_time` are not linked to any control. | Convert the label to a `<fieldset><legend>`; `role="status"` on the summary; `role="group" aria-labelledby` on calendar and time groups; put `aria-describedby` on the group when there is an error. |
| F10 | `app/views/devise/registrations/new.html.erb:78-79`, `app/javascript/password_strength_meter.js:26-31` | 4.1.2, 4.1.3 | Moderate | `<meter>` has no accessible name; strength text is updated with no live region. | `aria-labelledby` on the meter; `role="status"` on the label span (debounced). |
| F11 | `devise/registrations/new.html.erb:90-99`, `:57-60` | 3.3.2 | Minor | Terms checkbox has no `required` attribute and contains a nested link inside its `<label>`; language select is model-required but not `required`. | Add `required`; move the terms link outside the label. |
| F12 | `devise/registrations/new.html.erb:46`, `edit.html.erb:41` | 1.3.5 | Minor | Mobile number is `text_field`, not `telephone_field`. | Use `f.telephone_field`. |
| F13 | `shared/_errors.html.erb:2`, `app/helpers/devise_helper.rb:14-19`, `properties/show.html.erb:119` + `autoscroll.js` | 3.3.1, 2.4.3 | Moderate | Error summaries are server-rendered with `aria-live` (never announced on a fresh page), are not focused, do not link to fields, and Devise's wrapper has `id="error_explanation errors"` (space in id). `autofocus` then lands on the first field regardless of which one errored. | One shared partial: `tabindex="-1"`, focused on load when errors exist, each message a link to its field. Remove `autofocus` when errors exist. |
| F14 | `properties/_filters.html.erb:42-55`, `property_search_filters.js:23-27,62-67` | 3.3.1, 3.3.2 | Moderate | The "choose a listing type first" hint is `visually-hidden` only; range-inversion error sets no `aria-invalid` and does not move focus; `aria-describedby` is overwritten rather than appended. | Show the hint; set `aria-invalid` on both price fields and focus the first; maintain a space-separated describedby list; wrap min/max in `<fieldset><legend>Price range</legend>`; put currency in labels. |
| F15 | `admin/enquiries/show.html.erb:73-106`, `admin/offers/show.html.erb:33-51`, `admin/rental_applications/show.html.erb:35-61`, `photos/index.html.erb:20-54`, `floor_plans/index.html.erb:20-69`, `property_documents/index.html.erb:66-84` | 3.3.1 | Moderate | These forms do not use `form_control_options` / `field_error_messages` (and some omit the errors partial), so failed saves have no field-level error association. | Adopt the helper trio consistently. |
| F16 | `admin/booking_configurations/show.html.erb:50-58,41,46`, `admin/demo_scenarios/index.html.erb:95-117` | 1.3.1, 3.3.2 | Moderate | Checkbox group headed by an orphan `<label>`; open/close times are free text with placeholder-only format; "AI mode dependent settings" pseudo-legend is a `<div>`. | `<fieldset><legend>`; `type="time"`; real legend. |
| F17 | `admin/demo_scenarios/_seed_reset_gate.html.erb:51-64` | 3.3.6 Error Prevention (All) | Moderate | Reset requires exact case-sensitive transcription of a scenario key; the phrase is in the label and a vanishing placeholder. | Keep the phrase visible next to the input, match case-insensitively, or use an acknowledgement checkbox plus confirm dialog. |
| F18 | `photos/index.html.erb:39-47,124-133`, `photo_primary_radios.js` | 1.3.1, 4.1.2 | Moderate | "Primary" radios live in separate forms with different names, faked into a group by JS; arrow keys do not move between them and un-checking is visual only. | One form with a real radio group in a `<fieldset>`, or a checkbox per photo handled server-side. |
| F19 | `offers/new.html.erb:19`, `rental_applications/new.html.erb:19-29`, `shared/_account_email_display.html.erb` | 1.3.1 | Minor | Signed-in users get a `<label for="offer_buyer_email">` that points at a hidden field; the visible email is unlabelled. | Render a `readonly` input with the label plus hidden field, or `<output aria-labelledby>`. |
| F20 | `offers/new.html.erb:43-73`, `offer_amount_input.js:44-52` | 3.3.2 | Minor | Arrow keys change the amount by £1,000 with no hint or announcement. | Describe via `aria-describedby`; consider `role="spinbutton"` with `aria-valuenow`. |
| F21 | `devise/sessions/new.html.erb:56` | 4.1.3 | Minor | `role="alert"` combined with `aria-live="polite"` is contradictory and server-rendered. | Drop `aria-live`; focus the message on load. |
| F22 | `appointments/new.html.erb:60` | 3.3.2 | Minor | Notes guidance is placeholder-only. | Visible hint linked by `aria-describedby`. |
| F23 | All forms with `autofocus` (12 views) | 2.4.3 | Minor | `autofocus` skips the page heading and context for screen-reader users, and on edit pages jumps past the summary. | Remove `autofocus` except on single-purpose pages (sign-in), never when errors are present. |

### 3.5 Error prevention for legal, financial and destructive actions

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| E1 | `offers/new.html.erb`, `app/controllers/offers_controller.rb:19-25`; `rental_applications/new.html.erb`, controller `:18-24` | 3.3.4 Error Prevention (Legal, Financial, Data), 3.3.6 (AAA) | Serious | Submitting an offer or a rental application is a single step: no review screen, no confirmation checkbox, and withdrawal is available only to signed-in users whose email matches. Guest submissions are neither reviewable nor reversible. | Add a review step (echo amount, property, contact details) before create, or a "I confirm this offer of £X" checkbox; allow withdrawal via emailed reference for guests. |
| E2 | `appointments/show.html.erb:68`, `offers/show.html.erb:34-38`, `rental_applications/show.html.erb:34-38` | 3.3.4 | Moderate | Cancel viewing / Withdraw offer / Withdraw application are one-click with no confirmation (a `withdraw_offer_confirm` string already exists in `ui.en.yml:458` and is unused). | `form: { data: { turbo_confirm: ... } }`. |
| E3 | `admin/security/show.html.erb:57-58` | 3.3.4 | Serious | "Regenerate backup codes" and "Disable two-factor" execute on one click with no confirmation or re-authentication. | Confirm dialog or typed OTP. |
| E4 | `admin/appointments/index.html.erb:94`, `show.html.erb:72-75`, `admin/properties/show.html.erb:56-61`, `admin/demo_scenarios/show.html.erb:13`, `admin/properties/_saved_filters.html.erb:53`, `properties/_saved_searches_cards.html.erb:31` | 3.3.4 | Moderate | Customer-visible or terminal state changes (cancel booking, mark no-show, mark Sold/Withdrawn, apply scenario, remove saved search) are single-click. | Add `turbo_confirm`; hide transitions invalid for the current state. |
| E5 | `photos/index.html.erb:137-140`, `floor_plans/index.html.erb:72-75`, `property_documents/index.html.erb:90-93`, `properties/_form.html.erb:213-216` | 4.1.2, 2.4.4 | Moderate | Delete actions are `link_to ... data: { turbo_method: :delete }` (announced as links, break without JS) and all read "Remove". | `button_to ... method: :delete` with a visually-hidden item name. |
| E6 | `admin/security/show.html.erb:100-106` | 3.3.4 (spirit) | Minor | Backup codes shown once with no copy/download or acknowledgement. | Add copy/download and an "I have saved these" step. |

### 3.6 Headings, landmarks, links and structure

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| S1 | `for_sale/index.html.erb:16-21`, `for_rent/index.html.erb:16-21`, `searches/index.html.erb:16-21`, `admin/properties/index.html.erb:49` | 1.3.1, 2.4.10 (AAA) | Moderate | Property cards use `<h3>` directly after the page `<h1>` (confirmed "h1→h3" on all catalogue pages in the crawl). | Add an `<h2>` ("Results", may be visually hidden) or make the card level a local. |
| S2 | `properties/mine.html.erb:32`, `_owner_properties_section.html.erb:17,46,58`, `:99,144,190` | 1.3.1 | Serious | Cards inside an `<h2>` section use `<h2>`; group titles are `<p>` styled as headings; empty states use `<h3>`. | h3 for cards, h4 for sub-sections, real headings for group titles, `<p><strong>` for empty states. |
| S3 | `properties/show.html.erb:123,147` | 1.3.1 | Moderate | In the booking aside an `<h3>` precedes the aside's `<h2>`. | Put the aside's `<h2>` first. |
| S4 | `members/index.html.erb:18,20` | 1.3.1, 2.4.6 | Serious | Two column headers both use `members.properties_for_sale`; the rental column is mislabelled. | Use `members.properties_for_rent`. |
| S5 | `members/index.html.erb:13-23`, `users/show.html.erb:39-43` | 1.3.1 | Moderate | Tables lack `<caption>`, `<th scope>`, and (users/show) `<thead>`. | Add all three. |
| S6 | `app/views/kaminari/_paginator.html.erb:9`, `_page.html.erb:11`, `_prev/_next/_first/_last` | 1.3.1, 2.4.8, 4.1.2 | Serious | Pagination is a `<div>` (no `nav`/label), rendered twice per page; current page has no `aria-current="page"`; links are bare numbers; "« First"/"‹ Prev" glyphs are read aloud; `aria-disabled` on role-less spans. | `<nav aria-label="Results pages">`; `aria-current="page"`; visually-hidden "Page " prefix; wrap glyphs in `aria-hidden` spans; override `views.pagination.*` locale strings with "Previous"/"Next". |
| S7 | `properties/_property.html.erb:22,86` and all admin/member lists (`admin/appointments/index:92-94`, `admin/customers/index:52`, `admin/offers/index:25`, `admin/rental_applications/index:25`, `admin/properties/index:56`, `admin/properties/show:155`, `properties/mine:115-116,159,205`, `_saved_searches_cards:30-31`, `property_documents/index:89`, `blog/index:46-65`) | 2.4.4 Link Purpose (In Context), 2.4.9 (AAA) | Moderate (Serious in admin) | Repeated "View property" ×12, "Details" ×10–14, "Open" ×12, "View bookings" ×25, "Remove", "Download", "Read the full post" ×4 with no programmatic context (enclosing `<div>`/`<article>` is not a heading, list item or cell). Property cards also have two adjacent links to the same URL. | Per-item accessible names (`aria-labelledby="<heading-id> <link-id>"` or a visually-hidden suffix); drop the duplicate card link; give cards a heading and use `<ul>/<li>`. |
| S8 | `properties/_property_sidebar.html.erb:21` | 2.4.4 | Serious | "Read more" links to the home page. | Descriptive text and correct target. |
| S9 | `properties/show.html.erb:99`, `contact_us/index.html.erb:155,177` | 3.2.5 (AAA), G201 | Moderate | `target="_blank"` with no warning. | Append "(opens in new tab)" visibly or in sr-only text. |
| S10 | `welcome/_hero_carousel.html.erb:19` | 2.4.6 | Serious | Slide-picker `<nav>` is labelled with the "Next slide" string (copy-paste error). Region label is "Home". | `role="group" aria-label="Choose slide"`; region `aria-label="Featured properties"` with `aria-roledescription="carousel"`; slides `role="group" aria-roledescription="slide" aria-label="1 of 5"`. |
| S11 | `welcome/_hero_carousel.html.erb:21`, `_hero_carousel.scss:77-85` | 2.5.8 Target Size (Minimum), 2.5.5 (AAA) | Serious | Bullet buttons are 12.8 px with 8.8 px gaps (< 24 px including spacing). | 24 px minimum hit area (44 px for AAA) via padding, keep the dot visual. Also measure theme-toggle options, language summary and `.button.tiny` at 320 px. |
| S12 | Unnamed `<section>`/`<aside>` landmarks: `welcome/index:12-29`, `_metric_strip:1`, `properties/index:23`, `properties/show:6,60,294`, `blog/index:31,68,112`, `about_us:38,86`, `how_it_works:92,176`, `legal:57,116`, `cookie_policy:10,52`, `admin/qa/index:11,99`, `admin.html.erb:28` | 1.3.1 | Minor | Many anonymous landmarks; screen-reader landmark lists become noise. | `aria-labelledby` the section's heading or use `<div>`. Remove the admin sidebar `<aside>` wrapper (keep the labelled `<nav>`). |
| S13 | `app/views/admin/**/index.html.erb` "admin-list" pattern; `properties/mine:106-214` | 1.3.1 | Minor | Record lists are `<div>` stacks; no list semantics or counts. | `<ul>/<li>`. |
| S14 | `admin/properties/_saved_filters.html.erb:4-12` | 1.3.1, 4.1.2 | Moderate | `<summary>` contains a `<div>` with `<p>` and `<h2>`; heading semantics inside a button role are dropped. | Keep summary text short and phrasing-only; place the `<h2>` outside. |
| S15 | `admin/appointments/index.html.erb:12-16`, `admin/properties/show.html.erb:54-63` | 1.4.1, 4.1.2 | Moderate | Active view / current listing-state shown by class only. | `aria-current="page"` / `aria-current="true"` plus visually-hidden "(current)". |
| S16 | `admin/appointments/index.html.erb:103-120`, `theme.scss:4403-4416` | 1.4.1 Use of Color | Serious | Calendar entries convey booking status by background tint only. | Include the status text (may be visually hidden) inside each entry. |
| S17 | `contact_us/index.html.erb:39-47`, `how_it_works:107-119`, `legal:105-107` | 1.3.1 | Minor | Decorative "01/02/03" numerals are read as part of link names. | `aria-hidden="true"` on the numerals or use `<ol>`. |
| S18 | `properties/index.html.erb:15` | 4.1.3 | Minor | `role="status"` on a static server-rendered count. | Remove. |
| S19 | `theme.scss:3304-3315`, `_insight_accordion.scss:30-45` | 4.1.2 | Minor | CSS-generated "+"/"−" text is read into the summary's name. | Use `content: "+" / ""` alternative-text syntax. |

### 3.7 Images and non-text content

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| I1 | `app/helpers/properties_helper.rb:26,36,46` (all listing images) | 1.1.1 | Moderate | Alt text is the marketing headline, which is repeated as visible text next to the image and does not describe the photo. | A dedicated alt field (e.g. "Front exterior of 18 Cedar Road") or `alt=""` where the headline is adjacent. In admin summaries use `alt=""`. |
| I2 | `welcome/_hero_carousel.html.erb:12-14`, `shared_helper.rb:2-20` | 1.1.1, 4.1.2 | Moderate | Every hero slide is `alt=""` yet the carousel exposes Previous/Next/slide controls; screen-reader users operate controls that change nothing perceivable. | Give slides meaningful alt text and slide labels, or hide the whole hero from AT. |
| I3 | `admin/security/show.html.erb:71-73`, `admin_helper.rb:2-14` | 1.1.1 | Moderate | Inline 2FA QR SVG has no `role="img"`, `<title>` or `aria-hidden` (a manual key is provided). | `svg_attributes: { role: "img", "aria-label": ... }` or `aria-hidden="true"`. |
| I4 | `location/show.html.erb:12`, `property_maps.js:13`, `admin/appointments/index:39-47`, `admin/appointments/edit:34-56`, `devise/shared/_links.erb:43` | 3.1.2 Language of Parts | Minor | Hard-coded English strings inside localised pages. | Move to i18n. |
| I5 | `blog/index.html.erb:47,93`, `blog/show:14`, `about_us:55`, `admin/properties/show:96-104` | 1.1.1 | Minor | Alt duplicates adjacent title text. | `alt=""` inside titled links, or describe the image. |
| I6 | `app/helpers/application_helper.rb:384` | 1.1.1 | Minor | `pixel_density_image_tag` silently defaults to `alt=""`. | Require the `alt:` keyword. |
| I7 | `properties/_property.html.erb:42`, `properties/show:111`, `admin/demo_scenarios/index:11` | 2.4.4 | Minor | Download links do not disclose file type/size. | "Brochure (PDF, 2 MB)". |

### 3.8 Dynamic content, Turbo and focus management

| # | Location | SC | Sev | Problem | Fix |
|---|---|---|---|---|---|
| D1 | `saved_properties/destroy.turbo_stream.erb`, `saved_searches/destroy.turbo_stream.erb`, `properties/mine.html.erb:57`, `admin/properties/_saved_filters.html.erb:53` | 4.1.3, 2.4.3 | Serious | Stream responses remove the element containing the focused button; focus drops to `<body>` and nothing is announced. The count badge `#admin-saved-filters-count` has no live region. | Add a persistent `role="status"` region updated by the stream ("Removed X"); move focus to the next card or section heading (custom `focus` stream action or `turbo:before-stream-render`). |
| D2 | `property_maps.js:17,32`, `contact_us/index.html.erb:176` | 2.1.1 Keyboard, 4.1.3 | Moderate | Map iframes get `tabindex="-1"`, removing the map from keyboard navigation; "Load map" replaces the focused button with the iframe, losing focus. | Remove `tabindex=-1`; focus the iframe or a heading after load and announce it. |
| D3 | `pagination_scroll.js:67-78`, `admin_security_scroll.js:3-8`, `autoscroll.js` | 2.4.3 | Minor | Scroll to target without moving focus. | `target.focus({ preventScroll: true })` after scrolling. |
| D4 | `properties/_form.html.erb:29,133-137`, `property_listing_form.js:6-36` | 3.2.2 On Input | Minor | Changing Sale status/Tenure reveals or hides field groups without notice. | Hint on the select ("changes which fields are shown"). |
| D5 | `admin/demo_scenarios/index.html.erb:103,113,121`, `admin_demo_performance_seed_form.js` | 4.1.3 | Minor | Field enable/disable and long-running seed jobs are not announced. | Polite live region. |
| D6 | `responsive_tables.js:33-43`, `_responsive_tables.scss` (used by `members/index` on the public bundle) | 1.3.1, 2.1.1, 1.4.10 | Moderate | Below 767 px the table is cloned; the clone is not `aria-hidden`, so the first column (links) is duplicated and focusable; the scroll wrapper has no `tabindex="0"`; `nowrap; overflow: hidden` clips text at 320 px. | `aria-hidden="true"` + `inert` on the clone, strip ids; `tabindex="0" role="region" aria-labelledby` on the scroll container; avoid `nowrap`. |

### 3.9 Reflow, zoom and target size (needs browser verification)

- `theme.scss` has fixed `width: 760px / 640px / 420px` and `min-width: 768px` rules. Verify no horizontal scroll at 320 px CSS width and 400 % zoom (1.4.10). Modal `site-modal--large` and the admin sidebar are the likely offenders.
- Verify text spacing override (1.4.12) does not clip: 48 `overflow: hidden` / `nowrap` / `text-overflow` rules exist, notably account-summary detail (`_account_summary.html.erb:9` also relies on `title` for the full email).
- Verify all interactive targets are ≥ 24 × 24 px (2.5.8) and ideally 44 px (2.5.5): carousel bullets fail (S11); check `.button.tiny`, pagination items (`min-height: 2.5rem` is fine), language summary, theme options, close "×".

## 4. Prioritised to-do list

Tick off in order. Each item references the finding IDs above.

### Phase 0: global blockers (1 to 2 days, unblocks most AA failures)

- [x] Replace focus styling: one `:focus-visible` outline ≥ 3:1, delete all `outline: none`, add `forced-colors` fallback. (C1)
- [x] Add skip links to both layouts; make admin content a `<main>`. (G1, G2)
- [x] Give flashes `role="status"` / `role="alert"` and remove or extend auto-dismiss. (G3, G4)
- [x] Fix duplicate `preference` / `return_to` ids in the cookie actions partial. (G8)
- [x] Add a global `prefers-reduced-motion` block and shared JS scroll-behaviour helper. (M1)
- [x] Carousel: Pause/Play button, no auto-resume, no autoplay under reduced motion, fix the mislabelled bullet nav. (M2, S10)
- [x] Fix colour tokens: button fills, badge accent/warning/success text, admin `success hollow` / `warning hollow`, field borders. (C2, C3, C4, C5, C7)

### Phase 1: forms and widgets (1.5 to 2 days)

- [x] `form_control_options`: append `aria-describedby`, add hint support; render required/optional markers. Wire every hint listed in F1. (F1, F2)
- [x] Add `autocomplete` to enquiries, offers, rental applications, contact. Wire the contact form or mark it as demo. (F3, F4)
- [x] Slot picker: `aria-pressed` on dates and times, `role="status"` summary, fieldset/legend, error association. (F7, F8, F9)
- [x] Namespace per-item forms (photos, floor plans, documents) and weekday checkbox ids. (F6)
- [x] Replace `datetime_select` in viewing times. (F5)
- [x] Password meter name + live region; terms/language `required`; `telephone_field`. (F10, F11, F12)
- [x] Single error-summary partial with focus management and links to fields; drop `autofocus` when errors exist. (F13, F23)
- [x] Filters: visible hint, `aria-invalid`, focus on error, price fieldset with currency. (F14)
- [x] Apply the form helpers to the admin/enquiry/offer/rental/photo/floor-plan/document forms. (F15)
- [x] Theme toggle: one control. Language dropdown: list semantics, `lang`/`hreflang`. (G5, G6)

### Phase 2: error prevention and destructive actions (0.5 to 1 day)

- [x] Review step or confirmation checkbox for offers and rental applications; guest withdrawal by reference. (E1)
- [x] `turbo_confirm` on cancel/withdraw/regenerate/disable/state-transition/remove actions. (E2, E3, E4)
- [x] Convert delete links to `button_to` with item-specific names. (E5)
- [x] Session-timeout warning with extend, or draft persistence on long forms. (M3)

### Phase 3: structure, names and content (1 to 1.5 days)

- [x] Heading fixes: catalogue `<h2>`, `mine` outline, property show aside, admin properties. (S1, S2, S3)
- [x] Members table header key, captions, `scope`, `thead`. (S4, S5)
- [x] Kaminari partials: `<nav>`, `aria-current`, "Page N", plain "Previous/Next". (S6)
- [x] Unique accessible names for repeated "View property / Details / Open / Remove / Download" links; drop duplicate card links. (S7, S8)
- [x] New-window warnings. (S9)
- [x] Carousel bullets and any other target under 24 px. (S11)
- [x] Calendar entries and active-view markers carry text/`aria-current`. (S15, S16)
- [x] Listing image alt strategy; QR code alt; i18n the remaining English strings. (I1 to I4)
- [x] Turbo stream removals: status region + focus move. (D1)
- [x] Map iframe keyboard access and focus after load. (D2)
- [x] Responsive table clone hidden/inert, scroll region focusable. (D6)
- [x] Mailer layout `lang`, head/title, headings, plain-text parts. (G12, G13)

### Phase 4: AAA and polish (ongoing)

- [x] Raise muted/primary/placeholder text to 7:1; darken eyebrow/pill text and increase to 13 px. (C6, C8)
- [x] Underline links in running text. (C9)
- [ ] 44 px targets for all controls. (2.5.5)
- [ ] Link purpose from link text alone everywhere. (2.4.9)
- [ ] Section headings on every content block; name or remove anonymous landmarks. (S12, S13, 2.4.10)
- [x] Expand abbreviations (language codes, "Prev"). (3.1.4)
- [ ] Timeouts: state duration or keep data ≥ 20 h. (2.2.6)
- [ ] Reading-level check of marketing/legal copy; provide summaries for legal pages. (3.1.5)
- [ ] Context-sensitive help on long forms (listing editor, rental application). (3.3.5)
- [x] `<time datetime>` for all timestamps; `<ol>` for numbered steps; `<dl>` for label/value pairs.

## 5. Process and tooling to-dos

- [ ] **Automated checks in CI**: add `axe-core` via Playwright (the repo already teaches Playwright) or `axe-core-rspec` in the Capybara system specs, failing the build on serious/critical violations for the ~30 representative pages crawled in this audit. Add Lighthouse CI with an accessibility budget of 100 on the public pages.
- [x] **Rendered-HTML lint**: keep the crawl script from this audit (duplicate ids, unlabelled fields, heading order, landmarks, empty names) as a rake task; it runs in seconds with no browser.
- [ ] **Manual test pass** before declaring AA: VoiceOver + Safari, NVDA + Firefox/Chrome, keyboard-only through sign-up → search → book viewing → make offer → admin confirm; 400 % zoom at 1280 px; 320 px width; Windows High Contrast; iOS/Android with screen readers for the slot picker and carousel.
- [ ] **Design tokens**: add a contrast test (the script in Appendix A can be checked in) so token changes cannot regress below 4.5:1 / 3:1.
- [x] **Accessibility statement page** (required by UK public-sector regulations, best practice for everyone): scope, conformance level, known issues, contact route, date. Link it from the footer.
- [x] **Definition of done**: every new view needs labels, heading level, focus behaviour and live-region notes in the PR template; every new colour needs a contrast check.
- [x] Localise the audit findings: several locale files fall back to English defaults; run `bin/i18n_health` and remove `default:` fallbacks from views.

## 6. What was not verified

Because this pass was code-and-HTML only, the following remain unverified and are included as checks in section 5: real screen-reader output, reflow at 320 px, zoom to 400 %, text-spacing overrides, forced colours, pointer-cancellation on custom buttons, dragging alternatives (none found; property map does not require drag), and the actual pixel size of every target.

## 7. What is already done well

- Exactly one `<h1>` on every crawled page; otherwise clean heading order on most pages.
- Real `<label>` on almost every control (admin filters included); consistent `form_control_options` / `field_error_messages` on the main forms giving `aria-invalid` and `aria-describedby`.
- Accessible authentication: no CAPTCHA, `autocomplete` for email/password/OTP, paste not blocked, password rules in text, `<noscript>` fallbacks on the slot picker.
- Account deletion has a genuine acknowledgement step; demo-scenario import has a preview/confirm step.
- Modal: focus trap, Escape, focus restoration, `aria-expanded` / `aria-haspopup` / `aria-controls` on triggers.
- Native `<details>/<summary>` accordions; `<dl>` for facts; `<ol>` timelines; badges always carry text (no colour-only status except the admin calendar).
- Maps are opt-in, titled, localised, and paired with a textual address.
- Dark-theme text tokens pass 7:1 across the board; light-theme body text is 15:1.
- Nearly all copy is translated with proper pluralisation; `<html lang>` follows the locale.
- `pagination_scroll.js` already respects `prefers-reduced-motion` and is the model for the other scripts.

## Appendix A: contrast measurements (light / dark themes)

| Pair | Light | Dark | AA text | AAA text |
|---|---|---|---|---|
| Body ink on background | 14.96 | 15.47 | pass | pass |
| Muted text on background | 5.73 | 8.61 | pass | fail (light) |
| Primary link on background | 6.01 | 7.82 | pass | fail (light) |
| Secondary `#0f8b8d` as text | 3.97 | 8.84 | fail (light, unused as text) | fail |
| Accent `#ff7a18` as text | 2.51 | 8.79 | fail (light) | fail |
| Success text | 4.94 | 8.20 | pass | fail (light) |
| Warning text | 4.12 | 10.30 | fail (light) | fail |
| Danger text | 6.33 | 7.73 | pass | fail (light) |
| Placeholder | 4.71 | 6.41 | pass | fail |
| White on primary button start / end | 6.24 / 3.81 | 4.48 / 2.90 | fail | fail |
| White on secondary button start / end | 4.12 / 2.46 | 3.47 / 2.10 | fail | fail |
| White on alert button start / end | 5.12 / 3.66 | 3.90 / 2.52 | fail | fail |
| Badge accent text on tint | 2.24 | 5.34 | fail (light) | fail |
| Badge warning text on tint | 3.74 | 5.98 | fail (light) | fail |
| Badge success text on tint | 4.24 | n/a | fail (light) | fail |
| Field border vs surface (3:1 needed) | 1.38 | 1.79 | fail | fail |
| Focus ring vs surface (3:1 needed) | 1.28 | 1.74 | fail | fail |
| Footer muted text | 6.21 | 5.37 | pass | fail |

Computed with the WCAG relative-luminance formula; semi-transparent colours were composited over the page/surface colour first.

## Appendix B: rendered-page crawl summary

Guest (44 pages), member (38 pages) and admin (39 pages) crawls all reported: duplicate `preference`/`return_to` ids on every public page; no skip link; heading skip h1→h3 on every catalogue page; repeated identical link text on every list page; `target="_blank"` without warning on property and contact pages; admin pages with zero `main` landmarks; duplicate weekday checkbox ids on booking rules; `autofocus` on 12 forms. No images without an `alt` attribute, no empty link or button names, no positive `tabindex`, and no missing iframe titles were found. Modal containers flagged as "aria-hidden with focusable children" are also `hidden`, so they are not reachable and are not a defect.

## 8. Remediation log (2026-09-17)

Everything ticked in section 4 was implemented in the same change set. Highlights of how each area was resolved:

- **Global**: skip links and a `<main>` landmark on both layouts; flashes are `role="status"`/`role="alert"` with a Dismiss button and no timer; one `:focus-visible` outline (3 px, 9:1 light / 10.6:1 dark) with `forced-colors` support and `scroll-padding-top` for the sticky header; a global `prefers-reduced-motion` block plus a shared `motion.js` helper used by every scrolling script; `#live-status` polite region in the layout for Turbo streams; a session-timeout dialog (`session_timeout.js`) that warns two minutes before Devise's idle timeout with a "Stay signed in" action; the theme toggle is a single button group with a status announcement; the language menu is a list with `lang`/`hreflang`; cookie banner is a labelled region; modal heading level is configurable and focus starts on the dialog; the error summary is focusable, links to fields, and is focused on load (`focus_management.js`).
- **Colour**: light-theme tokens for accent/warning/success badge text, muted text (7.5:1), placeholder, field borders (3.6:1), flat button fills that pass 4.5:1 in both themes (dark theme uses dark text on light fills), `success hollow`/`warning hollow` buttons restyled; all sub-13 px text raised to 13 px.
- **Forms**: `form_control_options` appends `aria-describedby` and accepts `hint_id:`; `form_hint_tag`, `required_label`, `optional_label`, `new_tab_hint` helpers; every hint is paired; required/optional markers on every form; `autocomplete` on all personal-data fields; `datetime_local_field` for viewing times; namespaced per-item forms; slot picker uses `aria-pressed`, a `role="status"` summary and group semantics; password meter is named with a debounced status; offers and rental applications require an explicit confirmation checkbox (HTML only; the JSON API is unchanged); destructive and terminal actions use `turbo_confirm`; delete links became buttons with item names.
- **Structure**: catalogue results have an `<h2>`; card and workspace heading levels fixed; pagination is a labelled `<nav>` with `aria-current="page"`; repeated action links carry unique names; admin lists are real lists with headings; calendar entries include status text; view switches use `aria-current`; tables have captions and scopes; the members table header key is fixed; blog cards expose one link per post.
- **Content and email**: descriptive alt text for hero photos (translated), decorative listing thumbnails, QR code named, hard-coded English moved to locale files (five languages), mail layout has `lang`, `<title>`, an `<h1>`, and every mail has a plain-text part; timestamps use `<time datetime>`.
- **Tooling**: `bin/rails accessibility:lint` (browser-free checks on rendered pages, `ACCESSIBILITY_LINT_STRICT=1` to fail), `spec/system/accessibility_axe_spec.rb` (axe-core WCAG 2.x A/AA and best-practice rules on public, member and admin pages), `spec/lib/theme_contrast_spec.rb` (design-token contrast guard), an accessibility statement page at `/accessibility` linked from the footer, a PR template checklist, and `SYSTEM_BROWSER=chrome` for running browser specs where Firefox is unavailable.

Still open after this pass:

- Lighthouse CI and the manual screen-reader, zoom, reflow and forced-colours passes listed in section 5 (need a human with a browser); axe-core now runs in the RSpec suite.
- The contact form remains a demonstration form without a backend; it is now clearly labelled as such.
- Offer/application withdrawal for guests via an emailed reference (E1 suggestion) was not built; the confirmation checkbox satisfies 3.3.4.
- 44 px targets for every control (2.5.5 AAA) has only been applied where a control was below 24 px; a sweep at 320 px width is still needed.
- Reading-level review of legal and marketing copy (3.1.5) and context-sensitive help on long forms (3.3.5).
