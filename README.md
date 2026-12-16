<p align="center"><img src="docs/icon_rounded.png" width="96" alt="Scribe icon"></p>

# Scribe

Turn lectures, meetings and voice notes (audio or video, any length) into searchable, timestamped
transcripts on your phone. Tap a line to hear it, search across everything you've recorded, attach
whiteboard photos, and hand any transcript to the AI app you already use with **Send to AI**.

Flutter + Firebase (Auth, Firestore, Cloud Messaging) · Groq Whisper for transcription · Supabase Storage for photos.

## Course requirements checklist

✅ done · ⚠️ done differently / partly · ❌ not done

| # | Requirement | | How |
|---|---|---|---|
| 1 | **Authentication** | ✅ | Email sign-up (validation, confirm password, loading, messages), login with remember me, forgot password, auto-login via `authStateChanges`, logout. Google sign-in as a bonus. |
| 2 | **Database & CRUD** | ✅ | Local SQLite (drift) + Firestore per user. Create/read/update/delete transcripts, folders, presets, photos; confirm dialogs; live `StreamBuilder`/stream UI. Offline-first outbox queue, auto-sync, sync status badge. Firestore security rules in `firestore.rules`. |
| 3 | **REST API** | ✅ | Groq API with `http`: `GET /models` (key test) and transcription POST. JSON models, timeouts, 4xx/5xx/429 handling, retry with backoff, loading states. |
| 4 | **UI & navigation** | ✅ | 15+ screens incl. splash, auth, home, library, detail, settings. Bottom nav (side rail in landscape/tablets), tab bar on detail, AppBar everywhere, Material 3, themes. |
| 5 | **Media** | ⚠️ | Camera + gallery (`image_picker`), compression, thumbnails, full-screen zoom viewer, cached images, delete. Uploads go to **Supabase Storage** instead of Firebase Storage (Firebase Storage needs the paid Blaze plan); URLs are stored in Firestore. |
| 6 | **Search & filter** | ✅ | Real-time full-text search (SQLite FTS5) with highlighted hits; filters: folder, tags, type, status, favourites, date range; 6 sort options; clear-all + active filter count. |
| 7 | **Errors & validation** | ✅ | Validated forms (email, password strength, lengths, tags), offline detection, friendly Firebase/HTTP error messages, snackbars/dialogs, try/catch + logging. |
| 8 | **Settings & profile** | ⚠️ | Profile: name, email change, avatar upload. Settings: dark/light/system, 6 colour themes, text size, default language, notifications, timestamps, follow playback… persisted with `shared_preferences`. About (version), privacy, logout. Account deletion (optional) not done. |
| — | **Advanced (need 2)** | ✅ | Home-screen widget (latest transcript, Record/Import) · Push notifications (FCM + local, tap handling, setting) · Data visualisation (`fl_chart` Insights) · Audio/Video (recording, player with speed/seek, video playback) · Social sharing (`share_plus`, TXT/MD/PDF/SRT/VTT export) · Offline mode. |
| — | **Code quality** | ✅ | `models/ screens/ widgets/ services/ utils/`, constants file, Riverpod state management, `flutter analyze` clean, unit tests, CI on every push. |
| — | **Deliverables** | ⚠️ | Source ✅ · APK ✅ (GitHub Releases) · README ✅ · Firestore schema ✅ (`docs/firestore_schema.json`) · screenshots, demo video, test report, slides ❌ still to do. |

## Install

Download `Scribe_v1.0.apk` from the repo's **Releases** page and open it on an Android 7+ phone
(allow "install unknown apps").

## Run from source

Requirements: Flutter 3.50+, Android SDK (compileSdk 37), JDK 17+.

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # drift code
flutter run --dart-define-from-file=dart_defines.json
```

`dart_defines.json` (not committed):

```json
{ "GROQ_API_KEY": "gsk_…", "SUPABASE_URL": "https://<ref>.supabase.co", "SUPABASE_ANON_KEY": "…" }
```

CI builds an APK on any push whose commit message contains `[apk]` (secrets `DART_DEFINES`, `DEBUG_KEYSTORE_B64`).

## Firebase / Supabase setup

1. Create a Firebase project, add the Android app `com.scribe.scribe`, put `google-services.json` in `android/app/`.
2. Enable **Email/Password** and **Google** sign-in (add your SHA-1 for Google).
3. Create a Firestore database and deploy rules: `firebase deploy --only firestore:rules`.
4. Supabase: create a public bucket `attachments`, run `docs/supabase_policies.sql`, and add Firebase under
   **Authentication → Third-party Auth** with your Firebase project ID.

## Main packages

flutter_riverpod · go_router · drift · firebase_auth · cloud_firestore · firebase_messaging · google_sign_in ·
http · ffmpeg_kit_flutter_new_audio · record · just_audio · video_player · image_picker · flutter_image_compress ·
supabase_flutter · cached_network_image · photo_view · fl_chart · share_plus · pdf · receive_sharing_intent ·
flutter_local_notifications · home_widget · flutter_foreground_task · connectivity_plus · shared_preferences · package_info_plus

## Known issues / limitations

- Transcription needs internet (Groq). The free Groq quota is shared; you can add your own key in Settings.
- "Auto" language may label Urdu as Hindi; pick Urdu explicitly for Urdu recordings.
- Audio/video files stay on the device that recorded them; other devices get the transcript and photos only.
- Android only (no iOS build tested).

## Future enhancements

Speaker labels, on-device transcription, account deletion, iOS build.

## Credits

Groq (Whisper large-v3 turbo) · Firebase · Supabase · FFmpeg · Solarized palette by Ethan Schoonover · Flutter & package authors.
