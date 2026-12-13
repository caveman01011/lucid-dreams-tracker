import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RealityCheckBridge") {
      RealityCheckBridge.register(with: registrar)
    }
  }
}

/// Reality-check reminders on iOS (docs/REALITY_CHECKS.md).
///
/// iOS doesn't let apps see other apps' notifications or calls, so iOS only
/// gets random reminders inside the user's active hours. They are scheduled
/// as one-shot local notifications for the next few days and topped up on
/// every launch, staying well under iOS's 64 pending-notification limit.
/// Dart side: lib/features/reality_checks/reality_check_platform.dart.
final class RealityCheckBridge: NSObject, FlutterPlugin, UNUserNotificationCenterDelegate {
  private static let configKey = "reality_checks.config"
  private static let seedKey = "reality_checks.seed"
  private static let promptKey = "reality_checks.prompt"
  private static let idPrefix = "reality-check-"
  private static let daysAhead = 5
  private static let maxPending = 40
  private static let link = "lucidtracker://reality-check"

  /// Mirrors Dart `RealityCheckKind.how`. Phrased as if the check will work.
  private static let prompts: [String: String] = [
    "hands": "Palms up. Count your fingers and expect them to look wrong.",
    "nose": "Pinch your nose shut and try to breathe. Expect the air to come through.",
    "palm": "Gently push a finger into your other palm. Expect it to go through.",
    "gravity": "Think \"if this is a dream, I can float\", push off gently and expect to rise.",
    "change": "Look at something and expect it to change colour or shape when you will it.",
    "switch": "Flip a light switch. Expect the light not to change.",
    "reading": "Read some text, look away, read it again. Expect it to have changed.",
  ]
  private static let defaultChecks = ["hands", "nose", "palm"]

  private let center = UNUserNotificationCenter.current()
  private weak var previousDelegate: UNUserNotificationCenterDelegate?

  private static func isOurs(_ notification: UNNotification) -> Bool {
    notification.request.identifier.hasPrefix(idPrefix)
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "lucidtracker/reality_checks", binaryMessenger: registrar.messenger())
    let instance = RealityCheckBridge()
    registrar.addMethodCallDelegate(instance, channel: channel)
    // Show our reminders while the app is open and open the prompt on tap.
    // Anything that isn't ours goes on to the delegate that was there before
    // (flutter_local_notifications, for the morning reminder).
    // FlutterAppDelegate forwards notification events to plugins, so it's
    // the fallback when nothing set a delegate yet.
    instance.previousDelegate =
      instance.center.delegate ?? (UIApplication.shared.delegate as? UNUserNotificationCenterDelegate)
    instance.center.delegate = instance
    instance.reschedule()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getConfig":
      result(config())
    case "setConfig":
      UserDefaults.standard.set(call.arguments as? [String: Any], forKey: Self.configKey)
      reschedule()
      result(nil)
    case "status":
      center.getNotificationSettings { settings in
        let allowed = [.authorized, .provisional].contains(settings.authorizationStatus)
        DispatchQueue.main.async {
          result([
            "triggersSupported": false,
            "listenerAccess": false,
            "notificationsAllowed": allowed,
          ])
        }
      }
    case "requestNotifications":
      center.getNotificationSettings { settings in
        if settings.authorizationStatus == .notDetermined {
          self.center.requestAuthorization(options: [.alert, .sound]) { _, _ in
            self.reschedule()
            DispatchQueue.main.async { result(nil) }
          }
        } else {
          DispatchQueue.main.async {
            if let url = URL(string: UIApplication.openSettingsURLString) {
              UIApplication.shared.open(url)
            }
            result(nil)
          }
        }
      }
    case "openListenerSettings":
      result(nil)  // Android only.
    case "tryNow":
      center.getNotificationSettings { settings in
        guard [.authorized, .provisional].contains(settings.authorizationStatus) else {
          DispatchQueue.main.async { result(false) }
          return
        }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        self.center.add(
          UNNotificationRequest(
            identifier: Self.idPrefix + "try", content: self.content(), trigger: trigger)
        ) { error in
          DispatchQueue.main.async { result(error == nil) }
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Scheduling

  private func config() -> [String: Any] {
    UserDefaults.standard.dictionary(forKey: Self.configKey) ?? [:]
  }

  private func seed() -> UInt64 {
    let defaults = UserDefaults.standard
    if let saved = defaults.string(forKey: Self.seedKey), let value = UInt64(saved) {
      return value
    }
    let value = UInt64.random(in: 1...UInt64.max)
    defaults.set(String(value), forKey: Self.seedKey)
    return value
  }

  private func reschedule() {
    let c = config()
    let enabled = c["enabled"] as? Bool ?? false
    let perDay = min(max((c["randomPerDay"] as? NSNumber)?.intValue ?? 0, 0), 10)
    let start = (c["windowStartMinute"] as? NSNumber)?.intValue ?? 600
    let end = (c["windowEndMinute"] as? NSNumber)?.intValue ?? 1260

    center.getPendingNotificationRequests { pending in
      let ours = pending.map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) }
      self.center.removePendingNotificationRequests(withIdentifiers: ours)
      guard enabled, perDay > 0 else { return }

      let calendar = Calendar.current
      let now = Date()
      let today = calendar.startOfDay(for: now)
      var length = ((end - start) % 1440 + 1440) % 1440
      if length == 0 { length = 1440 }
      let slot = length / perDay
      var scheduled = 0
      // Start from yesterday: a window that runs past midnight can still be open.
      for dayOffset in -1..<Self.daysAhead {
        guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
        let dayNumber = Int(day.timeIntervalSince1970 / 86_400)
        var rng = SplitMix64(seed: self.seed() ^ UInt64(bitPattern: Int64(dayNumber)) &* 0x9E37_79B9_7F4A_7C15)
        for i in 0..<perDay {
          let offset = i * slot + Int(rng.next() % UInt64(max(1, slot)))
          guard
            let fire = calendar.date(byAdding: .minute, value: start + offset, to: day),
            fire > now, scheduled < Self.maxPending
          else { continue }
          let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
          self.center.add(
            UNNotificationRequest(
              identifier: Self.idPrefix + "\(dayNumber)-\(i)",
              content: self.content(),
              trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
          scheduled += 1
        }
      }
    }
  }

  private func content() -> UNMutableNotificationContent {
    let defaults = UserDefaults.standard
    let chosen = (config()["checks"] as? [String] ?? []).filter { Self.prompts[$0] != nil }
    let checks = chosen.isEmpty ? Self.defaultChecks : chosen
    let counter = defaults.integer(forKey: Self.promptKey)
    defaults.set(counter + 1, forKey: Self.promptKey)
    let content = UNMutableNotificationContent()
    content.title = "Am I dreaming?"
    content.body = Self.prompts[checks[counter % checks.count]] ?? ""
    content.sound = .default
    content.threadIdentifier = "reality-checks"
    content.userInfo = ["link": Self.link]
    return content
  }

  // MARK: UNUserNotificationCenterDelegate

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard Self.isOurs(notification) else {
      if let previous = previousDelegate,
        previous.responds(
          to: #selector(UNUserNotificationCenterDelegate.userNotificationCenter(_:willPresent:withCompletionHandler:)))
      {
        previous.userNotificationCenter?(
          center, willPresent: notification, withCompletionHandler: completionHandler)
      } else {
        completionHandler([.banner, .sound, .list])
      }
      return
    }
    completionHandler([.banner, .sound, .list])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    guard Self.isOurs(response.notification) else {
      if let previous = previousDelegate,
        previous.responds(
          to: #selector(UNUserNotificationCenterDelegate.userNotificationCenter(_:didReceive:withCompletionHandler:)))
      {
        previous.userNotificationCenter?(
          center, didReceive: response, withCompletionHandler: completionHandler)
      } else {
        completionHandler()
      }
      return
    }
    if let link = response.notification.request.content.userInfo["link"] as? String,
      let url = URL(string: link)
    {
      DispatchQueue.main.async { UIApplication.shared.open(url) }
    }
    completionHandler()
  }
}

/// Small seeded generator, so a day's random times are stable across launches.
private struct SplitMix64 {
  private var state: UInt64
  init(seed: UInt64) { state = seed }
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
