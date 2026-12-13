# Release checklist

This is how to ship Lucid Dreams to TestFlight and Google Play internal testing. The steps that need a developer account or a Mac are marked **(you)**.

## 1. Before every release

- [ ] Bump `version:` in `pubspec.yaml`, for example `1.0.0+1` → `1.0.1+2`. The build number must always increase.
- [ ] Make sure CI on `main` is green: format, analyze, tests (including `test/accessibility_test.dart`) and the Android build.
- [ ] Do a manual pass on a real phone:
  - [ ] Record 15 minutes with the screen locked, then kill the app mid-recording and reopen it. The audio is recovered.
  - [ ] Tap the widget and land on a live recording.
  - [ ] Import a Keep Takeout ZIP that has a voice note.
  - [ ] Export a backup ZIP, run Delete all data, and restore it.
  - [ ] Get the morning reminder. It is skipped on a day you already recorded.
  - [ ] Turn on TalkBack / VoiceOver and the largest font size. Every screen is still usable.
- [ ] If you own them, put the private fonts in `assets/fonts/private/` and build with `--dart-define=PRIVATE_FONTS=true`. Otherwise the OFL fallbacks ship.

## 2. Android (Google Play internal testing)

1. **(you)** Create an upload key once and keep it safe:
   ```sh
   keytool -genkey -v -keystore ~/lucid-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. **(you)** Create `android/key.properties`. It is git-ignored and never committed.
   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/absolute/path/to/lucid-upload.jks
   ```
3. Build the bundle with `flutter build appbundle --release` and find it at `build/app/outputs/bundle/release/app-release.aab`.
4. **(you)** In Play Console, create the app "Lucid Dreams" with package name `com.caveman01011.lucidtracker`, then upload the `.aab` to **Testing › Internal testing**.
5. **(you)** Fill in the Play Console forms using the answers below.

### Play Console answers

| Form | Answer |
|---|---|
| Data safety: data collected | None |
| Data safety: data shared | None |
| Data safety: encrypted in transit | Not applicable (no network) |
| Data safety: deletion | Users can delete all data in Settings › Delete all data |
| Ads | No ads |
| App access | All features available without login |
| Content rating | Utility / productivity, no user-generated content shared |
| Target audience | 13+ (dream journals may contain mature personal content) |
| Permissions declaration | Microphone: recording voice notes. Foreground service (microphone): keeps a recording going with the screen locked. Notifications: the morning reminder. |

The release build has no `INTERNET` permission. That is the strongest privacy signal you can give, so keep it that way.

## 3. iOS (TestFlight)

1. **(you)** On a Mac with Xcode 16+, run `open ios/Runner.xcworkspace`.
2. **(you)** Under Signing & Capabilities, pick your team for **Runner**. Add the **App Groups** capability with `group.com.caveman01011.lucidtracker.widget`.
3. **(you)** Add the widget extension target as described in [WIDGETS.md](WIDGETS.md), with the same team and the same App Group.
4. `ios/Runner/PrivacyInfo.xcprivacy` is already in the Runner target. It declares no tracking and no collected data, plus the required-reason APIs (UserDefaults for the widget's app group, and file timestamps for recordings and backups).
5. Build with `flutter build ipa --release`.
6. **(you)** Upload `build/ios/ipa/*.ipa` with Transporter or `xcrun altool`, then add testers in App Store Connect › TestFlight.

### App Store privacy answers

- **Data Not Collected.** Nothing leaves the device unless the user exports or shares it themselves.
- **Export compliance:** the app uses no encryption beyond what the OS provides. Answer "No" to the non-exempt encryption question.

## 4. Store listing

**Name:** Lucid Dreams

**Subtitle / short description (80 chars):**
A private dream journal. Record by voice in one tap, right when you wake up.

**Full description:**

> Catch your dreams before they fade.
>
> Lucid Dreams is a dream journal made for the first groggy minute of the morning. Tap the home-screen widget and start talking, or type a few lines. Your voice note is saved as a small .m4a file, and you can add a title, tags and mood later.
>
> • One-tap voice recording from the widget or app shortcut
> • Write or speak; add tags, mood, vividness and lucidity
> • Search every dream you've ever recorded
> • Gentle morning reminder, skipped when you've already recorded
> • Streaks and a nightly overview to build dream recall
> • Import your old dreams from Google Keep or any JSON file
> • Export JSON, a full backup ZIP, or your voice notes as .m4a
> • Dusk, Daydream and a dim Ember theme for the early morning
>
> Private by design: no account, no cloud, no ads, no analytics. Your journal lives only on your phone. The app can't even access the internet.

**Category:** Lifestyle (Play) / Lifestyle (App Store), with Health & Fitness as a secondary category on iOS.

**Icon:** `docs/store/icon-512.png` (the Play Store wants 512 × 512). The launcher and iOS app icons are already generated in the platform folders.

**Screenshots to capture (phone, portrait):**
1. Journal with a few dream cards and the streak header (Dusk).
2. The record screen mid-recording.
3. A dream with tags, mood and the voice note player.
4. The home-screen widget.
5. Import from Google Keep, preview step.
6. Settings › Import & export (Daydream theme).
