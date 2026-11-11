# Handoff to the Command Center: a fourth Theme, Paper

From the Companion App (CC-iOS), 2026-11-11. The Main Operator's Brief: "add a fourth theme. I don't have something super specific in mind, but I would like a clean alternative to the current three available themes." The app side (its Theme Icon and light or dark, spec SB-27, ADR 0007 of command-center-ios) is built and reads the `theme` cookie value `paper`; this is the Command Center's half.

## What Paper is

Clean and calm, the one light-only Theme: warm off-white paper, ink-black text, hairline warm-grey borders, no gradients, no blur, an ink accent instead of a colour. Where Default follows the system, Glass is colourful and Linear is always dark, Paper is always light (`color-scheme: light`, like Linear forces dark). Amber, red and emerald keep their meaning, as in every Theme.

## Do

1. `ApplicationController::THEMES`: add `"paper" => "Paper"` (last, after Linear). The key must be exactly `paper`: the app maps it to its Paper icon and to light bars.
2. `app/assets/tailwind/application.css`, next to the Glass and Linear blocks, in the same style (redefine the palette variables, style `.surface`):

   ```css
   /* Paper: always light, warm off-white with ink text, hairline borders and an ink accent; no gradients or blur. */
   [data-theme=paper] {
     color-scheme: light;
     --color-zinc-50: #f7f5f0;   /* page */
     --color-zinc-100: #efece5;
     --color-zinc-200: #e2ddd3;  /* hairlines */
     --color-zinc-300: #cdc7bb;
     --color-zinc-400: #a29d93;
     --color-zinc-500: #78736a;
     --color-zinc-600: #57534b;
     --color-zinc-700: #3f3c36;
     --color-zinc-800: #292723;
     --color-zinc-900: #1c1b19;  /* ink */
     --color-zinc-950: #121110;
     --color-sky-400: #57534b;   /* the accent is ink */
     --color-sky-500: #3f3c36;
     --color-sky-600: #1c1b19;
     --color-sky-700: #000000;
     font-family: ui-sans-serif, -apple-system, system-ui, sans-serif;
   }
   :root:has(body[data-theme=paper]) { color-scheme: light; }
   [data-theme=paper] .surface { background-color: #fffdf8; border-radius: 0.5rem; box-shadow: 0 1px 0 rgb(28 27 25 / 0.04); }
   .theme-swatch-paper > span { background: linear-gradient(135deg, #f7f5f0 50%, #1c1b19 50%); }
   ```

   The `dark:` variant must not apply under Paper even when the system is dark. `data-theme` sits on `<body>`, which itself carries `dark:bg-zinc-950`, so exclude body and its descendants (a descendant-only `:not([data-theme=paper] *)` leaves the page dark):

   ```css
   @custom-variant dark {
     @media (prefers-color-scheme: dark) { &:not(:where([data-theme=paper], [data-theme=paper] *)) { @slot; } }
     &:where([data-theme=linear], [data-theme=linear] *) { @slot; }
   }
   ```

   Check the result with `page-check` at phone width, light and dark system setting: no dark panels on the paper page.
3. GLOSSARY "Theme": "Default, Glass, Linear or Paper".
4. Tests: `themes_controller_test.rb` accepts `paper`; the dashboard test lists four swatches.

## Done when

Paper can be picked in Dashboard Settings, survives a reload, looks light in both system settings, and the existing three Themes are unchanged. Ship it; the app's Paper icon and light bars take effect from the next TestFlight build with no further server change.
