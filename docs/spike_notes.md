# Phase 1 spike notes

Device: Samsung SM-A042F (Galaxy A04e, Android 14), debug build, Wi-Fi.
Pipeline: ffprobe -> ffmpeg (mono 16 kHz Opus 24k) -> split (600 s chunks) -> Groq `whisper-large-v3-turbo` (verbose_json, segment timestamps).

## Results

| Input | Length | Compress | Chunks | Transcribe | Total |
|---|---|---|---|---|---|
| English lecture video (mp4, 28 MB) | 6:34 | 6 s -> 1.2 MB | 1 | 2 s (77 segments) | 9 s |
| Urdu sermon audio (mp3, 21.6 MB) | 15:00 | 11 s -> 2.9 MB | 2 (offsets 0:00, 10:00) | 3 s + 1 s | 18 s |
| Urdu/Hindi tutorial video (mp4, 20 MB) | 5:47 | 5 s -> 1.1 MB | 1 | 2-3 s | 8 s |

- Compression is roughly 1 s of work per 60-80 s of media on this phone, so 1 h of video extrapolates to about 1 minute. The A04e was not a bottleneck.
- libopus is available in `ffmpeg_kit_flutter_new_audio`; no AAC fallback was needed.
- Output is ~11-12 MB per hour as the plan predicted (1.2 MB for 6.5 min).
- The Groq key works; `GET /models` lists the Whisper model.

## Language behaviour (5:47 Hinglish/Urdu tutorial)

- **Auto:** detected as *Hindi*, output in Devanagari script (95 segments). Not what an Urdu user wants.
- **ur:** output in Urdu (Nastaliq) script, detected "Urdu" (115-121 segments; varies a little run to run). English technical terms ("3ds max", "interface") appear in Latin letters inside the RTL text.
- **en:** Whisper *translates* to English instead of transcribing (96 segments, clean sentences).
- On pure Urdu speech (the 15 min sermon) Auto correctly detected Urdu.
- Recommendation: UI should offer Auto / English / Urdu, and note that "English" on non-English audio gives a translation, and that Auto may choose Hindi for Hinglish speech.

## Not yet verified (honest gaps)

- **No 1 h+ video was run.** The user asked for smaller files. The multi-chunk path was exercised once with a 15 min file (2 chunks). Offsets are accumulated from probed chunk durations; the exact boundary alignment at 10:00 has not been spot-checked against the audio yet.
- No WhatsApp `.opus` voice note was tested. (The intermediate file is Ogg/Opus, which Groq accepted.)
- Opus vs AAC comparison skipped since Opus works.
- Phase 1 acceptance (1 h+ video end to end) is therefore only partly met.

## Test media

Downloaded from archive.org (not committed): Darfur lecture podcast (English), "Introduction to 3ds Max" (Urdu/Hindi), "Fikr-e-Aakhirat" (Urdu mp3). Spike screen lists files pushed to `/sdcard/Android/data/com.scribe.scribe/files/` because the system picker did not index adb-pushed files.
