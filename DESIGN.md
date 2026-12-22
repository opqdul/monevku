---
name: MonevKu
description: "Harbor Metric Slate — restrained Material 3 civic utility design system for Indonesian MagangHub internship monitoring."
colors:
  harbor-teal-light: "#0B6E7F"
  harbor-teal-dark: "#59C3D6"
  harbor-teal-container-light: "#DCF0F4"
  harbor-teal-container-dark: "#133942"
  chalk-slate-bg: "#F2F5F8"
  graphite-bg: "#0F1318"
  surface-light: "#FFFFFF"
  surface-dark: "#171D24"
  border-light: "#DCE4EC"
  border-dark: "#253240"
  ink-primary-light: "#102027"
  ink-secondary-light: "#4B616E"
  ink-primary-dark: "#EDF2F7"
  ink-secondary-dark: "#8FA1B5"
  stamp-ok-light: "#0E6245"
  stamp-ok-dark: "#4ADE9B"
  stamp-warn-light: "#8A4B00"
  stamp-warn-dark: "#FBBF24"
  stamp-danger-light: "#B42318"
  stamp-danger-dark: "#F87171"
  stamp-info-light: "#15538A"
  stamp-info-dark: "#7CC4FA"
typography:
  display-small:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "34px"
    fontWeight: 800
    lineHeight: 1.18
    letterSpacing: "-0.9px"
    fontFeature: "tnum"
  headline-small:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "22px"
    fontWeight: 800
    lineHeight: 1.27
    letterSpacing: "-0.4px"
  title-medium:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "16px"
    fontWeight: 700
    lineHeight: 1.375
    letterSpacing: "-0.1px"
  body-medium:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "14.5px"
    fontWeight: 400
    lineHeight: 1.45
  body-small:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "12.5px"
    fontWeight: 400
    lineHeight: 1.44
  label-small:
    fontFamily: "PlusJakartaSans, sans-serif"
    fontSize: "11px"
    fontWeight: 700
    letterSpacing: "0.55px"
rounded:
  control: "12px"
  card: "16px"
  sheet: "24px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  xxl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.harbor-teal-light}"
    textColor: "{colors.surface-light}"
    rounded: "{rounded.control}"
    height: "48px"
    padding: "12px 18px"
  card-dossier:
    backgroundColor: "{colors.surface-light}"
    textColor: "{colors.ink-primary-light}"
    rounded: "{rounded.card}"
    padding: "16px"
  status-chip:
    backgroundColor: "{colors.harbor-teal-container-light}"
    textColor: "{colors.harbor-teal-light}"
    rounded: "{rounded.pill}"
    padding: "5px 10px"
---

# Design System: MonevKu

## Overview
**Creative North Star: "Harbor Metric Slate"**

MonevKu is a calm, accountable Indonesian civic utility ledger built for daily 5-second compliance checks on Android smartphones. It deliberately rejects rainbow pastel bento tiles, decorative multi-color gradients, and fuzzy drop shadows in favor of cool neutral surfaces separated by crisp 1dp structural hairlines, tabular financial figures, and one authoritative Harbor Teal-Blue brand accent.

Both Light (chalk-slate) and Dark (matte graphite) appearances are first-class citizens engineered for commuter daylight legibility and late-evening 23:59 WIB logbook checks. Color carries meaning strictly inside quarantined status pills, calendar stamps, and the signature Period Pulse Strip.

**Key Characteristics:**
- **Zero decorative color:** Neutral chalk-slate and matte graphite surfaces carry 90% of the screen; semantic hues appear only on real attendance, approval, or urgency states.
- **1dp structural discipline:** Crisp borders replace drop shadows across all cards, sheets, and dialogs.
- **Icon + color redundancy:** Every status pairs hue with a distinct Material icon or geometric bar height so meaning never depends on color alone.
- **Tabular precision:** All Rupiah figures, dates, percentages, and WIB countdowns use `FontFeature.tabularFigures()`.

## Colors

Cool mineral neutrals anchor the workspace, paired with a single Harbor Teal-Blue accent and WCAG AA verified semantic status tokens (`>= 4.5:1` on both card surface and status tint).

### Primary
- **Harbor Teal Light** (`#0B6E7F`) / **Harbor Teal Dark** (`#59C3D6`): Primary action fills, active navigation selection, brand mark, and interactive links.
- **Harbor Teal Container** (`#DCF0F4` light / `#133942` dark): Active navigation indicator pill, avatar badge ground, and subtle update banners.

### Neutral
- **Chalk Slate Ground** (`#F2F5F8`) & **Pure Card Surface** (`#FFFFFF`) with **Slate Hairline** (`#DCE4EC`) in light mode.
- **Matte Graphite Ground** (`#0F1318`) & **Elevated Graphite Surface** (`#171D24`) with **Graphite Hairline** (`#253240`) in dark mode.
- **Ink Primary / Secondary** (`#102027` / `#4B616E` light; `#EDF2F7` / `#8FA1B5` dark).

### Semantic Status
- **Verified Emerald** (`#0E6245` light / `#4ADE9B` dark): Approved attendance (`Hadir disetujui`), approved leave (`Izin disetujui`), and submitted claims.
- **Urgency Amber** (`#8A4B00` light / `#FBBF24` dark): Action-required revisions (`Perlu Tindakan Anda`), pending-review Rupiah bar segment, and unfilled today deadline.
- **Alert Crimson** (`#B42318` light / `#F87171` dark): Explicit absences (`Tidak Hadir`), rejected attendance (`Kehadiran Ditolak`), and destructive account actions.
- **Review Cobalt** (`#15538A` light / `#7CC4FA` dark): Submitted reports awaiting mentor action (`Menunggu Tindakan Mentor`) and unread announcement chips.

**The Color Quarantine Rule.** High-chroma semantic colors are confined to compact pills, calendar cells, and progress segments—never painted across full metric card backgrounds.

**The Dual-Cue Rule.** No status state may rely on hue alone; every pill, calendar cell, and legend entry pairs color with a recognizable icon and TalkBack semantic label.

## Typography

**Single UI Family:** `PlusJakartaSans` across every role, keeping labels, body prose, and tabular numbers cohesive.

### Hierarchy
- **Display Small** (`34px`, 800, `-0.9px` tracking, `tnum`): Primary realized Rupiah total on `Uang saku`.
- **Headline Small** (`22px`, 800, `-0.4px` tracking): Screen titles (`Riwayat`, `Uang saku`, `Pengumuman`) and today's primary dossier verdict.
- **Title Medium** (`16px`, 700, `-0.1px` tracking): Card titles, period switcher header, and user name.
- **Body Medium / Small** (`14.5px` / `12.5px`, 400, normal tracking): List rows, logbook prose, and disclaimers (never wide-tracked uppercase).
- **Label Small** (`11px`, 700, `+0.55px` tracking): Uppercase section headers (`DENYUT PERIODE 4`, `REALISASI UANG SAKU`) and compact tags only.

## Layout

- **Phone (`< 600dp`):** Single-column scrollable layout with `16dp` horizontal gutters, `12dp` card gaps, `24dp` section separation, and an `80dp` Material 3 bottom `NavigationBar`.
- **Tablet & Landscape (`>= 600dp`):** Left Material 3 `NavigationRail` (`labelType: all`) paired with a centered `720dp` max-width content column (`460dp` on `LoginPage`).
- **Edge-to-Edge:** Transparent system bars via `WindowCompat.setDecorFitsSystemWindows(window, false)` and `AnnotatedRegion<SystemUiOverlayStyle>`.

## Elevation & Depth

**Flat Tonal + Hairline Separation (Zero Drop Shadows).** Surface hierarchy comes strictly from tonal steps (`bg` -> `surface` -> `surfaceContainerLow`) framed by `1dp` structural borders (`outline` / `outlineVariant`), matching Material 3 flat tonal clarity in both light and dark modes.

## Shapes

- **Cards (`16dp` radius):** Consistent crisp rounded rectangles with `1dp` border across all dossier cards and grouped lists.
- **Controls & Inputs (`12dp` radius):** Buttons, text fields, icon buttons, and calendar day tiles (`10dp`).
- **Sheets & Dialogs (`24dp` radius):** Modal bottom sheets (with Material drag handle) and confirmation dialogs.
- **Status Pills (`999dp` radius):** Fully rounded semantic badges with `1dp` matching tint border.

## Components

- **Dossier Card (`SoftCard`):** `16dp` radius, `1dp` `outline` border, `16dp` padding; attaches `InkWell` only when interactive (`onTap != null`).
- **Period Pulse Strip (`_PeriodPulseCard`):** Signature visual component rendering one vertical bar per workday in the active 21st–20th period, encoding status via height + color + today highlight border.
- **Period Switcher (`PeriodSwitcherCard`):** Compact `< Periode N dari 6 >` header with `48×48dp` navigation buttons and a tap-to-jump period bottom sheet.
- **Status Chip (`StatusChip`):** Bounded pill with leading `14dp` icon, `w700` label, tinted ground, and `1dp` border.
- **Grouped Row (`GroupRow`):** Minimum `48dp` touch height, flexible right-aligned tabular value (`Flexible`) immune to long-text overflow at `1.3×` font scale.
- **Full-Screen Wake-Up Alarm (`ReminderAlarmActivity`):** Native Android lock-screen activity in Matte Graphite Dark (`#0F1318`) with live `HHj MMm DDd` countdown and three ≥48dp thumb-zone buttons (`Buka situs MagangHub`, `Tunda 15 menit`, `Matikan alarm`).
- **In-App Updater Sheet (`showAppUpdateSheet`):** Morphe-style release sheet showing version delta, ABI asset size, release notes, live download progress bar, and direct `FileProvider` APK install.

## Do's and Don'ts

### Do:
- **Do** verify every new foreground/background color pair against `test/contrast_test.dart` (`>= 4.5:1`).
- **Do** keep `Beranda` deduplicated: one today verdict card, one Period Pulse Strip, one Approved-vs-Pending stipend card, and one compact 2-row leave/announcements card.
- **Do** use `PeriodSwitcherCard` and `periodSnapshotProvider` so users can inspect every period from 1 to 6 consistently across `Riwayat` and `Uang saku`.
- **Do** translate all MagangHub API enum values via `formatAttendanceStatusLabel` and `formatApprovalStatusLabel`.

### Don't:
- **Don't** tint entire KPI cards with pastel backgrounds or apply multi-color hero gradients.
- **Don't** drop `Scaffold` on root screens (like `LoginPage`) or wipe previous screen state during pull-to-refresh.
- **Don't** place raw `Text(value)` unconstrained inside `Row`s—always wrap values in `Flexible` to survive `1.3×` font scaling.
- **Don't** display `"Rp0"` when UMK is unset, or treat unfiltered regional holidays as active work-calendar holidays.
