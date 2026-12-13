# Reality-check reminders: feasibility and permissions plan

Status: option 1 of §6 is built (Android triggers + random reminders on both platforms). The iOS Shortcuts guide is a follow-up.
Extends SPEC.md §4.7 ("Reality-check reminders (P1)") and TECHNICAL_BLUEPRINT.md §8.

## 1. The idea

A reality check is a small habit ("Am I dreaming?" + look at your hands, read text twice,
push a finger at your palm) tied to something that happens often in waking life. If the
habit is strong enough, it fires inside a dream too, and the dreamer becomes lucid.

The owner's ask: tie the reminder to events that already interrupt the user's day,
especially **incoming calls, WhatsApp messages and SMS**. Each time one arrives, the app
nudges: "Reality check. Are you dreaming?"

### 1.1 How a good reality check works

From the reality-check tutorial the owner shared (DreamViews, "Reality Check Tutorial"):

1. **Awareness question first.** "Am I dreaming?", asked for real, while taking seriously
   that this could be a dream. The question and the questioning matter more than the check.
2. **Question the moment.** Does anything feel strange? How did I get here, what was I doing
   two hours ago? Do I know what day it is? Does this place look the way I remember it?
3. **Do 2 or 3 checks, expecting them to work.** Most reliable: look at your hands and count
   your fingers, nose plug, finger through palm, float (gravity), try to change something.
   Less reliable: light switches and reading text, which sometimes behave normally in
   dreams and need an object nearby. Mix in at least one check that needs nothing around you.
4. **End with the mantra**, never with "I'm awake": "Next time I'm dreaming, I realize I'm
   dreaming." Concluding "I'm awake" becomes a habit that carries into dreams too.
5. **Mindful, not mechanical.** As often as you remember, from a few times an hour to a few
   times a day, but a check done as a chore doesn't help. That's why the cooldown exists.

Reminder sources the tutorial lists, and what the app can do with them:

| Source | In the app |
|---|---|
| Phone calls, messages | Android triggers (§2). |
| Hourly beeps, timers | Random reminders in active hours. |
| Activities (doors, restroom, drinks, a colour) | The phone can't sense these. Follow-up: a "my own triggers" list the prompt screen reminds you of. |
| Dream signs | Follow-up: tie reminders to the dream signs feature (SPEC P1), using the user's own recurring signs as reminder text. |

How this shapes the build: the notification title is the awareness question ("Am I
dreaming?") and the body is one of **the user's chosen checks**, phrased as if it will work
("Pinch your nose shut and try to breathe. Expect the air to come through."), rotating through
them. Tapping it opens a prompt screen that walks through steps 1 to 4 and closes with
**Done**, with no "I'm awake" answer anywhere.

## 2. What each platform allows

### Android: feasible, with one special-access permission

| Approach | Permission | Verdict |
|---|---|---|
| `NotificationListenerService`: the system tells us when *any* app posts a notification. We only look at the **package name** and the **category** (`CATEGORY_CALL`, `CATEGORY_MESSAGE`). Calls show up too, because the dialer posts a `CATEGORY_CALL` notification for an incoming call. | `BIND_NOTIFICATION_LISTENER_SERVICE`. Not a runtime dialog: the user turns it on in *Settings > Notification access*. | **Use this.** One permission covers calls, SMS, WhatsApp, Telegram, Signal and any other app the user picks. |
| `RECEIVE_SMS` / `READ_SMS` broadcast | Play's SMS & Call Log policy limits these to the default SMS app and a few exempt uses. | Avoid. Play would reject the app. |
| `READ_CALL_LOG` / `PROCESS_OUTGOING_CALLS` | Same Play restriction. | Avoid. |
| `READ_PHONE_STATE` + `TelephonyCallback` for ringing state | Runtime "Phone" permission, looks alarming for a dream journal. | Avoid. The listener already sees the incoming-call notification. |
| Scheduled random reminders | `POST_NOTIFICATIONS` (already requested by the morning reminder). | Use as the baseline and for users who don't want to grant notification access. |

Facts that shape the Android design:

- **We never read notification content.** No title, text, sender or extras are read or stored.
  The service checks `sbn.packageName` and `notification.category`, then drops the object.
  That keeps the app truthful to "all data stays on the device", and makes the Play Data
  safety answer simple (no data collected or shared).
- **Android 15+ redacts sensitive notification content** (OTP codes) for ordinary listeners.
  Irrelevant here, because we only read the package and category.
- **Restricted settings (Android 13+).** For apps installed outside an app store (APK
  sideload, which is how test builds are shared), Android greys out the Notification access
  toggle until the user taps *App info > ⋮ > Allow restricted settings*. Play-installed
  apps are not affected. The onboarding sheet must explain this for test builds.
- **Play policy.** Notification listener access has no Play declaration form today (the
  restricted list is SMS/Call Log, Accessibility, All files, Contacts and Location, and the
  2027 changes announced in 2026 don't add it). It still falls under the User Data policy:
  an in-app **prominent disclosure** before sending the user to Settings, a privacy policy,
  and an accurate Data safety form. Reviewers do sometimes question listeners, so the store
  listing and disclosure should say plainly why the app needs it and that content is never read.
- **No battery or background work cost.** The system binds and keeps the listener alive; no
  foreground service, alarms or wake locks are needed for the trigger path.
- **No `INTERNET` permission** is needed. Nothing leaves the device.

### iOS: not possible to react to other apps' notifications

iOS gives third-party apps no access to other apps' notifications, SMS or call events in the
background. `CXCallObserver` only reports calls while our app is running. So the owner's
exact idea can't ship on iOS. Two good substitutes:

1. **Random reminders in a time window** (already SPEC §4.7 P1): N local notifications at
   random times between chosen hours. Uses the notification permission the morning reminder
   already asks for. iOS caps pending local notifications at 64, so schedule a few days ahead
   and top up on app open.
2. **Shortcuts automation (optional, user-set-up):** the app exposes an App Intent "Reality
   check" that posts the reminder. The user creates a Personal Automation in the Shortcuts
   app. The **Message** trigger (iMessage/SMS in Apple's Messages app) and the **App** trigger
   (for example "when WhatsApp is opened") can run without asking. That gives iOS users an
   event-tied reminder, except for calls and for WhatsApp messages that are not opened.
   The app shows a short guide; it can't create the automation for the user.

## 3. Proposed feature

**Settings > Reality checks**

- Master switch, off by default.
- **Triggers** (Android only): checkboxes for *Phone calls*, *SMS*, *WhatsApp*, plus *Other
  messaging apps* (Telegram, Signal, Messenger, Google Messages, Samsung Messages), or a
  picker of installed apps later.
- **Random reminders** (both platforms): count per day (default 5) and active window
  (default 10:00–21:00).
- **Cooldown**: at most one reality check per 30 minutes by default (options 15/30/60/120).
  Without this, a busy group chat would spam the user and the habit would stop working.
- **Quiet hours**: none outside the active window, and none while the phone is in a Do Not
  Disturb mode that hides our channel (the OS handles that).
- **My reality checks**: chips for the seven checks in §1.1 (hands, nose plug, finger through
  palm, float, change something, light switch*, read twice*; * = less reliable). Defaults to
  hands, nose plug and palm, at least one must stay selected. Reminders rotate through them.
- The reminder opens the app to the **Am I dreaming?** screen: questions about the moment,
  the chosen checks with how to do them, then the mantra and a **Done** button (P1 stretch:
  log each completed check to show a daily count).

**Permission flow (Android)**

1. User turns on *Phone calls* or a messaging trigger.
2. Prominent disclosure sheet: what we read (which app posted, nothing else), why, and that
   it stays on the device. Buttons *Continue* / *Not now*.
3. *Continue* opens `Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS` (or, on Android 11+,
   `ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS` for our component directly).
4. On return, the app checks `NotificationManagerCompat.getEnabledListenerPackages`. If not
   granted, triggers stay off and the row shows "Needs notification access".
5. `POST_NOTIFICATIONS` (Android 13+) is requested if not yet granted, since our own
   reminder is a notification.
6. If the user later revokes access, the row shows the warning again.

## 4. Implementation plan

To stay out of the way of the M4/M5 work on the build branch, the feature lives in its own
files and touches shared files minimally.

**Android native (Kotlin)**, under `android/app/src/main/kotlin/.../realitycheck/`:
- `RealityCheckListener : NotificationListenerService`: on `onNotificationPosted`, ignore our
  own package, ongoing and group-summary notifications; match package/category against the
  enabled triggers; enforce cooldown, active window and daily cap; post our reminder.
- `RealityCheckNotifier`: own channel `reality_checks` and the reminder notification, posted
  with `NotificationManagerCompat` directly, so this path needs no Flutter engine and doesn't
  depend on the plugin the morning reminder will use.
- Settings shared with Dart through `SharedPreferences` (a small JSON blob written by Dart
  via a `MethodChannel`), so the listener reads them without starting Flutter.
- Manifest: the `<service>` with `android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE"`
  and the listener intent filter. No new `uses-permission` entries.

**Dart**, under `lib/features/reality_checks/`:
- `reality_check_settings.dart` (model + persistence), `reality_check_platform.dart`
  (MethodChannel: `isAccessGranted`, `openAccessSettings`, `pushSettings`),
  `reality_checks_screen.dart` (settings UI with stock `SwitchListTile`/`CheckboxListTile`/
  `Slider`), and one route plus one settings entry.

**iOS**: `RealityCheckBridge` in `ios/Runner/AppDelegate.swift` (kept in that file so
the Xcode project needs no changes) schedules the random reminders as one-shot
`UNCalendarNotificationTrigger`s for the next 5 days, at most 40 pending, topped up on
every launch. If the app isn't opened for 5 days, reminders pause until the next launch.
Follow-up: App Intent `RealityCheckIntent` (iOS 16+) plus a Shortcuts guide screen.

**As built, random reminders don't use the notifications plugin.** Android schedules them
with one inexact `AlarmManager.setAndAllowWhileIdle` alarm for the next slot (re-armed
after reboot, update and time changes via `RealityCheckReceiver`, which adds
`RECEIVE_BOOT_COMPLETED`), and iOS uses `UNUserNotificationCenter` directly. That keeps
this feature independent of the morning-reminder work (M5) and avoids two pubspec changes
colliding. The random times are stable per day (seeded), so they can be recomputed without
being stored.

**Tests**: unit tests for trigger matching, cooldown and window logic (Kotlin logic kept in a
pure class testable with JUnit; Dart settings serialization tested with `flutter_test`).

## 5. Risks

| Risk | Mitigation |
|---|---|
| Play review questions the listener | Clear disclosure, store-listing text, no content read, Data safety "no data collected". Keep the feature working without it (random reminders). |
| Users find "Notification access" scary | Explain in one screen; it's optional. |
| Spam from busy chats | Cooldown + daily cap + window. |
| OEM battery killers (Xiaomi, Huawei) unbind listeners | Show "Not receiving events? Check battery settings" if no trigger fired for days while enabled. |
| Sideloaded test builds can't enable access | Restricted-settings hint in the disclosure sheet. |

## 6. Decision needed

1. **Recommended:** Android notification triggers + random reminders on both platforms, with
   the iOS Shortcuts guide as a follow-up.
2. Android notification triggers only, for now.
3. Random reminders only on both platforms (no special permission, no Play risk).

## Sources

- Android `NotificationListenerService`: https://developer.android.com/reference/android/service/notification/NotificationListenerService
- Play policy, Permissions and APIs that access sensitive information: https://support.google.com/googleplay/android-developer/answer/9888170
- Play policy preview of 2027 changes: https://support.google.com/googleplay/android-developer/answer/16909972
- Android 15 sensitive notifications: https://www.androidauthority.com/android-15-sensitive-notifications-3416414
- Android 15 restricted settings for sideloaded apps: https://www.androidauthority.com/android-15-restricted-settings-sideloading-3481098
- Shortcuts personal automations (Message, App triggers run without asking): https://support.apple.com/guide/shortcuts/apdfbdbd7123/
