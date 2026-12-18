---
name: web-design
description: >-
  Design, build, review, or change a web page or app for @jimb. Use a
  preview-first workflow, learn from his references, and keep each site's
  pages and controls visually consistent. WHEN: "build a website", "design
  a page", "change the UI", "make the site consistent", "fix the layout",
  "review the design", "use this site for inspiration".
argument-hint: Site, requested change, and any visual references
---

# Web design

Give each site its own identity. Within a site, use consistent typography,
spacing, alignment, controls, navigation, and modal patterns. Favor clean,
organized, simple pages with a strong visual presence.

## Understand and explore

- Establish the page's purpose, audience, content, and necessary behavior.
  For a small change, use the existing design and avoid a lengthy discovery.
- Ask for reference sites or screenshots when the direction is unclear. Ask
  what Jim likes about them, such as layout, typography, color, density, or
  interactions. Explain which qualities will inform an original design; do
  not copy a site wholesale. Don't access private content without permission.
- For an existing site, inspect its pages, styles, shared components, and
  project instructions before choosing a direction. Identify visible
  inconsistencies and agree with Jim on a direction before broad visual changes.
- When a new or substantially revised design needs exploration, discuss
  references and options, then use a working preview to choose and refine the
  direction with Jim. Record agreed site-specific rules and intentional
  exceptions in the project where future changes can find them.

## Learn from feedback

- Treat each review as feedback for future web work. When Jim identifies a
  recurring preference or a missed visual detail, update this skill or the
  appropriate shared instruction so he doesn't need to repeat it.
- Keep choices specific to one site's design in that project's documentation.
  Generalize a site-specific choice only when Jim establishes it as a broader
  preference; reuse recorded guidance before asking the same question again.

## Build consistently

- Use the site's existing shared styles, tokens, and components where
  appropriate. Establish shared patterns for recurring controls rather than
  independently styling equivalent controls on each page or modal.
- Check button size and text, icon, and baseline alignment across comparable
  controls. For example, two equivalent Save buttons in a page and a modal
  should follow the same site rule; a compact icon button can have a documented
  different size. Preserve suitable touch targets and accessible focus states.
- Record site-specific control dimensions and alignment rules in project
  guidance, and implement them with shared styles or tokens. Measure rendered
  field edges and visible button sizes against the established page controls,
  including touch targets, before presenting a preview.
- Inspect the rendered interface closely for small visual misalignments without
  waiting for Jim to point them out. Check text baselines and the optical
  alignment of labels, switches, icons, and badges, including neighboring
  controls. CSS centering alone does not establish that they look aligned.
- Measure vertical centering optically, from cap height to baseline, on every
  control and every open menu, not one sample. Accept 0.5px. Centering the font
  box leaves Roboto Flex capitals about 0.11em high. Fix it once per site with
  `text-box: trim-both cap alphabetic` on each element that holds text directly:
  text-only buttons as `inline-block`, text spans inside flex controls, and
  inline labels. Then nudge symbols that sit outside the cap band: a colon
  between digits sits about 0.125em low. Standup Reminder's `static/app.css` is
  the reference.
- Enter a time with two custom dropdowns, `[HH ▾] : [MM ▾]`: 24-hour, hours
  limited to the valid range, minutes in 5-minute steps, built from the site's
  own dropdown. Never use `<input type="time">` or a native `<select>`. Long
  lists show whole rows only and open with the current value visible.
  References: Web Portfolio's `TimeSelect` (`TodoList.tsx`) and Standup
  Reminder's `makeTimeControl` (`static/app.js`).
- Check the space between text and its container edges, especially when an edit
  row reuses styling meant for a row with an icon or handle. Compare and measure
  the inset against nearby rows before presenting the preview.
- Check tooltip styling and behavior across icon controls, status indicators,
  dialogs, and charts. Reuse the site's chosen pattern and preserve keyboard
  descriptions and touch usability.
- Inspect desktop, phone, and tablet layouts, including modals, both themes
  where applicable, wrapping, and browser-specific text rendering. For phone
  and tablet checks, emulate real `pointer: coarse` touch metrics (e.g., CDP
  touch emulation with `mobile: true`), not just a resized desktop window, so
  `@media (pointer: coarse)` rules are actually exercised. Use the actual
  design and measured examples to decide acceptance criteria rather than
  assuming all controls need identical dimensions.
- Before presenting a preview, run a quick geometry and state check across the
  rendered page: verify sibling control heights in every toolbar/row (`0`
  mismatches), exact `top`/`bottom` alignment of adjacent labels and numbers
  (`0px` offset), exact `left`-edge alignment of stacked headers/controls,
  `:hover` rendering (no outer hit-box glow), armed/confirm states at `320px`
  (no label overlap), and resize/orientation transitions (dynamic highlights
  recalculate cleanly).
- Apply shared-pattern changes across every page of the site in the same pass
  (headers, counts, icon buttons, dropdowns, disclosures, dividers), not only
  the single page currently in view.
- When a site combines a shared stylesheet with page-level `<style>` blocks,
  verify computed styles in the preview rather than assuming the shared rule
  won the cascade or specificity. Run an independent `code-review` pass before
  committing multi-file UI changes.
- Follow the shared local-preview procedure. Give the preview the full
  underlying backend data when safely available, including all relevant pages
  and data categories. Check for missing or truncated data, and disclose
  limitations or fixture substitutions. Don't operate real devices or make
  state-changing requests merely to review a page.
- Verify deployed sites through the `localUrl` in Solution Deploy's
  `site\sites.json`, never a Cloudflare or Tailscale URL. Use a separate local
  preview for unreleased changes and identify its data source; the deployed
  address cannot show those changes until release.
- Use previews and other non-test checks while iterating; defer tests until
  before a commit. Run browser/e2e suites only when Jim also asks to deploy.
  Responsive previews do not prove physical iPhone/iPad or installed-app
  rendering; identify those checks as pending until confirmed.

## Installed iPhone and iPad apps

Jim installs sites to the Home Screen. On iOS/iPadOS 26, an installed
(standalone) site can show a blurred band over its top bar. The Workbench fix,
confirmed on Jim's iPhone and iPad on 12/1/2026, has two required parts:

- In `index.html`, don't use `viewport-fit=cover`. Set
  `apple-mobile-web-app-capable` to `yes` and
  `apple-mobile-web-app-status-bar-style` to `default` (never
  `black-translucent`), so the page lays out below the status bar.
- Add an empty first child of `<body>`:
  `<div class="pwa-status-bar-surface" aria-hidden="true"></div>`. Give the
  body `background-color: inherit`. Style the div only inside
  `@supports (-webkit-touch-callout: none) and (background-clip: text)` and
  `@media (display-mode: standalone)` as `position: fixed; inset: 0 0 auto;
  height: 11px; z-index: 100; pointer-events: none; background-color: inherit;
  -webkit-background-clip: text; background-clip: text`. Hide it everywhere
  else. iOS samples this solid full-width surface, which must be taller than
  10px, instead of blurring. The text clip keeps it from painting over controls.

Apply both parts to any new or changed site that can be installed, and keep
them when editing page heads or shells. This behavior isn't documented by
Apple. If a later iOS version brings the blur back, check on a physical device
before trying another approach. The Workbench (`index.html`, commits `841e54b`
and `82c617f`) is the reference implementation.
