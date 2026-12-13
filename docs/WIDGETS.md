# Home-screen widgets: setup and testing

The widgets show only counts and times (streak, last capture), never dream
text (spec §4.6). Each tap opens the app on a `lucidtracker://` URL that Dart
routes in `lib/app/launch_actions.dart`:

| URL | Opens |
|---|---|
| `lucidtracker://capture/voice` | Capture screen, recording starts immediately |
| `lucidtracker://capture/text` | New dream, keyboard open |
| `lucidtracker://journal` | Journal list |

Data comes from `lib/features/widget_bridge/widget_bridge.dart`, which writes
these keys through `home_widget` whenever the journal changes:
`streak_current` (int), `last_capture_epoch_ms` (int, 0 if none),
`recorded_today` (bool), `last_nights` (7 chars of 0/1, oldest first),
`theme` (`dusk`, `daydream`, `ember`).

## Android

Nothing to set up. `DreamWidgetProvider` (RemoteViews) is registered in the
manifest. Below 200 dp wide it shows Record + Write; wider, it adds Journal,
the streak and the last capture time. Colours follow the system dark mode
(Dusk) or light mode (Daydream) from `res/values(-night)/widget_colors.xml`.

Test: long-press the home screen → Widgets → Lucid Dreams.

## iOS (one-time Xcode setup)

The Swift source is in `ios/DreamWidget/DreamWidget.swift`. Xcode has to
create the extension target, which can't be done reliably by editing the
project file by hand:

1. Open `ios/Runner.xcworkspace` in Xcode.
2. File ▸ New ▸ Target ▸ **Widget Extension**. Product name `DreamWidget`,
   untick "Include Live Activity" and "Include Configuration App Intent".
   Bundle id: `com.caveman01011.lucidtracker.DreamWidget`. Deployment target
   iOS 16.0.
3. Delete the Swift file Xcode generated in the new `DreamWidget` group and
   add `ios/DreamWidget/DreamWidget.swift` to the **DreamWidget** target.
4. Signing & Capabilities: add **App Groups** to both the **Runner** and
   **DreamWidget** targets, with `group.com.caveman01011.lucidtracker.widget`.
5. Make sure the Runner target's **Build Phases ▸ Embed Foundation
   Extensions** runs before **Thin Binary** (Flutter build-cycle issue).
6. Build and run on a device, then add the widget from the home screen.

The URL scheme `lucidtracker` is already registered in `ios/Runner/Info.plist`.
