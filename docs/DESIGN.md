---
name: Harmonia Editorial Design System
stitch_project: projects/15338879088068197378
stitch_design_system: assets/b65bfa7d31c0479189dbb0306fc1a308
colors:
  light:
    canvas: '#FAF7F4'
    surface: '#FFFFFF'
    surface_low: '#F6F3F0'
    surface_container: '#F0EDEA'
    border: '#E9E2DC'
    outline_variant: '#DAC0C3'
    ink: '#1E191B'
    ink_muted: '#73676B'
    primary_berry: '#8E354A'
    primary_berry_deep: '#701E34'
    primary_berry_soft: '#FFD9DE'
    primary_sage: '#4A745E'
    primary_sage_soft: '#DDECE3'
  dark:
    canvas: '#161314'
    surface: '#1F1A1C'
    surface_low: '#262023'
    border: '#31292C'
    ink: '#F6F1EE'
    ink_muted: '#A6989D'
    primary_berry: '#D4748B'
    primary_berry_container: '#8E354A'
    primary_sage: '#8CB89F'
typography:
  display: Playfair Display
  body: Inter
  tabular_numerals: true
---

# Harmonia — Google Stitch Design System & Antigravity Handoff Spec

## 1. Aesthetic Direction & Anti-Slop Rules

Harmonia is an intimate, offline-first couples day counter and memory journal designed to feel like a linen-bound physical keepsake rather than a social feed.

- **Visual language:** Editorial print-journal minimalism (Apple Design Award / Kinfolk stationery restraint).
- **Surface separation:** Crisp paper-white cards (`#FFFFFF`) on warm alabaster linen (`#FAF7F4`), framed by `1px` warm stone borders (`#E9E2DC`). In dark mode, warm dark umber cards (`#1F1A1C`) on deep warm espresso charcoal (`#161314`) with `1px` warm borders (`#31292C`).
- **Strictly forbidden:**
  - NO neon or purple/indigo gradients
  - NO glassmorphism / heavy backdrop blurs
  - NO heavy drop shadows (use `1px` hairline borders; at most `0 4px 16px rgba(30, 25, 27, 0.04)` for floating sheets)
  - NO emoji clutter or noisy pill-badge walls

## 2. Typography

- **Display & Headings:** `Playfair Display` (weight 500–600, tight negative tracking `-0.015em` to `-0.02em`) for hero day numerals, screen titles, milestone names, and keepsake cards.
- **Body, Labels & Controls:** `Inter` (weight 400–500, generous line-heights `24px`–`28px`).
- **Tabular Numerals:** Apply `font-variant-numeric: tabular-nums` on every day counter, date, countdown (`144d`, `239 days`), timecode, and recap stat.

| Token | Font | Size / Line-Height | Weight | Tracking |
| --- | --- | --- | --- | --- |
| `display-xl` | Playfair Display | 56px / 64px | 500 | -0.02em |
| `display-xl-mobile` | Playfair Display | 40px / 48px | 500 | -0.02em |
| `headline-lg` | Playfair Display | 32px / 40px | 600 | -0.015em |
| `headline-md` | Playfair Display | 24px / 32px | 600 | -0.01em |
| `headline-sm` | Playfair Display | 20px / 28px | 500 | 0 |
| `body-lg` | Inter | 17px / 28px | 400 | 0 |
| `body-md` | Inter | 15px / 24px | 400 | 0 |
| `body-sm` | Inter | 13px / 20px | 400 | 0 |
| `label-lg` | Inter | 14px / 20px | 500 | 0.01em |
| `label-md` | Inter | 12px / 16px | 500 | 0.02em |
| `label-sm` | Inter | 11px / 14px | 500 | 0.04em |

## 3. Shapes, Borders & Components

- **Radii:** Soft stationery corners — `4px` (`0.25rem`) for inputs/buttons/chips, `8px` (`0.5rem`) for cards, `12px` (`0.75rem`) for framed editorial photos and rounded nav pills.
- **Emblem:** Two interlocking rings (`berry` + `soft rose`, or `sage` + `soft sage`) — minimal `1.5px` stroke.
- **Primary Button:** Solid deep berry (`#8E354A` light / `#8E354A` dark) with `#FFFFFF` text, no shadow.
- **Secondary Button:** Transparent or paper-white with `1px` warm stone border (`#E9E2DC`) and primary ink text.
- **Pinned / Next Milestone Accent:** Crisp `2px`–`4px` left vertical hairline rule in berry (`#8E354A` light / `#D4748B` dark) on a paper card.
- **Grouped Lists (Settings & Upcoming):** Single paper-white card with `1px` `#E9E2DC` border and `1px` internal hairline dividers (`divide-y`).
- **Year Recap Card:** Fine bookplate treatment — outer `1px` bordered paper card with a `10px` inset inner `1px` hairline frame.

## 4. Stitch Reference Screens (Saved Locally in `docs/stitch/`)

Open `docs/stitch/index.html` to view all 11 generated Google Stitch screens side-by-side:

| File | Surface | Stitch Screen ID |
| --- | --- | --- |
| `docs/stitch/01-home.html` | Home Counter (Light) | `800c1779cf2d4b92b328eed06ea163bf` |
| `docs/stitch/11-home-dark.html` | Home Counter (Dark Espresso) | `aa380d3089624b80948c9bca8a7d656f` |
| `docs/stitch/02-dates.html` | Dates & Milestones | `66a100ef787c448292aa582c1dbe7551` |
| `docs/stitch/03-memories.html` | Memories & Chronological Rail | `d36694f0582b44af94edcc8bd33ec556` |
| `docs/stitch/04-onboarding.html` | Onboarding & Welcome | `4feb923e4e8c46039a32f253e6da8753` |
| `docs/stitch/05-settings.html` | Settings & Privacy Hub | `fdbcff2ba8d44db884e5484cc5d489cb` |
| `docs/stitch/06-widgets-watch.html` | 6 Native Home Widgets & Watch Spec Sheet | `e57e1b94544f4f75a0e70434e871fb44` |
| `docs/stitch/07-counter-detail.html` | Counter Detail (`Time Together`) | `c09c5e5dc8d942aaa916078cd934a984` |
| `docs/stitch/08-year-recap.html` | 2026 Year Recap (Bookplate Card) | `2ea24d551e2b47279bc36cc32cb887a3` |
| `docs/stitch/09-milestone-editor.html` | Milestone & Reminder Editor | `7f1e529795044f1c84123d7ddae39a4d` |
| `docs/stitch/10-partner-sharing.html` | Partner Sharing (E2E Code + QR) | `36e61e9f308746748b02838896c2e76f` |

## 5. Implementation Targets in Harmonia (for Antigravity)

1. **Theme Tokens & Base Typography:**
   - `src/theme/_tokens.scss`, `src/theme/_base.scss`, `src/theme/_components.scss`, `src/theme/_ionic.scss`
   - Ensure both `Berry` and `Sage` accents + `Light` (alabaster linen) and `Dark` (warm espresso `#161314`) map cleanly to the CSS custom properties.
2. **Core Tabs & Flows:**
   - `src/app/features/home/` (`home.page.*`, `counter-detail.page.ts`)
   - `src/app/features/dates/` (`dates.page.ts`, `milestone-detail.page.ts`, `milestone-editor.page.ts`)
   - `src/app/features/timeline/` & `src/app/features/memories/`
   - `src/app/features/onboarding/onboarding.page.ts`
   - `src/app/features/recap/recap.page.ts` & `recap-image.ts` (match bookplate card layout)
   - `src/app/features/settings/` (grouped hairline stationery lists)
3. **Native Android / iOS Widgets & Watch Companions:**
   - Android: `android/app/src/main/res/layout/widget_{small,medium,countdown}*.xml`, `android/app/src/main/res/values{,-night}/colors.xml`, `android/wear/`
   - iOS: `ios/HarmoniaWidget/`, `ios/HarmoniaWatch/`, `ios/HarmoniaWatchWidget/`
4. **Verification Gate:**
   - Run `bun run check` (typecheck + lint + domain tests + UI tests + production build) before committing.
