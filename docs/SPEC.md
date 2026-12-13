# Lucid Dreams Tracker — Product Spec

Status: Draft v0.1 · Last updated: 2026-12-13
Companion docs: [Technical blueprint](TECHNICAL_BLUEPRINT.md) · [Design system](DESIGN_SYSTEM.md)

---

## 1. Why this app exists

Lucid dreaming depends on dream recall. Recall is a trainable skill, and the most reliable way to train it is to record every dream, every morning, as soon as you wake up. The window is short: most dream content fades within minutes of waking.

Existing journaling apps make this harder than it needs to be. They open slowly, bury the "new entry" action, treat voice as an afterthought, and lock data in. This app's job is to remove every second of friction between waking up and capturing a dream, and then make the growing journal useful for spotting patterns that lead to lucidity.

### Product principles

1. **Capture first, organize later.** Recording a dream must take one tap from the home screen and zero required fields. Titles, tags and ratings are optional and can be added later.
2. **Built for a half-asleep user.** Large targets, dim screens, no surprises, no sign-in wall, no network dependency.
3. **Your dreams stay yours.** Everything is stored in local storage on the device: dreams, voice notes, attachments and settings. There is no cloud database, no server and no account. Export is always available in an open format, and that is the only way data leaves the phone.
4. **Recall is the metric.** The app measures and rewards the habit of recording (streaks, recall counts), not just lucidity.

### Target users

- **The aspiring lucid dreamer** who has read that a dream journal is step one and wants to start the habit.
- **The practising lucid dreamer** who already journals (often in Google Keep or another notes app) and wants a better tool without losing their history.
- **The dream-curious** who simply wants to remember and keep their dreams.

---

## 2. Scope by release

| Priority | Meaning |
|---|---|
| **P0** | Required for v1.0 (MVP). |
| **P1** | Strongly wanted; ship in v1.x. |
| **P2** | Later / exploratory. |

| Area | P0 (v1.0) | P1 (v1.x) | P2 |
|---|---|---|---|
| Capture | Voice note, text entry, voice + text in one dream | Sketch attachment, photo attachment, on-device transcription | Wake-up "morning capture" alarm flow |
| Journal | List, search, detail, edit, delete, favorites | Calendar view, tags filter, dream signs | Statistics dashboard |
| Import / export | Import: Google Keep (Takeout) JSON, Dreams JSON (app format), generic JSON, full backup ZIP. Export: Dreams JSON, full backup ZIP. Download any voice note as `.m4a` | Plain text / Markdown export | Other apps (Evernote ENEX, Day One) |
| Widget | Android + iOS home-screen widget with Record, Write, Journal | Streak shown on widget, lock-screen widget (iOS) | Control Center / Quick Settings tile |
| Habit | Daily reminder notification, streak | Reality-check reminders during the day | Insights ("you dream of water often") |
| Security | — | App lock (biometric / PIN) | Encrypted backup |

---

## 3. Core concepts and data rules

### 3.1 Dream entry

A **dream** is the core object. One dream belongs to one **night**.

| Field | Type | Required | Rules |
|---|---|---|---|
| id | UUID | yes | Generated on create, never changes. |
| dreamDate | date (no time) | yes | The *wake-up date* of the night the dream happened. Defaults to today's local date (a dream recorded at 06:40 on 14 March belongs to the night of 13→14 March and is stored as 14 March). Editable, for dreams written down later. Used for grouping, streaks and the calendar. |
| createdAt | timestamp | yes | Set on create. |
| updatedAt | timestamp | yes | Updated on any edit. |
| title | text, ≤ 120 chars | no | If empty, the UI shows the first line of the text, or "Voice dream · 6:42 AM" when there is only audio. |
| body | text, unlimited | no | Plain text with line breaks. Markdown is not rendered in v1. |
| recordings | list of Recording | no | 0..n voice notes, in order. |
| attachments | list of Attachment | no | P1: sketches and photos. |
| isLucid | bool | no (default false) | User marks a dream as lucid. |
| lucidity | 0–5 | no | Optional degree of lucidity / control. |
| vividness | 1–5 | no | Optional clarity of recall. |
| mood | enum | no | One of: very negative, negative, neutral, positive, very positive. |
| isNightmare | bool | no | |
| isRecurring | bool | no | |
| tags | list of text | no | Free tags, case-insensitive, trimmed, deduplicated. |
| dreamSigns | list of text | no | P1. Recurring elements the user wants to notice (e.g. "teeth falling out", "my old school"). Shown as a separate tag type. |
| isFavorite | bool | no | |
| source | enum | yes | `app`, `import_keep`, `import_json`, `import_backup`. |
| importRef | text | no | Original id/filename for imported items, used for duplicate detection. |

**Validation rule:** a dream must have at least one of: non-empty body, non-empty title, at least one recording, or at least one attachment. An entry with none of these is discarded silently on exit (never saved as an empty dream).

### 3.2 Recording (voice note)

| Field | Rules |
|---|---|
| id | UUID |
| filePath | Relative path inside the app's private storage (see technical blueprint). Never an absolute path, so backups stay portable. |
| durationMs | Set when recording stops. |
| sizeBytes | Set when recording stops. |
| createdAt | |
| transcript | P1, optional on-device transcription text. Editable. |

- **Format.** Voice notes are saved as small compressed audio files: AAC in an `.m4a` container, mono, 32 kHz, ~64 kbps (about 0.5 MB per minute). This is the "small MP3-like file" from the original brief. Phones can't encode true MP3 natively, and AAC is smaller at the same quality and plays everywhere. Export can offer MP3 later if needed (see technical blueprint §5.4).
- **Max length:** 15 minutes per recording. At 14:00 the UI warns; at 15:00 the recording stops and saves automatically.
- **Minimum length:** recordings shorter than 1 second are discarded (accidental taps).
- **Interruption** (phone call, other app takes audio focus, app killed): whatever was recorded so far is kept and saved. A recording is never lost because of an interruption.
- Recordings are **only** stored locally. They are never uploaded anywhere.

### 3.3 Attachment (P1)

- Types: `sketch` (drawn in-app, saved as PNG) and `photo` (from camera or gallery, re-encoded as JPEG ≤ 2048 px long edge).
- Same storage rules as recordings: relative paths, local only, included in full backups.

### 3.4 Streaks and recall

- A **recorded night** is any `dreamDate` that has at least one dream.
- **Current streak** = number of consecutive recorded nights ending today or yesterday. Missing both today and yesterday resets it to 0.
- **Longest streak** is stored and only ever increases.
- Imported dreams count toward history and longest streak, but **not** toward the current streak unless their date is today or yesterday (so an import can't fake a habit).
- **"No dream recalled" check-in (P1):** the user can log a night with no recall. It keeps the streak alive (the habit is checking in, not succeeding) and is tracked separately for stats.

### 3.5 Deletion

- Deleting a dream moves it to **Recently deleted** for 30 days, then it and its audio files are permanently removed.
- Deleting a single recording inside a dream asks for confirmation and is immediate (no trash), since the dream itself remains.
- "Delete all data" in settings requires typing `DELETE` and wipes the database and all media files.

---

## 4. Features

### 4.1 Quick capture (P0)

**Entry points:** home-screen widget, app launch, in-app floating mic button, notification action, app-icon long-press shortcut ("Record dream", "Write dream").

**Voice-first flow**

1. User taps **Record** (widget, shortcut or in-app).
2. App opens directly to the capture screen and **starts recording immediately** (no extra tap) if mic permission is already granted. If not, it asks for permission once, with a one-line explanation.
3. Screen shows: elapsed time, a live level meter, **Pause/Resume**, **Stop & save**, and a **Discard** action (with confirm).
4. On **Stop & save**, the dream is created with today's dreamDate and the recording attached. The user lands on the dream's edit screen with the keyboard **closed**, so they can optionally add text, a title, tags, or another recording.
5. Leaving the screen at any point saves automatically. There is no "Save" button to forget.

**Text-first flow**

1. User taps **Write** (widget, shortcut or in-app).
2. Capture screen opens with the cursor in the body field and the keyboard open.
3. A mic button in the toolbar adds a voice note to the same dream at any time.
4. Autosave every 2 seconds of idle typing and on leaving.

**Rules**

- From a cold start, the time from widget tap to recording in progress should be under 1.5 seconds on a mid-range phone.
- Capture works fully offline and in airplane mode.
- Capture screens honour the system dark mode and use the design system's low-light palette (see [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md)). The screen never flashes bright white.
- Recording continues while the screen is locked or the app is backgrounded (with the OS-required ongoing notification / indicator).

### 4.2 Dream journal (P0)

- **List view:** reverse-chronological, grouped by dreamDate ("Last night", "Yesterday", then dates). Each row shows title (or fallback), first two lines of body, icons for voice/lucid/nightmare/favorite, and the number of recordings.
- **Search:** full-text across title, body, tags and (P1) transcripts. Results update as you type.
- **Filters:** lucid only, favorites, nightmares, has voice, tag, date range.
- **Detail view:** full text, playable recordings (play/pause, scrub, 1×/1.5×/2× speed), metadata chips, edit and share actions.
- **Calendar view (P1):** month grid; nights with dreams are marked, lucid nights highlighted.
- **Share a dream:** shares text through the OS share sheet. Sharing is always an explicit user action.
- **Per-dream actions menu:** Share text · Export as JSON · Download voice notes (§4.5).

### 4.3 Playback (P0)

- One recording plays at a time; starting another stops the first.
- Playback continues if the user scrolls away within the dream, stops when they leave the dream.
- Each recording row has a **⋮ menu** with **Download .m4a**, **Share .m4a** and **Delete** (§4.5.2).
- Playback respects silent mode on iOS only if the user enables "Play through silent mode" (default **on**, since the user chose to press play).

### 4.4 JSON import (P0)

Goal: let people bring their existing dream journals in, so switching costs nothing.

**Supported sources in v1**

| Source | Input the user picks | Notes |
|---|---|---|
| **Google Keep** (via Google Takeout) | The Takeout `.zip`, the `Keep` folder's `.json` files (multi-select), or a single `.json` | Each Keep note becomes one dream. Mapping in §4.4.1. |
| **Dreams JSON (this app's format)** | A `.json` file exported from this app (§4.5.1), from another phone, or written by hand/script in the documented schema | Lossless round-trip. Main path for moving dreams between phones or restoring them. |
| **Full backup ZIP (this app's format)** | `.zip` from §4.5.3 | Same as Dreams JSON, plus the `.m4a` voice notes and attachments. |
| **Generic JSON** | Any `.json` file containing an array of objects | User maps fields in a mapping screen (§4.4.2). Covers exports from other note apps and scripts. |

#### 4.4.1 Google Keep mapping

| Keep field | Dream field |
|---|---|
| `title` | title |
| `textContent` | body |
| `listContent[]` | body, rendered as `- [ ] item` / `- [x] item` lines |
| `createdTimestampUsec` | createdAt and dreamDate (local date) |
| `userEditedTimestampUsec` | updatedAt |
| `labels[].name` | tags |
| `isPinned` | isFavorite |
| `isTrashed: true` | **skipped** |
| `isArchived` | imported normally |
| `attachments[]` (audio / images) | P1: imported when the user picked a ZIP that contains the files; otherwise listed as "skipped attachments" in the summary |

**Filtering before import.** Keep usually holds more than dreams. Before importing, the user sees a preview with: total notes found, and filters for **label** (e.g. only notes labelled "Dreams"), **keyword in title/body**, and **date range**. Default: if any label contains "dream" (case-insensitive), pre-select it.

#### 4.4.2 Generic JSON mapping

1. App detects the array of entries (top-level array, or the first array property such as `notes`, `entries`, `items`).
2. App shows the keys found in the first 20 entries and guesses a mapping (`title`/`name`/`subject` → title; `content`/`text`/`body`/`note` → body; `date`/`created`/`createdAt`/`timestamp` → date; `tags`/`labels` → tags).
3. User confirms or changes the mapping. Body is the only field required to be mapped.
4. Dates are parsed as ISO-8601, Unix seconds, Unix milliseconds or microseconds (detected by magnitude). Unparseable dates fall back to import time and are flagged in the summary.

#### 4.4.3 Import rules

- Import is **always previewed** before anything is written: number of dreams to add, duplicates found, items skipped and why.
- **Duplicates:** an item is a duplicate if the same `source` + `importRef` already exists, or if an existing dream has the same dreamDate and identical body text. Duplicates are skipped by default; the user can choose "import anyway".
- Import runs in a single database transaction: it either completes entirely or changes nothing.
- Large imports (1,000+ notes) show progress and cannot freeze the UI.
- After import, the summary offers **Undo import** for 24 hours, which deletes exactly the dreams created by that import batch.
- Imported dreams never trigger reminder notifications or widget streak changes beyond §3.4.

### 4.5 Export, download and backup (P0)

Everything lives only on the phone (no cloud), so export is how users keep a copy, move to a new phone, or use their dreams elsewhere. All exports go through **Settings ▸ Import & export**, plus the per-dream and per-recording menus. Every export lets the user pick **Save to device** (Android "Save to…" / iOS "Save to Files") or **Share** (OS share sheet: Drive, email, messaging, etc.).

#### 4.5.1 Export dreams as JSON (P0)

- **Scope:** all dreams, the current journal filter/search results, a date range, or a single dream (from its menu).
- **Content:** text and all metadata in this app's documented schema (technical blueprint §6.3). Voice notes are listed by file name and duration but the audio itself is not inside a `.json` file.
- **File name:** `dreams_YYYY-MM-DD.json` (single dream: `dream_YYYY-MM-DD_<title-slug>.json`).
- The same file can be imported back through §4.4 ("Dreams JSON") on this or another phone without loss.

#### 4.5.2 Download voice notes as .m4a (P0)

- **Single voice note:** from the recording's ⋮ menu, **Download .m4a** saves the original file (no re-encoding, no quality loss) to a location the user picks; **Share .m4a** opens the share sheet.
- **All voice notes of one dream:** from the dream's menu; one file is saved directly, several are saved as a `.zip`.
- **All voice notes in the journal (or a filter/date range):** from Settings ▸ Import & export ▸ **Download voice notes**, saved as one `.zip`, organized by date.
- **File name:** `dream_YYYY-MM-DD_HHMM_<n>.m4a` (e.g. `dream_2026-12-13_0642_1.m4a`), using the recording's local start time and its position in the dream, so files sort chronologically in any file manager.
- The downloaded file plays in any standard player (phone, computer, browser).

#### 4.5.3 Full backup ZIP (P0)

- One `.zip` containing the Dreams JSON plus every `.m4a` voice note and attachment, in the layout of technical blueprint §6.3. Restoring it through §4.4 brings back everything, audio included.
- Moved from P1 to P0 so that voice notes are never stuck on one phone.

#### 4.5.4 Other

- **Plain text / Markdown (P1):** one readable file for printing or reading elsewhere.
- Settings shows the date of the last export and nudges (once a month, dismissible) if the user has never backed up and has 30+ dreams.
- Large exports show progress, run without freezing the UI, and can be cancelled. Nothing is written until the user confirms where to save.

### 4.6 Home-screen widget (P0)

**Purpose:** one tap from the home screen to capture or review, without hunting for the app.

**Sizes and content**

| Platform | Size | Content |
|---|---|---|
| Android | 2×1 | **Record** (mic) and **Write** buttons. |
| Android | 4×1 / 4×2 | **Record**, **Write**, **Journal** buttons, plus current streak and "last dream: 6:42 AM" when the size allows. |
| iOS | Small | Whole widget is one tap target: **Record**. Shows streak count. |
| iOS | Medium | **Record**, **Write**, **Journal** buttons + streak. |
| iOS (P1) | Lock screen (accessory) | Circular **Record** shortcut. |

**Button behaviour**

| Button | Opens |
|---|---|
| Record | Capture screen, recording starts immediately (§4.1). |
| Write | Capture screen in text mode, keyboard open. |
| Journal | Journal list. |

**Rules**

- Widgets are refreshed whenever a dream is created, edited or deleted, and at local midnight (so streak and "last night" stay correct).
- Widgets never show dream content (titles or text), only counts and times, because the home screen is visible to others.
- Due to OS limits, the widget opens the app to start recording; recording does not happen inside the widget itself.
- Widget appearance follows the design system's widget specs.

### 4.7 Reminders (P0)

- **Morning reminder:** one daily local notification at a user-chosen time (default 07:30, off until the user turns it on during onboarding or in settings). Actions: **Record**, **Write**.
- If the user already recorded a dream for today before the reminder time, the reminder is skipped that day.
- **Bedtime intention (P1):** optional evening notification with a short prompt ("Tonight I will remember my dreams").
- **Reality-check reminders (P1):** up to N random-time notifications between chosen hours ("Are you dreaming?").
- All notifications are local. No push server.

### 4.8 Onboarding (P0)

Three screens maximum, all skippable:
1. What the app is for (recall → lucidity), one sentence.
2. Turn on the morning reminder (time picker) and allow notifications.
3. Add the widget (short animated hint per platform) and, optionally, "Import from Google Keep".

Microphone permission is **not** requested during onboarding; it is requested the first time the user taps Record, which is when the reason is obvious.

### 4.9 Settings (P0 unless noted)

- Reminder time / on-off
- Default capture mode when opening the app: Journal (default), Record, Write
- Audio quality: Standard (64 kbps, default) / High (128 kbps)
- Theme: System / Dark / Darker ("night mode", P1)
- Import, Export, Backup
- Recently deleted
- App lock (P1)
- Delete all data
- About, licenses, privacy statement

---

## 5. Non-functional requirements

| Area | Requirement |
|---|---|
| Platforms | Android 8.0 (API 26)+ and iOS 16+. Phones first; tablets supported but not optimized in v1. |
| Offline | 100% of features work with no network. |
| Storage location | All data in on-device local storage only. No cloud database, backend, or sync. |
| Privacy | No analytics or crash reporting that sends dream content. Any crash reporting (if added) is opt-in and must never include text, titles, tags or audio. No account, no cloud in v1. |
| Performance | Cold start to journal < 1.5 s; widget → recording < 1.5 s; journal scroll 60 fps with 5,000 dreams; search results < 200 ms for 5,000 dreams. |
| Storage | Typical usage (1 × 2-minute note per day) ≈ 1 MB/day ≈ 365 MB/year at standard quality. Settings shows total storage used. |
| Reliability | No data loss on crash, kill, or interruption mid-recording. Database writes are transactional. |
| Accessibility | Screen-reader labels on all controls, dynamic text size up to 200%, minimum 48×48 dp touch targets, contrast per design system. |
| Localization | English at launch; all strings externalized for later translation. Dates and times follow device locale. |

---

## 6. Out of scope for v1

- Accounts, cloud sync, or multi-device sync.
- Social / sharing feeds.
- AI interpretation of dreams.
- Recording inside the widget without opening the app.
- Wearables, sleep tracking, REM detection.
- Web or desktop versions.

---

## 7. Success measures (for the developer, measured on-device only)

- User records at least one dream on 5 of their first 7 days.
- Median time from widget tap to recording start < 1.5 s.
- Zero reported lost recordings.
- Import of a 1,000-note Keep export completes in < 10 s with no failures on valid data.

---

## 8. Open questions

1. App name and icon (placeholder: "Lucid Dreams Tracker").
2. Should "No dream recalled" check-ins move to P0 to keep streaks motivating?
3. Is on-device transcription (P1) worth the app-size cost (see technical blueprint §5.5)?
4. Should MP3 export be offered at all, or is `.m4a` acceptable everywhere the user needs it?
