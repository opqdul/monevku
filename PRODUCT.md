# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Indonesian MagangHub Kemnaker interns (peserta magang) using Android smartphones to track their daily logbook submission deadline (23:59 WIB), mentor review status, attendance history across periods, paid leave quota, official announcements, and estimated monthly stipend.

## Product Purpose

MonevKu is an unofficial, read-only Android companion for MagangHub Kemnaker accounts. It exists so interns can check today's logbook status, countdown to 23:59 WIB, mentor approval progress, remaining paid leave quota, announcements, and realistic stipend realization/projection in seconds—plus receive timely reminders and glance at a home screen widget—without repeatedly navigating the web portal. All write actions (submitting logbooks, filing leave, submitting stipend claims) remain on the official MagangHub website.

## Positioning

Strictly read-only, privacy-first, local-only monitoring enforced by automated tests (`test/readonly_guard_test.dart`): only GET requests plus the three official Kemnaker authentication endpoints are permitted, zero third-party analytics or backend servers exist, and saved SIAPkerja credentials stay encrypted on-device in Android Keystore.

## Operating Context

Used primarily one-handed on Indonesian Android phones (including Tecno, Oppo, Xiaomi, and Vivo devices with aggressive background battery restrictions) during commutes, work breaks, and evenings before 23:59 WIB, often on intermittent mobile data. Operates across Indonesia's three timezones (WIB, WITA, WIT) while honoring the 23:59 WIB submission cutoff. Complements the official MagangHub web dashboard (`monev.maganghub.kemnaker.go.id`) via an Android home screen widget, WorkManager background sync, and exact reminder alarms.

## Capabilities and Constraints

- **Read-only boundary:** Only `GET` requests plus `POST /auth/login`, `POST /auth/refresh`, and `POST /auth/logout` on official Kemnaker hosts (`monev.maganghub.kemnaker.go.id`, `monev-api.maganghub.kemnaker.go.id`, `account.kemnaker.go.id`).
- **Locale & timezone:** Indonesian (`id_ID`) UI copy, Rupiah (`Rp`) currency formatting, and 23:59 WIB (`Asia/Jakarta`) deadline calculations.
- **Billing periods:** Monthly periods run from the 21st of one month through the 20th of the next (clamped to internship start/end dates), requiring attendance and daily logs spanning both calendar months in the period and browsing past periods.
- **Eight official presence states:** Hadir disetujui, Izin disetujui, Tidak Hadir, Kehadiran Ditolak, Perlu Tindakan Anda, Menunggu Tindakan Mentor, Belum Diisi, and Hari Libur—respecting each participant's scheduled `off_days` and national/regional holidays.
- **Stipend calculation rules (confirmed):** Paid leave quota is 3 workdays per period; rejected days are excluded from realized pay; realized stipend separates Approved vs Pending review clearly; period projection caps at full UMK minus incurred absences and unpaid leave; built-in 2026 UMK/UMP fallback table (`lib/core/umk_data.dart`) with local manual override.
- **Authentication & sync:** Direct SIAPkerja API login with WebView fallback, encrypted local credentials, rate-limited auto-login on session expiry (disabled after intentional sign-out), offline cache fallback, Android home screen widget, and exact-alarm + WorkManager reminders.
- **Unofficial disclaimer:** Must clearly communicate that MonevKu is not affiliated with Kemnaker or MagangHub.

## Brand Commitments

- **Name:** MonevKu
- **Voice:** Calm, clear, plain Indonesian utility copy—never raw backend enum strings or developer exceptions.
- **Confirmed visual boundary:** Clean, restrained Material 3 with a unified brand accent (deep slate/teal or institutional blue) and semantic color reserved strictly for status; explicitly rejects rainbow pastel bento cards and decorative multi-color gradients.

## Evidence on Hand

- Existing Flutter/Android codebase (`lib/`, `android/`, `test/`, `tool/`).
- Bundled Plus Jakarta Sans font files (`assets/fonts/`) and launcher/widget assets (`assets/icon/`, `android/app/src/main/res/`).
- Built-in 2026 UMK/UMP table (`lib/core/umk_data.dart`) and automated test suite (`test/`).
- Live MagangHub API contracts (`lib/data/api/monev_api.dart`, `lib/data/models.dart`); no fabricated metrics or unverified claims.

## Product Principles

- **Truth before optimism:** Never overstate stipend estimates or misclassify leave, pending, or rejected days as approved attendance.
- **Read-only safety and transparency:** Honor strict read-only boundaries, save credentials only after verified sign-in, and confirm destructive account actions.
- **Five-second daily glance:** Surface today's logbook status, deadline urgency, and actionable alerts clearly without duplicating widgets across tabs.
- **Resilient on real Android hardware:** Recover gracefully from flaky networks, cross-month boundaries, Android 12–15 differences, and OEM background limits.

## Accessibility & Inclusion

- WCAG AA contrast (≥4.5:1 normal text, ≥3:1 large text) across both light and dark themes.
- Full TalkBack screen-reader semantics so attendance/review status is never communicated by color or micro-shape alone.
- Android ≥48×48 dp touch targets, clean layout scaling at 1.3×+ system font scale, and adaptive navigation across phone and tablet/landscape widths.
