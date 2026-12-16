# Scribe: implementation plan

> Working name "Scribe". Rename freely (app name, package id, repo).
> Course requirements: `Mobile_App_Project_Guidelines.pdf` (same folder). Every rubric item is mapped in §13.

---

## 0. Instructions for the implementing agent (read first)

1. **Machine:** Windows 11, PowerShell. **C: has about 6 GB free. Never install or cache anything on C:.** All SDKs, caches, emulators, keystores and build temp files go on **D:** (see §2). If a tool insists on C:, stop and ask the user.
2. **Work in phases (§14), in order.** Each phase has acceptance criteria. Don't start the next phase until they pass. After every phase, `flutter analyze` must be clean and `flutter test` must pass. Commit at the end of each phase with a clear message.
3. **Package versions:** add packages with `flutter pub add <name>` so you get the latest compatible version. Don't copy version numbers from this file. Several packages are pre-1.0 (`shadcn_ui`, `forui`) or change their APIs often (`google_sign_in`, `share_plus`, `flutter_foreground_task`, `record`, `drift`). **Read each package's current pub.dev README before using it.** Class and method names in this file show intent, not guaranteed signatures.
4. **Secrets:** never commit API keys. `dart_defines.json` is gitignored; commit `dart_defines.example.json` with placeholder values.
5. **Code standards (graded):** follow the folder layout in §5. No `print`: use `utils/logger.dart`. No magic numbers or strings in widgets: put them in `utils/constants.dart`. Use meaningful names, comment non-obvious logic, and remove unused imports.
6. **Ask the user when blocked on anything that needs them:** creating Firebase, Supabase or Groq accounts or keys, adding SHA-1 fingerprints to Firebase, `firebase login`, connecting the phone over USB, accepting licences, or choosing the app name and Student IDs.
7. **Test device:** the user's Android phone (Snapdragon 865, arm64). Android only; no iOS.

---

## 1. Product

**One-liner:** pick an audio or video file (lecture, meeting, interview, voice note…) or record one, and get back an accurate, **timestamped** transcript. You can play the audio synced to the text, edit it, search across *all* your recordings, export it, or hand it to whatever AI chat you already use.

**Positioning: a general-purpose transcript layer, not a study app and not an AI wrapper.** Everyone already has their own AI chat. What those chats are bad at is the *input side*: long recordings hit limits, video has to be converted first, and nothing is kept or searchable afterwards. Scribe:
- handles hour-plus recordings and video files without fuss (automatic compression and chunking)
- keeps a searchable library: "where did someone say *eigenvalue*?" across 40 recordings, and tapping the hit jumps to that moment in the audio
- **Send to AI**: one tap copies the transcript plus a saved prompt preset (Summary, Study notes, Flashcards, Action items, …, or your own) and opens the Android share sheet to ChatGPT, Gemini, Claude or any other app

**Constraints:** 100% free services. Languages: mostly English, sometimes Urdu.

---

## 2. Environment setup (Phase 0)

### Already on the machine (reuse it, don't reinstall)
`D:\bredbord-build` belongs to another of the user's projects. Reuse its JDK, SDK and Gradle home, and let Gradle/Flutter add SDK components there. **Don't delete or modify anything else in that folder.**

| Thing | Location (checked 2026-12-16) |
|---|---|
| JDK 21 | `D:\bredbord-build\jdk-21` (`JAVA_HOME` already set) |
| Android SDK | `D:\bredbord-build\android-sdk` (`ANDROID_HOME` and `ANDROID_SDK_ROOT` set). Has platform `android-37`, build-tools `36.0.0` / `37.0.0`, NDK `27.1.12297006`, cmdline-tools, cmake, platform-tools. Missing platforms or NDK versions get downloaded into this folder automatically, which is fine |
| adb | `D:\bredbord-build\android-sdk\platform-tools\adb.exe` (on PATH) |
| Gradle home | `GRADLE_USER_HOME=D:\bredbord-build\gradle-home` (already set) |
| Android user home | `ANDROID_USER_HOME=D:\bredbord-build\android-user-home` (already set) |
| git 2.45 | `C:\Program Files\Git` (on PATH) |
| node 24 | `D:\NODEEE\node.exe` (on PATH). **The npm global prefix and cache are on C:** (`%APPDATA%\npm`, `%LOCALAPPDATA%\npm-cache`). Move them to D: before installing anything (see below) |
| python 3.12 | `C:\Users\Home\AppData\Local\Programs\Python\Python312` |
| Flutter / Dart | **not installed yet**; it goes to `D:\dev\flutter` |
| Project folder | `D:\appdev` (this plan + `Mobile_App_Project_Guidelines.pdf`); the Flutter project goes to `D:\appdev\scribe` |

### Steps
```powershell
New-Item -ItemType Directory -Force D:\dev, D:\dev\tmp, D:\dev\pub-cache
git clone https://github.com/flutter/flutter.git -b stable D:\dev\flutter
```
Persistent **user** environment variables (set with `[Environment]::SetEnvironmentVariable(name, value, 'User')`, then open a new shell):
- `PATH` += `D:\dev\flutter\bin;D:\dev\pub-cache\bin`
- `PUB_CACHE=D:\dev\pub-cache`
- `ANALYZER_STATE_LOCATION_OVERRIDE=D:\dev\dart-server` (moves the Dart analysis cache off C:)
- `ANDROID_AVD_HOME=D:\dev\avd` (only if an emulator is ever created; prefer the real phone)

Then:
```powershell
flutter config --android-sdk D:\bredbord-build\android-sdk --jdk-dir D:\bredbord-build\jdk-21
flutter doctor --android-licenses
flutter doctor -v
```
- **npm (currently on C:):** run `npm config set prefix D:\dev\npm-global` and `npm config set cache D:\dev\npm-cache`, and add `D:\dev\npm-global` to the user PATH. Then `npm i -g firebase-tools`, and `dart pub global activate flutterfire_cli`.
- The **user** runs `firebase login` (it's interactive; ask them).
- Gradle temp files: in `android/gradle.properties` add `-Djava.io.tmpdir=D:/dev/tmp` to `org.gradle.jvmargs`.
- Phone: enable USB debugging, then check `adb devices`.

### Create the project
```powershell
cd D:\appdev
flutter create --org com.scribe --project-name scribe --platforms android scribe
```
The repo root is `D:\appdev\scribe`. Copy this file to `scribe/docs/PLAN.md`. Run `git init`. Name the GitHub repo `StudentIDs_Scribe` (ask the user for the IDs).

**Phase 0 acceptance:** `flutter doctor` shows the Android toolchain OK, and the counter app runs on the phone via `flutter run`.

---

## 3. External accounts & config (Phase 0b, needs the user)

1. **Firebase** (Spark/free plan; no card):
   - Create the project.
   - Enable Authentication → Sign-in method → **Email/Password** AND **Google** (pick a project support email).
   - **SHA-1 fingerprints (required for Sign in with Google on Android):**
     - Print the debug keystore SHA-1: `D:\bredbord-build\jdk-21\bin\keytool -list -v -keystore D:\bredbord-build\android-user-home\debug.keystore -alias androiddebugkey -storepass android -keypass android`
     - Ask the user to add that SHA-1 in Firebase Console → Project Settings → Your Apps (Android). (Also add the release SHA-1 when `scribe.jks` is created in §12.)
   - Create a Firestore database (production mode, nearest region).
   - Run `flutterfire configure --project=<id> --platforms=android` **after** adding the debug SHA-1 so `google-services.json` includes the OAuth client IDs. Both `lib/firebase_options.dart` and `android/app/google-services.json` are fine to commit.
   - Deploy the Firestore rules (§6.3) with `firebase deploy --only firestore:rules` (add `firebase.json` + `firestore.rules` to the repo).
   - **Do NOT use Firebase Storage.** It requires the paid Blaze plan; Spark projects have been blocked since Feb 2026.
2. **Groq** (free): console.groq.com → API keys → create a key.
3. **Supabase** (free), used only for image storage:
   - Create the project, then a Storage bucket `attachments` set to **public**.
   - Authentication → Third-party Auth → Add **Firebase** → enter the Firebase project ID.
   - Run the SQL in §6.4.
   - Copy the project URL and the publishable (anon) key.
4. `dart_defines.json` (gitignored):
   ```json
   { "GROQ_API_KEY": "...", "SUPABASE_URL": "https://xxx.supabase.co", "SUPABASE_ANON_KEY": "..." }
   ```
   Run and build with `--dart-define-from-file=dart_defines.json`. Read the values with `const String.fromEnvironment('GROQ_API_KEY')` in `utils/env.dart`.

---

## 4. Dependencies

| Purpose | Packages |
|---|---|
| State / routing | `flutter_riverpod`, `go_router` |
| UI | `shadcn_ui` (includes Lucide icons), `fl_chart`, `cached_network_image`, `photo_view` |
| Firebase & Auth | `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`, `firebase_messaging` |
| Local data | `drift`, `drift_flutter`, `path_provider`, `path`, `shared_preferences`, `flutter_secure_storage` |
| Network | `http` (**the guidelines name it; don't use dio**), `connectivity_plus` |
| Media | `file_picker`, `image_picker`, `flutter_image_compress`, `record`, `just_audio`, `video_player`, `ffmpeg_kit_flutter_new_audio`, `permission_handler` |
| Image hosting | `supabase_flutter` |
| Background / notifications | `flutter_foreground_task`, `flutter_local_notifications` |
| Share / export | `share_plus`, `receive_sharing_intent` (if unmaintained, use `share_handler`), `pdf` |
| Misc | `uuid`, `intl`, `package_info_plus`, `url_launcher` |
| Dev | `build_runner`, `drift_dev`, `mocktail`, `flutter_native_splash`, `flutter_launcher_icons`, `flutter_lints` |

**State management:** Riverpod (plain `Provider` / `StreamProvider` / `Notifier` / `AsyncNotifier`; no Riverpod codegen). The README must state this choice (guideline 4.3).

---

## 5. Architecture & project structure

### Layers
```
screens/widgets  ──watch──►  providers (Riverpod)  ──►  repositories  ──►  drift (local DB = source of truth for UI)
                                                         │                     ▲
                                                         ├─► outbox ──► SyncService ──► Firestore
                                                         │                     ▲ (pull listeners write back into drift)
                                                         └─► services: Groq, ffmpeg, Supabase, notifications, export
```
- **The UI only ever reads from drift** (reactive `watch()` streams). That gives offline-first behaviour for free.
- **Every write** goes repository → drift (in a transaction) → outbox row. `SyncService` pushes the outbox to Firestore when online and pulls remote changes back into drift.
- **One local DB file per user:** `scribe_<uid>.sqlite`. `databaseProvider` depends on the current uid; it's created on login and closed on logout. Media lives under `<appDocuments>/users/<uid>/`.

### Folder tree (guideline 4.1 + `providers/`)
```
lib/
  main.dart                      # bootstrap (see below)
  app.dart                       # ShadApp + MaterialApp.router, theme from settings
  router.dart                    # go_router config + redirects
  models/
    transcript.dart              # Transcript + enums TranscriptStatus, SourceType
    segment.dart
    folder.dart
    attachment.dart              # + UploadState enum
    prompt_preset.dart
    user_profile.dart
    app_settings.dart
    groq_models.dart             # GroqTranscription, GroqSegment, GroqModelInfo (fromJson)
    app_exception.dart           # sealed AppException hierarchy
    sync_status.dart
    library_query.dart           # search text + filters + sort (immutable, copyWith)
  services/
    local_db/
      database.dart              # @DriftDatabase, migrations, per-user open
      tables.drift               # tables, FTS5, triggers, named queries
      daos/ transcript_dao.dart, folder_dao.dart, preset_dao.dart, attachment_dao.dart, outbox_dao.dart, stats_dao.dart
    repositories/
      transcript_repository.dart, folder_repository.dart, preset_repository.dart,
      attachment_repository.dart, profile_repository.dart
    auth_service.dart
    firestore_service.dart       # mapping to/from Firestore docs
    sync_service.dart
    connectivity_service.dart
    groq_service.dart
    media_processing_service.dart  # ffmpeg / ffprobe
    transcription_job_service.dart # queue + pipeline orchestrator
    storage_service.dart         # Supabase image upload/delete
    image_service.dart           # pick + compress
    recorder_service.dart
    notification_service.dart    # local + FCM
    export_service.dart          # TXT/MD/SRT/VTT/PDF + Send-to-AI text builder
    share_intake_service.dart
    settings_service.dart        # shared_preferences + secure storage
  providers/
    auth_providers.dart, db_providers.dart, settings_provider.dart, library_providers.dart,
    transcript_providers.dart, job_providers.dart, sync_providers.dart, stats_providers.dart, player_providers.dart
  screens/
    splash/splash_screen.dart
    auth/login_screen.dart, register_screen.dart, forgot_password_screen.dart
    shell/home_shell.dart        # bottom NavigationBar
    home/home_screen.dart
    library/library_screen.dart, folders_screen.dart
    new_transcription/new_transcription_screen.dart
    recorder/recorder_screen.dart
    transcript/transcript_detail_screen.dart, transcript_tab.dart, photos_tab.dart, info_tab.dart, send_to_ai_sheet.dart
    photos/photo_preview_screen.dart, photo_viewer_screen.dart
    presets/presets_screen.dart, preset_edit_screen.dart
    stats/stats_screen.dart
    settings/settings_screen.dart, edit_profile_screen.dart, about_screen.dart, privacy_screen.dart
  widgets/
    app_scaffold.dart, sync_badge.dart, offline_banner.dart, transcript_card.dart, status_badge.dart,
    job_progress_card.dart, empty_state.dart, error_view.dart, loading_overlay.dart, filter_bar.dart,
    search_field.dart, segment_tile.dart, player_bar.dart, confirm_dialog.dart, tag_input.dart,
    folder_select.dart, avatar_picker.dart, image_grid.dart, kpi_tile.dart, section_header.dart, waveform.dart
  utils/
    constants.dart, env.dart, validators.dart, formatters.dart, error_mapper.dart, logger.dart,
    debouncer.dart, theme.dart, breakpoints.dart, fts_query.dart, hallucination_filter.dart
test/
  fixtures/ (Groq JSON samples), unit/, widget/
docs/
  PLAN.md, spike_notes.md, firestore_schema.json, schema.md, TEST_REPORT.md, screenshots/
```

### `main.dart` bootstrap order
1. `WidgetsFlutterBinding.ensureInitialized()`
2. Set `FlutterError.onError` and `PlatformDispatcher.instance.onError` to log through `logger`, and show a friendly SnackBar for non-fatal errors. Set `ErrorWidget.builder` to a friendly widget in release builds.
3. `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
4. `Supabase.initialize(url, anonKey, accessToken: () async => FirebaseAuth.instance.currentUser?.getIdToken())`. With `accessToken` set, Supabase's own auth methods are unavailable. That's expected, because Firebase is the auth.
5. `SharedPreferences.getInstance()` → override `sharedPrefsProvider`
6. `NotificationService.init()`, `FlutterForegroundTask.initCommunicationPort()` (per package docs)
7. `runApp(ProviderScope(overrides: [...], child: ScribeApp()))`

---

## 6. Data model

### 6.1 Enums
- `TranscriptStatus`: `queued`, `preparing`, `transcribing`, `waitingForNetwork`, `rateLimited`, `done`, `failed`, `cancelled`
- `SourceType`: `audioFile`, `videoFile`, `recording`, `shared`
- `UploadState`: `pending`, `uploaded`, `failed`
- `OutboxOp`: `upsert`, `delete`. `EntityType`: `transcript`, `folder`, `preset`, `attachment`, `profile`

### 6.2 Drift (local SQLite), in `tables.drift`
All timestamps are stored as UTC epoch millis (`INTEGER`). IDs are UUID v4 strings, except `segments.id`.

```sql
CREATE TABLE folders (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,                 -- 1..40, unique (case-insensitive) per user
  color INTEGER NOT NULL,             -- index into constants palette (0..7)
  vocabulary_hint TEXT,               -- default hint for new transcriptions in this folder
  default_language TEXT,              -- 'auto' | 'en' | 'ur' | NULL
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE transcripts (
  id TEXT NOT NULL PRIMARY KEY,
  title TEXT NOT NULL,                -- 1..120
  folder_id TEXT REFERENCES folders(id) ON DELETE SET NULL,
  tags TEXT NOT NULL DEFAULT '[]',    -- JSON array of strings (TypeConverter<List<String>>)
  source_type TEXT NOT NULL,
  original_file_name TEXT NOT NULL,
  original_media_path TEXT,           -- local; NULL if deleted / synced from another device
  audio_path TEXT,                    -- local compressed .ogg; NULL if not on this device
  is_video INTEGER NOT NULL DEFAULT 0,
  duration_ms INTEGER,
  file_size_bytes INTEGER NOT NULL,
  language TEXT NOT NULL DEFAULT 'auto',
  detected_language TEXT,
  vocabulary_hint TEXT,
  status TEXT NOT NULL,
  progress REAL NOT NULL DEFAULT 0,   -- 0..1
  status_message TEXT,                -- "Transcribing part 3 of 7", error text, etc.
  chunk_count INTEGER NOT NULL DEFAULT 0,
  chunks_done INTEGER NOT NULL DEFAULT 0,
  resume_at INTEGER,                  -- when rateLimited: epoch ms to resume
  full_text TEXT NOT NULL DEFAULT '', -- denormalised join of segments (for preview/export/word count)
  word_count INTEGER NOT NULL DEFAULT 0,
  is_favorite INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE segments (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  transcript_id TEXT NOT NULL REFERENCES transcripts(id) ON DELETE CASCADE,
  idx INTEGER NOT NULL,               -- order within transcript
  chunk_index INTEGER NOT NULL,       -- which audio chunk produced it (for resume)
  start_ms INTEGER NOT NULL,
  end_ms INTEGER NOT NULL,
  text TEXT NOT NULL,
  edited INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX segments_by_transcript ON segments (transcript_id, idx);

CREATE VIRTUAL TABLE segments_fts USING fts5(text, content='segments', content_rowid='id', tokenize='unicode61');
-- keep FTS in sync
CREATE TRIGGER segments_ai AFTER INSERT ON segments BEGIN
  INSERT INTO segments_fts(rowid, text) VALUES (new.id, new.text); END;
CREATE TRIGGER segments_ad AFTER DELETE ON segments BEGIN
  INSERT INTO segments_fts(segments_fts, rowid, text) VALUES ('delete', old.id, old.text); END;
CREATE TRIGGER segments_au AFTER UPDATE ON segments BEGIN
  INSERT INTO segments_fts(segments_fts, rowid, text) VALUES ('delete', old.id, old.text);
  INSERT INTO segments_fts(rowid, text) VALUES (new.id, new.text); END;

CREATE TABLE attachments (
  id TEXT NOT NULL PRIMARY KEY,
  transcript_id TEXT NOT NULL REFERENCES transcripts(id) ON DELETE CASCADE,
  local_path TEXT,                    -- compressed jpeg kept until uploaded
  storage_path TEXT NOT NULL,         -- '<uid>/transcripts/<tid>/<aid>.jpg'
  download_url TEXT,                  -- Supabase public URL once uploaded
  caption TEXT,                       -- 0..200
  width INTEGER, height INTEGER, size_bytes INTEGER,
  upload_state TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE prompt_presets (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,                 -- 1..40, unique per user
  body TEXT NOT NULL,                 -- 10..4000
  sort_order INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE outbox (
  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  op TEXT NOT NULL,
  extra TEXT,                         -- JSON, e.g. storage paths to delete for an attachment/transcript delete
  created_at INTEGER NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  next_attempt_at INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  UNIQUE (entity_type, entity_id)     -- coalescing: newer op replaces older (INSERT OR REPLACE)
);
```
- Enable FTS5 for drift's analyzer in `build.yaml`: `drift_dev` → `options: sql: dialect: sqlite, options: modules: [fts5]`. FTS5 comes bundled with `sqlite3_flutter_libs`, which `drift_flutter` pulls in.
- Turn on `PRAGMA foreign_keys = ON` in `beforeOpen`.
- `schemaVersion = 1`. Write a `MigrationStrategy` with `onCreate`. Future changes go through `onUpgrade` steps.
- The outbox payload is **not** stored. At push time the sync service reads the current row, so repeated edits coalesce into one push. A `delete` op replaces a pending `upsert`. For deletes, `extra` holds what to clean up remotely (storage paths, segment chunk count).

### 6.3 Firestore (cloud)
```
users/{uid}
  displayName, email, photoUrl, photoStoragePath, fcmTokens: [string], createdAt, updatedAt
users/{uid}/folders/{folderId}
  name, color, vocabularyHint, defaultLanguage, createdAt, updatedAt
users/{uid}/presets/{presetId}
  name, body, sortOrder, createdAt, updatedAt
users/{uid}/transcripts/{transcriptId}            # only pushed once status == done
  title, folderId, tags[], sourceType, originalFileName, isVideo, durationMs, fileSizeBytes,
  language, detectedLanguage, vocabularyHint, wordCount, preview (first 280 chars),
  isFavorite, segmentChunkCount, schemaVersion: 1, createdAt, updatedAt
users/{uid}/transcripts/{transcriptId}/segmentChunks/{000,001,...}
  index, segments: [{ s: startMs, e: endMs, t: text, ed: edited }]   # ≤ 400 segments per doc (stays far below the 1 MB doc limit)
users/{uid}/transcripts/{transcriptId}/attachments/{attachmentId}
  storagePath, downloadUrl, caption, width, height, sizeBytes, createdAt
```
Timestamps are Firestore `Timestamp`s. Write `docs/firestore_schema.json` with one sample of each document (a deliverable).

`firestore.rules`:
```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function isOwner(uid) { return request.auth != null && request.auth.uid == uid; }
    match /users/{uid} {
      allow read, write: if isOwner(uid);
      match /transcripts/{tid} {
        allow read, delete: if isOwner(uid);
        allow create, update: if isOwner(uid)
          && request.resource.data.title is string
          && request.resource.data.title.size() > 0
          && request.resource.data.title.size() <= 120;
        match /{sub=**} { allow read, write: if isOwner(uid); }
      }
      match /folders/{id} { allow read, write: if isOwner(uid); }
      match /presets/{id} { allow read, write: if isOwner(uid); }
      // No catch-all match here: rules are OR-ed, so a wildcard would bypass the transcript validation above.
    }
  }
}
```

### 6.4 Supabase Storage (images)
- Bucket `attachments` is **public**: the guidelines want download URLs stored in Firestore, and public URLs never expire. Paths contain UUIDs, so they can't be guessed. Upload, update and delete are restricted to the owner. List "public image URLs" under Known Issues.
- Paths: `<uid>/transcripts/<tid>/<aid>.jpg` and `<uid>/profile/avatar_<epochMs>.jpg`.
- Firebase ID tokens don't carry a `role` claim, so Supabase runs their requests as the **`anon`** Postgres role. Adding the claim would need Cloud Functions, which require the paid plan. So the policies target `anon, authenticated` and check the token's issuer, audience and subject. A request made with only the anon key has no Firebase `sub`, so it fails these checks.

```sql
create or replace function public.is_owner_firebase_path(object_name text)
returns boolean language sql stable as $$
  select (auth.jwt() ->> 'iss') = 'https://securetoken.google.com/FIREBASE_PROJECT_ID'
     and (auth.jwt() ->> 'aud') = 'FIREBASE_PROJECT_ID'
     and (storage.foldername(object_name))[1] = (auth.jwt() ->> 'sub');
$$;

create policy "scribe_select_own" on storage.objects for select to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_insert_own" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_update_own" on storage.objects for update to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
create policy "scribe_delete_own" on storage.objects for delete to anon, authenticated
  using (bucket_id = 'attachments' and public.is_owner_firebase_path(name));
```
Verify this in Phase 5:
- uploading to your own folder works
- uploading to another uid's folder fails
- an anon-key-only request fails

If the third-party-auth setup can't be made to work, fall back to **Cloudinary** (free) and document it. **Ask the user first.**

---

## 7. Core services

### 7.1 `GroqService` (Feature 3: REST API)
- Base URL: `https://api.groq.com/openai/v1`. Header `Authorization: Bearer <key>`. The key is the secure-storage override if set, else `Env.groqApiKey`.
- **`transcribe(File audio, {String? language, String? prompt})`** → `GroqTranscription`
  - `http.MultipartRequest('POST', '/audio/transcriptions')`
  - Fields:
    - `model=whisper-large-v3-turbo`
    - `response_format=verbose_json`
    - `temperature=0`
    - `timestamp_granularities[]=segment`
    - `language=<en|ur>` (omit when auto)
    - `prompt=<hint>` (omit when empty; trim to about 800 characters, because Whisper only uses the last ~224 tokens)
  - Files: `file` (the `.ogg` chunk).
  - Timeout: 5 min per request (`.timeout()` on `send()` and on reading the body).
  - Response (parse defensively; numbers may be int or double):
    ```json
    { "text": "...", "language": "english", "duration": 600.0,
      "segments": [ { "id": 0, "start": 0.0, "end": 4.2, "text": " Hello...", "avg_logprob": -0.21, "no_speech_prob": 0.01 } ],
      "x_groq": { "id": "req_..." } }
    ```
- **`listModels()`**: `GET /models` → `{ "data": [ { "id": "...", "owned_by": "...", "active": true, "context_window": 448 } ] }`. This is the guideline-required **GET**. It powers Settings → "Test API key", which shows ✓ plus whether the whisper model is listed.
- **Error mapping** (error body: `{ "error": { "message", "type", "code" } }`):

| Status | Exception | Behaviour |
|---|---|---|
| 400 | `BadRequestException(message)` | Fail the job, show the message |
| 401 | `InvalidApiKeyException` | Fail the job; dialog with "Open settings" |
| 404 | `NotFoundException` | Fail the job ("Model not available") |
| 413 | `PayloadTooLargeException` | Re-split at 300 s chunks automatically, then retry once |
| 429 | `RateLimitedException(retryAfter)` | `retryAfter` comes from the `retry-after` header (seconds), else is parsed from the message (`"try again in 7m12.5s"`), else 60 s. Job → `rateLimited` with `resume_at`. **Not a failure.** |
| 5xx | `ServerException` | Retry with backoff 2 s / 8 s / 30 s, then fail |
| `SocketException` | `NoInternetException` | Job → `waitingForNetwork` |
| `TimeoutException` | `RequestTimeoutException` | Retry with the 5xx policy |

- **`utils/hallucination_filter.dart`**: Whisper invents text over silence ("Thank you.", "Thanks for watching!"). Drop segments with `no_speech_prob > 0.8 && avg_logprob < -1.0`. Collapse runs of more than 3 identical consecutive segment texts into one. Unit-test it.

### 7.2 `MediaProcessingService` (ffmpeg)
Uses `ffmpeg_kit_flutter_new_audio`; check its README for the import paths and session API.
- **`probe(path)`** → `{durationMs, hasAudio, hasVideo}` via FFprobe media information. No audio stream → `NoAudioTrackException` ("This file has no audio").
- **`compress(input, outputOgg, onProgress)`**:
  `-y -i "<in>" -vn -map 0:a:0 -ac 1 -ar 16000 -c:a libopus -b:a 24k -application voip "<out.ogg>"`
  - Progress = statistics time ÷ duration. Run it async and wrap the completion in a `Completer`. Cancel with `FFmpegKit.cancel(sessionId)`.
  - That's about 11 MB per hour of audio. Groq downsamples to 16 kHz mono anyway, so there's no quality loss that matters.
  - If `libopus` isn't in the build, fall back to `-c:a aac -b:a 32k out.m4a`. Confirm which works during the Phase 1 spike.
- **`split(audio, chunkDir, chunkSeconds = 600)`**:
  - If duration ≤ 660 s, use a single chunk and skip splitting.
  - v1: `-i "<audio>" -f segment -segment_time 600 -reset_timestamps 1 -c copy "<dir>/chunk_%03d.ogg"`. Then **probe each chunk** and accumulate the real start offsets. Don't assume exactly 600 s, because `-c copy` cuts on packet boundaries.
  - v2 (Phase 8): silence-aware cuts.
    1. Run `-i "<audio>" -af silencedetect=noise=-35dB:d=0.4 -f null -` and parse `silence_start`/`silence_end` from the log.
    2. For each target k·600 s, pick the nearest silence midpoint within ±45 s (fall back to the target if there isn't one).
    3. Cut each chunk with `-ss <start> -to <end> -c copy`.
- File locations:
  - originals and audio: `<docs>/users/<uid>/media/<tid>/original.<ext>` and `.../audio.ogg`
  - chunks: `<cache>/chunks/<tid>/`, deleted when the job finishes

### 7.3 `TranscriptionJobService` (queue + pipeline)
A single worker processes the queue in FIFO order (one job at a time; Groq rate limits make parallel work pointless). It's a kept-alive provider, started after login and stopped on logout.

1. **Create** (from the New Transcription form):
   - Stream-copy the picked file into the media folder, showing an "Importing…" progress dialog. For very large files, check free space first.
   - Insert a `transcripts` row with `status = queued`. Notify the worker. Navigate to `/transcript/:id`.
2. **preparing**: probe → save `duration_ms` and `is_video`; compress (progress 0 → 0.15); split → save `chunk_count`.
3. **transcribing**: for `i` from `chunks_done` to `chunk_count - 1`:
   - If offline: set `waitingForNetwork` and wait on the connectivity stream. This is not a failure.
   - `prompt` = vocabulary hint + `" "` + the last ~200 characters of the previous chunk's text. This keeps context across the cut.
   - Call Groq. Convert the result: `startMs = offsetMs[i] + seg.start * 1000`. Apply the hallucination filter.
   - In one transaction: insert the segments (`chunk_index = i`, continuing `idx`), set `chunks_done = i + 1`, set `progress = 0.15 + 0.85 * (i + 1) / chunk_count`, and set `status_message = "Transcribing part i+1 of n"`.
   - On 429: set `rateLimited` and `resume_at`, show "Free quota reached, resuming at 14:32", sleep until then (cancellable), and continue.
4. **done**:
   - Build `full_text` and `word_count`; save `detected_language` (first chunk's `language`).
   - Set `status = done`, `progress = 1`.
   - Delete the chunk folder. If the source was a video and `keep_original_video` is false, delete the original and keep `audio.ogg`.
   - Enqueue an outbox `upsert`.
   - Show a local notification "Transcript ready: <title>".
5. **failed**: set `status = failed` and a friendly `status_message`, and show a notification. **Retry** resumes from `chunks_done`: first delete segments where `chunk_index >= chunks_done`, then re-enter the pipeline. Prepare again if the chunk files are missing.
6. **cancel**: cancel the ffmpeg session or in-flight HTTP call (keep a cancel flag; for HTTP, close the `http.Client`) → `cancelled`. Retry works the same as for failed.
7. **App restart:** on start, reset any `preparing`, `transcribing`, `waitingForNetwork` or `rateLimited` rows to `queued` and resume them. Progress isn't lost because segments are saved per chunk.
8. **Foreground service** (`flutter_foreground_task`): while the queue is non-empty, run a foreground service whose ongoing notification says "Transcribing <title> · 43%". This keeps the process alive when the user leaves the app or the screen turns off. Enable the wake-lock option and stop the service when the queue is empty.
   - Manifest: declare the service with `foregroundServiceType="dataSync"`.
   - Permissions: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `WAKE_LOCK`, `POST_NOTIFICATIONS`.
   - Follow the package README exactly for the Android 14+ setup.
   - Settings has a "Disable battery optimisation" helper (permission_handler `ignoreBatteryOptimizations`) for aggressive OEMs.

### 7.4 `SyncService` (Feature 2: sync)
- **Push loop:** triggered by outbox changes (drift watch), by connectivity becoming online, by app resume, and by "Sync now". It processes rows where `next_attempt_at <= now`, ordered by `created_at`:
  - `transcript/upsert`:
    1. Read the transcript and its segments.
    2. Write the main doc.
    3. Write `segmentChunks` (400 segments per doc) in a `WriteBatch` (≤ 500 operations per batch).
    4. Delete stale chunk docs with an index ≥ the new count.
  - `transcript/delete`: delete the segmentChunks docs, the attachment docs and the main doc. Delete the Supabase images listed in `extra`.
  - `folder` / `preset`: plain doc set or delete.
  - `attachment/upsert`: upload to Supabase first if `upload_state = pending` (§7.6). Then write the doc and set `uploaded`. On delete: remove the storage object and the doc.
  - `profile`: update `users/{uid}`.
  - Await each write with a 20 s timeout: Firestore futures only complete on server acknowledgement, so offline they hang.
  - Success → delete the outbox row.
  - Failure → increment `attempts`, set `last_error` and `next_attempt_at = now + min(2^attempts × 5 s, 10 min)`.
  - `permission-denied` → surface it in the sync sheet.
- **Pull:** after login, listen to the snapshots of `transcripts`, `folders` and `presets`. Skip any snapshot where `metadata.hasPendingWrites` is set.
  - added / modified: apply only if the local row is missing or `remote.updatedAt > local.updatedAt`, **and** there's no pending outbox op for that entity. For a transcript, fetch its `segmentChunks` when the local copy is missing or older. A pulled transcript has `audio_path = NULL`, and the detail screen shows "Audio isn't on this device".
  - removed: delete the local row unless there's a pending outbox upsert for it.
  - The same mechanism restores everything after a reinstall or on a second phone.
- **Conflicts:** last write wins on `updatedAt`. Document this in the README.
- **`syncStatusProvider`** → one of `synced`, `syncing`, `pending(n)`, `offline`, `error(n)`. The **SyncBadge** in every main AppBar shows a cloud icon (check / spinner / count / slashed). Tapping it opens a sheet with the pending items, the last errors, and a **Sync now** button.

### 7.5 `AuthService` (Feature 1)
- **Email/Password:**
  - `register(name, email, password)`: create the user → set the display name → create the `users/{uid}` doc → seed the default prompt presets (§9) → SnackBar "Account created".
  - `signIn(email, password, rememberMe)`. `sendPasswordReset(email)`.
- **Sign in with Google** (`google_sign_in`, check current pub.dev README for v7+ initialization):
  - `signInWithGoogle()`: trigger the Google account picker → obtain `idToken` (and `accessToken` if required by the package version) → `FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(...))`.
  - Check if `users/{uid}` exists in Firestore (`additionalUserInfo?.isNewUser == true` or doc missing). If new: create `users/{uid}` with `displayName`, `email`, and `photoUrl` from the Google account, and seed the default prompt presets (§9).
  - Set `remember_me = true` (or respect the checkbox on the login screen).
  - If the user cancels the Google sheet, return quietly without showing an error SnackBar.
- **`signOut()`:** if a job is running, confirm "Transcription in progress will stop". Then stop the sync listeners, the worker and the foreground service, close the DB, sign out of `GoogleSignIn` (if signed in with Google, so the account chooser shows next time), and sign out of `FirebaseAuth`.
- **Remember me** (Firebase always persists sessions on Android, so this is done explicitly):
  - Save the prefs `remember_me` and `remembered_email`.
  - At splash: if a user is signed in and `remember_me == false`, sign out and go to login.
  - Pre-fill the email when it's set.
- **Session:** `authStateChanges()` drives a **`StreamBuilder`** in the splash/auth gate (graders look for this) **and** go_router's `refreshListenable`.
- **Re-authentication & Delete account:**
  - Check `user.providerData`. If signed in via `google.com`, re-authenticate with `user.reauthenticateWithProvider(GoogleAuthProvider())` or a fresh Google credential; if `password`, show the password dialog and call `reauthenticateWithCredential(EmailAuthProvider.credential(...))`.
  - Delete account (optional extra): re-authenticate → delete all Firestore data (iterate the subcollections) → delete the Supabase objects under `<uid>/` → delete the local DB and media → `user.delete()`.
- **`utils/error_mapper.dart`** maps codes to friendly text:
  - Firebase Auth: `invalid-credential` (new Firebase projects return this instead of `user-not-found` / `wrong-password` because email enumeration protection is on), `user-not-found`, `wrong-password`, `email-already-in-use`, `account-exists-with-different-credential`, `weak-password`, `invalid-email`, `user-disabled`, `too-many-requests`, `network-request-failed`, `requires-recent-login`, `operation-not-allowed`
  - Google Sign-In: network error, sign-in failed/misconfigured (`ApiException: 10` → friendly message + log SHA-1 hint), user cancelled (ignore)
  - Firestore: `permission-denied`, `unavailable`
  - Unknown → "Something went wrong. Please try again."

### 7.6 `ImageService` + `StorageService` (Feature 5)
- Pick: `image_picker` with camera (`pickImage(source: camera)`) or gallery (`pickMultiImage`, limit 10).
- After picking, show the **preview screen**: a grid of the chosen images, each removable, each with an optional caption (≤ 200 characters) → Save.
- Compress with `flutter_image_compress`: JPEG, longest edge 1600 px, quality 80. Save to `<docs>/users/<uid>/attachments/<aid>.jpg` and insert the row with `pending`.
- Upload (from the sync push): `supabase.storage.from('attachments').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: 'image/jpeg'))` → `getPublicUrl(path)` → save `download_url` → write the Firestore doc → `uploaded`. Keep the local file as an offline cache.
- Display:
  - `CachedNetworkImage` with a shimmer/placeholder and an error icon. Thumbnails use `memCacheWidth`.
  - Pending items show the local file with a small upload-pending overlay.
  - Failed items show a retry icon.
- Full-screen viewer: `PhotoViewGallery` with swipe, caption, share and delete (confirm dialog).
- Avatar: same pipeline (512 px). Update the Firebase user `photoURL` and the `users/{uid}` doc, and delete the previous avatar object.
- Permissions: the camera permission comes through `permission_handler`, with a rationale and "Open settings" if permanently denied. The Android 13+ photo picker needs **no** storage permission. Declare `READ_EXTERNAL_STORAGE` with `maxSdkVersion="32"` for older devices, and explain this in the README (the guideline mentions storage permissions).

### 7.7 `RecorderService`
- `record` package `AudioRecorder`. Config: AAC-LC, mono, 16 kHz, 48 kbps → `<docs>/users/<uid>/recordings/<uuid>.m4a`.
- Pause / resume / stop; amplitude stream every 100 ms → waveform bars.
- While recording, run a foreground service with type `microphone` (permission `FOREGROUND_SERVICE_MICROPHONE`; on Android 14+ it must be started while the app is in the foreground) so long lectures survive a locked screen.
- `RECORD_AUDIO` permission flow: rationale → request → if denied permanently, dialog with "Open settings".
- Stop → New Transcription form pre-filled: title "Recording · 16 Dec 2026, 14:05", `sourceType = recording`.

### 7.8 `NotificationService` (Advanced: push notifications)
- `flutter_local_notifications` channels:
  - `transcription_status` (high importance): ready / failed
  - `job_progress` (low importance): used by the foreground service
- Request `POST_NOTIFICATIONS` (Android 13+) the first time a job starts.
- Payload `transcript:<id>`. Tapping it → `router.push('/transcript/<id>')`. Also handle launches from a notification at splash (`getNotificationAppLaunchDetails`).
- **FCM:**
  - Request permission, `getToken()` → `arrayUnion` into `users/{uid}.fcmTokens`, and handle `onTokenRefresh`.
  - `onMessage` (foreground) → show it as a local notification.
  - `onMessageOpenedApp` / `getInitialMessage` → navigate if `data.route` is present.
  - Demo it with Firebase Console → Messaging → "Send test message" to the token. The About screen has a debug-only "Copy FCM token" button.
- Settings toggle "Notifications": when off, suppress local notifications and remove this device's token from Firestore. When on, re-add it.

### 7.9 `ExportService` (Advanced: sharing / export)
- **TXT:** a header (title, date, duration), then one line per segment, with `[hh:mm:ss] ` prefixes when "include timestamps" is on.
- **Markdown:** `# Title`, a metadata bullet list, then `## Transcript` with lines like `**[00:12:34]** text`.
- **SRT:**
  ```
  1
  00:00:00,000 --> 00:00:04,200
  text
  ```
  Wrap lines at 42 characters, max 2 lines per cue. Split longer segments into several cues, dividing the time in proportion to word count.
- **VTT:** a `WEBVTT` header, `.` instead of `,` for milliseconds, otherwise the same as SRT.
- **PDF** (`pdf` package): `MultiPage` with a title, metadata and timestamped paragraphs. Bundle `NotoSans` and `NotoNaskhArabic` fonts as assets, with the Arabic one as a font fallback for Urdu. If Urdu shaping isn't right, list it under Known Issues.
- Files are written to `<temp>/<sanitised-title>.<ext>` → shared with `share_plus` (check its current API; it changed in v11+). There's also "Copy all" to the clipboard.
- **Send to AI** (`send_to_ai_sheet.dart`):
  - The sheet shows a preset radio list, an "Include timestamps" switch, and an estimated size ("≈ 12,400 words").
  - Text = `<preset body>\n\n---\nTranscript of "<title>" (<duration>):\n\n<transcript>`.
  - If it's longer than `send_to_ai_max_chars` (setting, default 100,000), split it on segment boundaries into N parts:
    - parts 1..N-1 start with `"Part i/N of a transcript. Reply only 'OK' until you receive the final part."`
    - the last part contains the remaining text plus the preset instruction
  - Actions per part: **Share to app…** (`share_plus` text share; the user picks ChatGPT / Gemini / Claude / …) and **Copy**.

### 7.10 Share intake
- Add `AndroidManifest` intent filters on `MainActivity`: `ACTION_SEND` with `audio/*` and `video/*`. Set `launchMode="singleTask"`.
- On a cold start or a share while running, get the file path → `/new?path=…&source=shared`.
- If the user isn't signed in, keep the pending share in memory and open it after login.

### 7.11 `SettingsService` (Feature 8)
| Key (shared_preferences) | Type / default | UI |
|---|---|---|
| `theme_mode` | `system` \| `light` \| `dark` = system | segmented control |
| `transcript_font_scale` | double 0.85–1.5 = 1.0 | slider with live preview line |
| `default_language` | `auto` \| `en` \| `ur` = auto | select |
| `default_vocab_hint` | string ≤ 500 = "" | textarea |
| `show_timestamps` | bool = true | switch |
| `auto_scroll_transcript` | bool = true | switch |
| `keep_original_video` | bool = false | switch |
| `notifications_enabled` | bool = true | switch |
| `send_to_ai_max_chars` | int = 100000 (min 5000) | select: 20k / 50k / 100k / 200k |
| `remember_me`, `remembered_email` | bool, string | login screen |
| `presets_seeded_<uid>` | bool | internal |

The Groq key override lives in `flutter_secure_storage` (`groq_api_key`). The settings field is masked, with **Test** (GET /models) and **Reset to built-in** buttons.

`SettingsNotifier` loads synchronously from the injected prefs, so settings are ready at the first frame. Every setter persists and updates state immediately, so the theme and font changes apply live.

---

## 8. UI specification

### 8.1 Theme & kit
- **shadcn_ui + Material:** follow the README section about using shadcn_ui together with Material (`ShadApp.custom` / `ShadApp.router` with a `MaterialApp.router` inside, or whatever the current README prescribes). Material provides `Scaffold`, `AppBar`, `NavigationBar`, `SnackBar`, `showDatePicker`/`showDateRangePicker` and `RefreshIndicator`. shadcn provides cards, buttons, inputs and form fields, select, switch, checkbox, tabs, badges, sheets, dialogs, progress bars, tooltips and the Lucide icons.
- Colours: a neutral `zinc` base + one accent (e.g. `violet`), in light and dark `ShadThemeData`. Derive the Material `ThemeData` from the same colours so AppBar, SnackBar and NavigationBar match.
- Spacing constants: 4 / 8 / 12 / 16 / 24 / 32. Radius from the shad theme. The typography is shadcn's default font.
- Breakpoints (`utils/breakpoints.dart`): compact < 600, medium 600–840, expanded ≥ 840.
- **AppBar on every screen** except splash. All main tabs use `AppScaffold` (an AppBar with the SyncBadge).
- Never let the UI overflow. Test at 360×640, in landscape, and with the system font at 1.3×.

### 8.2 Navigation (go_router)
```
/splash
/login   /register   /forgot-password
StatefulShellRoute.indexedStack  (NavigationBar: Home · Library · Record · Settings)
  /home   /library   /record   /settings
/new?path=&source=                      (full-screen, pushed over the shell)
/transcript/:id?t=<ms>                  (optional start position, used by search hits)
/transcript/:id/photos/preview
/transcript/:id/photos/:attachmentId    (viewer)
/folders   /presets   /presets/new   /presets/:id
/stats
/settings/profile   /settings/about   /settings/privacy
```
- Redirects:
  - auth unknown → `/splash`
  - signed out and not on an auth route → `/login`
  - signed in and on an auth route → `/home`
- Page transitions: the default Material transitions (smooth).
- Back handling:
  - `PopScope` on New Transcription (confirm discarding a dirty form) and on Recorder (confirm stopping and discarding the recording)
  - in the shell, Back on a non-Home tab goes to Home first, then exits

### 8.3 Screens (one screenshot each for the deliverables)
1. **Splash**
   - Native splash (`flutter_native_splash`), then a Dart splash with the logo and name for at least 800 ms.
   - Its `StreamBuilder<User?>` on `authStateChanges()` plus the remember-me check decide the route.
2. **Login** (AppBar "Sign in")
   - Email and password fields (with a show/hide toggle), a "Remember me" checkbox, a Sign in button (spinner, disabled while loading), an `"or"` divider with a **"Continue with Google"** button, and links to "Forgot password?" and "Create account".
   - Field errors appear inline; Firebase/Google errors appear as a SnackBar with friendly text.
3. **Register** (AppBar "Create account")
   - Name (2–50, letters/spaces/.'-), email, password (≥ 8 characters, ≥ 1 letter and 1 digit; live strength meter weak/ok/strong), confirm password (must match), an "I agree to the Privacy policy" checkbox (links to that page), and a **"Continue with Google"** button.
   - Loading state, then a success SnackBar → home.
4. **Forgot password**
   - Email field → Send → a success card "Reset link sent to <email>". Resend is disabled for 60 s with a countdown.
   - Errors (invalid email, no network) are shown.
5. **Home**
   - AppBar: "Scribe", the SyncBadge, and the avatar (→ profile).
   - Greeting.
   - **New transcription** card: buttons "Choose file" and "Record".
   - **In progress** list: `JobProgressCard`s with live progress, stage and Cancel.
   - **Recent** (5): `TranscriptCard`s, with "See all" → Library.
   - **This week** strip: minutes transcribed and count, with a sparkline (tap → `/stats`).
   - Empty state for new users with 3 tips (long files are fine, vocabulary hints, Send to AI).
   - Lists are fed by a `StreamBuilder` on drift watch streams.
6. **Library**
   - AppBar: title, search action (it expands into a `SearchField`: live, 250 ms debounce, clear ×), a sort menu, and the SyncBadge.
   - **FilterBar** (horizontal chips): Folder ▾ (multi-select + "Manage folders"), Tags ▾ (multi-select), Type ▾ (audio / video / recording / shared), Status ▾ (done / in progress / failed), ★ Favorites (toggle), Date ▾ (`showDateRangePicker`).
   - Active chips are highlighted. A "Filters · 3" count badge and **Clear all** appear when any filter is set.
   - **Sort:** newest, oldest, A–Z, Z–A, longest, shortest.
   - List: `TranscriptCard` (title, folder badge in folder colour, date, duration, status badge or mini progress, 2-line preview, favourite star toggle).
     - Swipe to delete (confirm dialog; this also removes the media files, attachments and cloud copy).
     - Long-press menu: Rename, Move to folder, Edit tags, Favourite, Export, Delete.
   - **When the search text is non-empty**, results are grouped per transcript: the title (title matches first), then up to 3 matching lines with highlighted terms and a timestamp chip. Tapping a line → `/transcript/:id?t=<startMs>`, which seeks and scrolls there.
   - Empty states: "No transcripts yet" (CTA), and "No results" (with a Clear filters button).
   - Expanded width → `GridView` with 2 columns. Pull to refresh = Sync now.
   - **Search + filters + sort all combine** (see §8.4 for the query).
7. **Folders** (`/folders`): list → create / rename via dialog (name, colour picker of 8 swatches, vocabulary hint, default language). Delete asks to confirm ("N transcripts will move to No folder").
8. **New transcription** (AppBar "New transcription", close ×)
   - If no file was passed in: source buttons "Choose audio/video file" (`file_picker`, custom extensions: mp3, m4a, aac, wav, ogg, opus, flac, amr, 3gp, mp4, mov, mkv, webm) and "Record now".
   - File card: name, size, duration (probed asynchronously), audio/video icon.
   - Form:
     - Title: required, 1–120, defaults to the filename without its extension
     - Folder: select + "New folder…"
     - Language: Auto / English / Urdu, defaulting to the folder's default, then the setting
     - Vocabulary hints: ≤ 500, with the helper text "Names, jargon, acronyms, e.g. Dijkstra, eigenvalue, Prof. Haider". Pre-filled from the folder, then the default.
     - Tags: chip input, ≤ 10 tags, each 1–24 characters matching `^[\p{L}\p{N} _-]+$`
     - Keep original video: switch, only shown for video files
   - Info line: "≈ 60 min of audio · uses ~12% of today's free Groq quota". Groq's free quota is about 8 hours of audio per day; keep that in a constant.
   - Validation: more than 2 GB → reject. More than 8 h → warning dialog. Offline → allowed, with the note "Will start when you're back online".
   - **Start** → an "Importing…" dialog with progress → replace the route with `/transcript/:id`.
9. **Transcript detail**
   - AppBar: the title (tap → rename dialog), ★ favourite, ✨ Send to AI, and an overflow menu (Export ▸ TXT / Markdown / SRT / VTT / PDF, Copy all, Move to folder, Edit tags, Delete).
   - **While not done:** a progress view.
     - A stage stepper: Import ✓ → Prepare audio → Transcribe (part i / n) → Done.
     - A progress bar and the status message. `rateLimited` shows its resume time; `waitingForNetwork` shows an offline note.
     - Buttons: Cancel; Retry (when failed or cancelled).
     - Error card with an action (e.g. invalid key → "Open settings").
   - **When done:** `ShadTabs` with **Transcript · Photos · Info**.
     - **Transcript tab**
       - A find-in-transcript bar: highlights matches, shows "3 / 12", and has prev/next buttons.
       - `ListView.builder` of `SegmentTile`s: a timestamp chip (if enabled) and the text, scaled by the font setting.
       - During playback the active segment is highlighted and auto-scrolled into view (toggleable). Find the active segment by binary search on `start_ms`.
       - Tap → seek and play. Long-press menu: Edit text (dialog; required, ≤ 2000 characters; saving sets `edited`, updates `full_text`, bumps `updated_at` and enqueues an upsert), Copy line with timestamp, Copy from here to end, Share line.
       - **Player:**
         - video with the original kept → a `video_player` area at the top that can be collapsed
         - otherwise → a `PlayerBar` pinned at the bottom (`just_audio`): play/pause, −10 s / +10 s, a seek slider with the elapsed and total time, and speed 0.75 / 1 / 1.25 / 1.5 / 2
         - no local media → a banner "Audio isn't on this device", and the transcript is still readable
         - `?t=` → seek there on open
     - **Photos tab:** an `ImageGrid` (3 columns, landscape 5) plus an add button → sheet: Camera / Gallery → preview screen → save. Tap → viewer. Empty state: "Add photos of slides or the whiteboard".
     - **Info tab:** source file name, size, duration, requested and detected language, words, created and updated dates, sync state; folder and tags editors; storage: "Delete original video (frees 412 MB)".
   - **Landscape / expanded:** two panes. On the left, the video or player and the Info summary; on the right, the transcript.
10. **Send to AI sheet** (§7.9).
11. **Record** (tab)
    - Big `hh:mm:ss` timer, live waveform, record / pause / resume / stop, and discard (confirm).
    - The permission-denied state has a button that opens settings.
12. **Insights / Stats** (`/stats`, `fl_chart`)
    - KPI tiles: total hours transcribed, transcripts, words, average length.
    - Bar chart: minutes per day, with a 7 / 30-day toggle.
    - Pie chart: minutes per folder.
    - Line chart: cumulative words over time.
    - Touch tooltips everywhere. Data comes from `stats_dao` aggregate queries.
13. **Settings** (tab)
    - Profile card → Edit profile.
    - **Appearance:** theme, transcript text size.
    - **Transcription:** default language, default vocabulary hints, keep original video, Groq API key (masked, Test, Reset).
    - **Send to AI:** manage prompt presets, max characters per message.
    - **Notifications:** toggle.
    - **Storage:** media used (sum of file sizes), "Clear temporary files", "Disable battery optimisation".
    - **About:** About Scribe, Privacy policy, app version.
    - **Account:** Log out (confirm), Delete account (destructive; re-authenticate).
14. **Edit profile**
    - `AvatarPicker` (camera / gallery → compress → upload), name (2–50).
    - Email change (only shown for Email/Password accounts; disabled/hidden for Google accounts) → re-auth dialog → `verifyBeforeUpdateEmail(newEmail)` → the message "Verification link sent to <new email>; your email changes after you confirm".
    - Save button with loading state; success SnackBar.
15. **Prompt presets:** `ReorderableListView`, plus a FAB to add. The edit form has a name (1–40, unique) and a body (10–4000, multiline, with a character counter). Delete asks to confirm. There's also **Restore defaults**.
16. **About:** logo, name, version + build number (`package_info_plus`), a description, credits (Groq / Whisper, Firebase, Supabase, FFmpeg, packages), and an Open-source licences button (`showLicensePage`).
17. **Privacy policy:** static text.
    - Media files stay on the device.
    - Audio is sent to Groq only for transcription.
    - Transcripts and metadata sync to Firebase Firestore.
    - Photos are stored in Supabase Storage at public, unguessable URLs.
    - Deleting your account deletes everything.

### 8.4 Library query (search + filter + sort)
`LibraryQuery { String text; Set<String> folderIds; bool includeNoFolder; Set<String> tags; Set<SourceType> types; Set<StatusGroup> statuses; bool favoritesOnly; DateTimeRange? range; SortOption sort; }`
- `activeFilterCount` counts the non-default fields (not text or sort).
- Without text: one drift query over `transcripts` with `WHERE` clauses for each filter (tags via `EXISTS (SELECT 1 FROM json_each(tags) WHERE value IN (...))`) plus `ORDER BY`. Exposed as `watch()`.
- With text:
  - Sanitise the input in `utils/fts_query.dart`: split on whitespace, strip `"`, and turn each token into `"token"*`, joined with spaces (AND).
  - Query:
    ```sql
    SELECT s.transcript_id, s.id, s.start_ms, highlight(segments_fts, 0, '[[', ']]') AS hl, bm25(segments_fts) AS rank
    FROM segments_fts JOIN segments s ON s.id = segments_fts.rowid
    WHERE segments_fts MATCH ?
    ```
    joined with the filtered transcripts, plus `title LIKE %text%` matches.
  - Group by transcript (title matches first, then the best rank), and keep up to 3 lines per transcript.
  - The `[[ ]]` markers are rendered as highlighted spans.

---

## 9. Default prompt presets (seeded on registration / first Google sign-in, and by "Restore defaults")
1. **Summary**: "Summarise the following transcript. Start with a 3-sentence overview, then list the key points as bullets. Keep names, numbers and technical terms exactly as written."
2. **Study notes**: "Turn this transcript into well-structured study notes: headings, bullet points, definitions of key terms, and any formulas or worked examples mentioned. Fix obvious transcription errors."
3. **Flashcards**: "Create 15–25 question/answer flashcards covering the most important facts and concepts in this transcript. Format each as 'Q: …' then 'A: …'."
4. **Action items**: "From this meeting transcript, list all decisions made, action items (with owner and deadline if mentioned), and open questions."
5. **Explain simply**: "Explain the content of this transcript in simple language for someone new to the topic. Use short paragraphs and concrete examples."
6. **Clean transcript**: "Rewrite this transcript as clean, readable paragraphs: remove filler words and false starts and fix punctuation, but do not summarise or drop any content."

---

## 10. Validation rules (`utils/validators.dart`)
| Field | Rule |
|---|---|
| Email | required, trimmed, regex `^[^\s@]+@[^\s@]+\.[^\s@]{2,}$` |
| Password (register) | required, 8–64, ≥ 1 letter, ≥ 1 digit |
| Confirm password | equals password |
| Name | required, 2–50, `^[\p{L} .'-]+$` (unicode) |
| Title | required, trimmed 1–120 |
| Folder name | required, 1–40, unique (case-insensitive) |
| Vocabulary hint | ≤ 500 |
| Tag | 1–24, `^[\p{L}\p{N} _-]+$`, ≤ 10 per transcript, no duplicates |
| Segment text edit | required, ≤ 2000 |
| Preset name / body | 1–40 unique / 10–4000 |
| Caption | ≤ 200 |
| Groq key | starts with `gsk_`, length ≥ 20 |

---

## 11. Error & message matrix (Feature 7)
| Situation | User sees | Where |
|---|---|---|
| Offline (any screen) | `OfflineBanner` "You're offline. Changes will sync later." | under the AppBar |
| Auth error | mapped text (§7.5) | SnackBar |
| Sign-in while offline | "No internet connection." + Retry | SnackBar action |
| Groq 401 | "Your Groq API key was rejected." [Open settings] | Dialog + job error card |
| Groq 429 | "Free quota reached, resuming at 14:32" | job status (not an error) |
| Groq 5xx after retries | "The transcription service is having problems. Try again later." [Retry] | job error card |
| Timeout | "The request timed out." [Retry] | job error card |
| No audio track / ffmpeg failure | "Couldn't read audio from this file. The format may be unsupported." | job error card (ffmpeg log goes to logger) |
| Disk full (`FileSystemException`, ENOSPC) | "Not enough storage space on your phone." | Dialog |
| Firestore permission-denied | "You don't have permission to do that. Try signing out and in again." | sync sheet + SnackBar |
| Image upload failed | retry icon on the thumbnail + "Upload failed. Tap to retry." | inline |
| Delete anything | "Delete '<title>'? This can't be undone." | confirm dialog |
| Success actions | "Saved", "Exported", "Copied", "Account created", "Reset link sent" | SnackBar |

Every service method that does I/O is wrapped in try/catch, converts errors into `AppException`, and logs the original error and stack trace. The UI never shows raw exception text. `logger` keeps a ring buffer of the last 300 lines. About → tap the version 5 times → "Debug log" viewer with Copy, which helps with the bug report.

---

## 12. Android config checklist
- `minSdk 24` (ffmpeg kit); compile and target SDK per the Flutter defaults (raise them if a plugin demands it). Application ID `com.scribe.app` (or the user's choice).
- Manifest permissions: `INTERNET`, `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `FOREGROUND_SERVICE_MICROPHONE`, `WAKE_LOCK`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, and `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`).
- The foreground-service declarations, the receivers for `flutter_local_notifications`, and the share intent filters (§7.10).
- If the release build crashes inside ffmpeg or other plugins, add the R8 keep rules from their READMEs.
- Signing:
  - Create the keystore on D: with `D:\bredbord-build\jdk-21\bin\keytool -genkey -v -keystore D:\dev\keys\scribe.jks -keyalg RSA -keysize 2048 -validity 10000 -alias scribe`.
  - Keep the passwords in `android/key.properties` (gitignored).
  - Ask the user to choose the keystore passwords. Don't invent them.
  - Print the release SHA-1 (`keytool -list -v -keystore D:\dev\keys\scribe.jks -alias scribe`) and ask the user to add it to Firebase Console so Google Sign-In works in the release APK too.
- App icon (`flutter_launcher_icons`) and native splash (`flutter_native_splash`).
- Release build: `flutter build apk --release --split-per-abi --dart-define-from-file=dart_defines.json`. Submit `app-arm64-v8a-release.apk`, renamed to `Scribe_v1.0.apk`; ffmpeg makes the universal APK large.

---

## 13. Rubric → implementation map
| Rubric (points) | Where it's satisfied |
|---|---|
| Auth (10) | §7.5, screens 1–4: Email/Password + Google Sign-In, validation, confirm field, loading, remember me, reset, StreamBuilder session, logout, all error codes |
| DB & CRUD (15) | drift (local, §6.2) + Firestore (§6.3) + outbox sync (§7.4). CRUD on transcripts, folders, presets, attachments. Confirm-delete with cascade. Sync badge. Works offline |
| API (10) | Groq: GET /models + POST transcription. Typed JSON models, nested parsing, timeouts, 4xx/5xx/429 handling, retry, loading states (§7.1) |
| UI/UX (15) | 17 screens, bottom nav, shadcn + Material theme, light/dark, landscape two-pane, no overflow, cards/forms/dialogs/SnackBars/loaders (§8) |
| Media (10) | camera + gallery (multi), preview before save, compression, cloud upload (Supabase), URLs in Firestore, cached thumbnails, full-screen viewer, delete (§7.6) |
| Search & filter (8) | real-time FTS search, 6 filters, 6 sorts, combined, active chips + count + clear (§8.4) |
| Errors (8) | validators (§10), matrix (§11), global handlers |
| Settings & profile (8) | profile with avatar, name and email; 8+ settings persisted and applied live; about, privacy, version, logout, delete account (§7.11) |
| Advanced (10) | **Audio/Video** (record + synced playback), **Push notifications** (local + FCM), **Social sharing/export**, **Data visualization**, **Offline mode** |
| Code quality (6) | §0 item 5, §5 structure, Riverpod, constants, logger |
| Docs (5) | README, all 10 sections (§15) |
| Testing (3) | §16 |
| Presentation (2) | §15 |

---

## 14. Phases & acceptance criteria

**Phase 0: Setup** (§2, §3). Done when the counter app runs on the phone and the accounts, SHA-1, and keys exist.

**Phase 1: Core spike** (inside the real structure; no throwaway code)
- Build `MediaProcessingService`, `GroqService`, the hallucination filter, and a temporary debug screen: pick file → compress → split → transcribe → list of segments with timestamps.
- Test with:
  - a 5-min mp3
  - a 60–90-min lecture mp4
  - a WhatsApp `.opus` voice note
  - a clip with some Urdu, in Auto and in English mode
- Write `docs/spike_notes.md`: compression time for 1 h of video on the phone, total time, chunk-boundary quality, opus vs aac, and what Urdu does in each mode.
- ✅ A 1 h+ video is transcribed end to end on the phone. Timestamps stay correct across chunk boundaries (spot-check 3 points against the audio).

**Phase 2: App skeleton & auth**
- Theme (light/dark), router + shell, splash, login (Email/Password + Google), register, forgot password, remember me, settings persistence (theme/font live), `AppScaffold`, error mapper, logger, validators + unit tests.
- ✅ All Auth success criteria hold (both Email/Password and Sign in with Google work). The theme switch persists across a restart.

**Phase 3: Data layer & sync**
- drift schema + DAOs + repositories, per-user DB, Firestore rules deployed, the outbox push, the pull listeners, the SyncBadge + sheet, offline banner, folders CRUD, presets CRUD + seeding.
- ✅ In airplane mode, create / rename / delete folders and presets. Reconnect → Firestore matches.
- ✅ Uninstall/reinstall (or a second device) → the data is restored.
- ✅ No data loss when the app is killed mid-sync.

**Phase 4: Transcription pipeline**
- `TranscriptionJobService` with all states, New Transcription screen, importing, progress UI, cancel/retry, resume after the app is killed, the foreground service, local notifications, waiting for network, 429 handling, the API key override + Test.
- ✅ Start a 1 h job, lock the phone → it finishes with a notification.
- ✅ Kill the app mid-job → on relaunch it resumes from the last chunk.
- ✅ Airplane mode mid-job → it waits, then continues.

**Phase 5: Transcript detail**
- Tabs, synced player (audio and video), find-in-transcript, segment edit, all exports, Send to AI with presets and splitting, Photos (pick, preview, compress, Supabase upload, viewer, delete), Info tab, two-pane landscape.
- ✅ Exported SRT loads correctly in VLC alongside the video. Send to AI opens ChatGPT/Gemini with the right text.
- ✅ Photos upload, show after a reinstall, and delete from Supabase and Firestore. The §6.4 policy checks pass.

**Phase 6: Library, Home, Insights**
- FTS search with highlighting and jump-to-timestamp, all filters and sorts combined, chips/count/clear, empty states, grid on wide screens, Home sections, the Stats screen.
- ✅ Search finds a word spoken in minute 47 and opens the player there. Every filter works combined with the others and with search.

**Phase 7: Recorder, share intake, profile, FCM**
- ✅ A 30-min recording with the screen locked survives. Sharing a WhatsApp voice note into Scribe opens the form. The avatar uploads and shows everywhere. An FCM test message from the console arrives (foreground and background), and tapping it navigates.

**Phase 8: Polish**
- Silence-aware chunking, landscape and small-screen checks, text scale 1.3, accessibility labels on icon buttons, loading/empty/error states everywhere, app icon and splash, constants sweep, remove debug code, `flutter analyze` with zero issues, the Groq quota hint.
- ✅ No overflow warnings in debug runs across all screens in both orientations.

**Phase 9: Deliverables** (§15, §16)

---

## 15. Deliverables (from the guidelines §6)
- **README.md**, in this order:
  1. App name & description
  2. Features list with ✅
  3. Installation (install the APK; allow unknown sources)
  4. How to run: Flutter setup, `dart_defines.json`, `flutter run --dart-define-from-file=dart_defines.json`
  5. Dependencies table with purposes
  6. Screenshots (embed ≥ 7)
  7. Firebase setup: project, Email + Google auth (SHA-1), Firestore, `flutterfire configure`, deploy rules, **why there's no Firebase Storage + Supabase setup incl. the SQL**
  8. Known issues / limitations
  9. Future enhancements
  10. Credits & references
- **Screenshots** `docs/screenshots/` (≥ 7, ideally 10): splash, login, home (with a job in progress), library with filters and search hits, new transcription, transcript detail (portrait), detail (landscape), photos/viewer, insights, settings. Capture with `adb exec-out screencap -p > docs/screenshots/xx.png` (in PowerShell use `cmd /c "adb exec-out screencap -p > file.png"` to avoid encoding corruption).
- **Database schema:** `docs/firestore_schema.json` + `docs/schema.md` (Mermaid ER diagram of the Firestore collections and the drift tables).
- **Test report:** `docs/TEST_REPORT.md` (§16).
- **APK:** `Scribe_v1.0.apk` (§12).
- **Demo video** (2–5 min), script:
  1. Sign up / log in (show Email/Password or Sign in with Google)
  2. Pick a lecture video, start it, show progress, lock the phone, and get the notification
  3. Synced playback, tapping lines
  4. Search across the library and jump to a timestamp
  5. Filters and sort
  6. Send to AI → ChatGPT
  7. Export SRT
  8. Attach photos
  9. Offline edit → sync
  10. Insights
  11. Settings (dark mode, font)
  12. Record a voice note
- **Slides** (10–15): problem → solution/positioning → features → architecture diagram → pipeline (chunking) → data model and offline sync → tech stack → screens → challenges (Firebase Storage paywall, rate limits, large files) → testing → future work.
- **Known issues to list:**
  - the API key is embedded in the APK
  - the Groq free quota is about 8 h of audio per day
  - media stays on one device
  - accuracy drops when speakers switch between Urdu and English mid-sentence
  - no speaker labels
  - Android only
  - public image URLs
  - background processing can be killed by aggressive OEM battery savers
  - Urdu text in PDF export may not render perfectly
- **Future enhancements:** on-device Whisper offline mode, speaker diarisation, live transcription while recording, translation, iOS, a Cloud Functions proxy for the key, shared folders.

---

## 16. Testing
- **Unit tests** (`test/unit/`, `flutter_test` + `mocktail`, drift in-memory `NativeDatabase.memory()`):
  - validators
  - error mapper
  - Groq JSON parsing from fixtures (success, 401, 429 with and without `retry-after`, malformed)
  - retry-after parser
  - hallucination filter
  - chunk offset stitching
  - SRT/VTT formatting (including > 1 h, cue splitting)
  - Send-to-AI splitter
  - FTS query sanitiser
  - outbox coalescing
  - `LibraryQuery.activeFilterCount`
- **Widget tests** (`test/widget/`): login validation messages, register password mismatch, library empty state, filter count badge, `SegmentTile` highlight.
- **Manual test report** `docs/TEST_REPORT.md`: a table with ID, Area, Steps, Expected, Actual, Pass/Fail and Notes, with **at least one row per success criterion** in the guidelines (Features 1–8 + the advanced ones), plus the phase acceptance checks above. Add a **Bug log** section (ID, description, severity, status/fix commit) and a list of the devices and Android versions tested.