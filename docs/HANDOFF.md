# Handoff (continuing in cloud)

Source of truth: `docs/PLAN.md`. Follow its phases in order. UI is kept bare-minimum until the final UI pass (owner's call).

## Status
- Phase 0: done (Flutter 3.50.3, Firebase app `scribe-97e6a`, package `com.scribe.scribe`, debug SHA-1 added).
- Phase 1: done except 1 h+ video and WhatsApp .opus tests. See `docs/spike_notes.md`.
- Phase 2: logic (validators, error mapper, settings, AuthService) tested. Bare screens + router written but NOT yet run or verified on a device (build was interrupted).
- Phase 3+: not started (drift, sync, rules, pipeline...).

## Not in the repo (create locally)
- `dart_defines.json` (gitignored): `GROQ_API_KEY`, `SUPABASE_URL` (https://zpssxoevxwsrlcabuwmw.supabase.co), `SUPABASE_ANON_KEY`. See `dart_defines.example.json`.
- Run with `--dart-define-from-file=dart_defines.json`.

## Environment notes
- Android NDK is pinned to 27.1.12297006 in `android/app/build.gradle.kts`; `minSdk 24`.
- Material is imported from `package:material_ui/material_ui.dart` (Flutter 3.50 deprecates `flutter/material.dart`).
- Cloud sessions cannot reach the phone: on-device tests (ffmpeg, auth, foreground service) must run on the owner's machine.
