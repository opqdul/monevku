---
version: 1
slug: "lib-ui"
primary_target: "lib/ui"
related_targets: []
---

# Surface Brief: MonevKu Android App (`lib/ui`)

- **Scope:** Full Android Flutter UI (`LoginPage`, `AppShell`, `BerandaPage`, `RiwayatPage`, `UangSakuPage`, `PengumumanPage`, `AkunPage`, shared theme/widgets, Android home widget & full-screen reminder alarm overlay).
- **Mode:** Operate
- **Audience:** Indonesian MagangHub Kemnaker interns checking daily 23:59 WIB logbook deadlines, mentor review states, attendance history across periods 1–6, paid leave quota, announcements, and stipend realization/projection one-handed on Android phones.
- **Job:** Deliver a truthful 5-second daily status glance and reliable full-period financial/attendance record without pastel visual noise, metric duplication, or broken states.
- **Proof:** Live MagangHub API data across all 6 periods, official holiday scope filtering, exact `FLOOR_TO_RUPIAH` stipend split (Approved vs Pending), official submitted claim history, and automated read-only + WCAG AA contrast tests.
- **Constraints:** Material 3 Android conformance (80dp `NavigationBar` on compact, `NavigationRail` on expanded, ≥48dp targets, 1.3× font scale safe, full TalkBack semantics, light + dark first-class), Indonesian (`id_ID`) copy, strictly read-only Kemnaker API + isolated read-only GitHub Releases updater.

## Direction contract

- **THESIS:** Own the calm, verifiable precision of an Indonesian civic utility ledger (**Harbor Metric Slate**) and refuse the rainbow pastel bento / wellness-tracker AI-slop default.
- **OWN-WORLD:** Matte graphite dark (`#0F1318` ground, `#171D24` cards, `#253240` 1dp borders) and crisp chalk-slate light (`#F2F5F8` ground, `#FFFFFF` cards, `#DCE4EC` 1dp borders), anchored by a single Harbor Teal-Blue brand accent (`#0B6E7F` light / `#59C3D6` dark), Plus Jakarta Sans with `tabularFigures()`, zero fuzzy drop shadows, and semantic status hues strictly quarantined inside bounded badges and status indicators (always paired with distinct icons/shapes).
- **STORY:** In one glance the intern knows today's exact logbook state and time left to 23:59 WIB, sees the entire 21st–20th period cadence on the live **Period Pulse Strip**, reads honest Approved-vs-Pending Rupiah figures and adjusted maximum projection, switches cleanly across Periods 1–6, and trusts every tap and reminder.
- **FIRST VIEWPORT:** Clean top bar with user identity and Account avatar button; context-aware Today status & `23:59 WIB` deadline card (primary CTA only when action is needed); signature horizontal **Period Pulse Strip** showing every workday of the active period as height+status ticks; split Approved-vs-Pending stipend card; compact Leave + Unread Announcements rows; standard 80dp Material 3 `NavigationBar` with unread badge on Pengumuman (switching to `NavigationRail` on expanded widths).
- **FORM:** Harbor Metric Slate (candidate 5 of 7, Re-Roll Round 1, raised with disciplines from declined challengers: pulse-strip density, color quarantine, inactive dimming, strict tabular alignment), `seed:9bf01e4fc5cf79cc`.
- **FINISH:** "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"
