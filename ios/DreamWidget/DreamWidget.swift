// Home-screen widget for iOS (spec §4.6, blueprint §7.4).
//
// Shows only counts and times, never dream text. Taps open the app on a
// lucidtracker:// URL carrying the `homeWidget` marker, which home_widget
// hands to Dart (lib/app/launch_actions.dart).
//
// Setup (one time, in Xcode): see docs/WIDGETS.md.

import SwiftUI
import WidgetKit

private let appGroupId = "group.com.caveman01011.lucidtracker.widget"

private func link(_ path: String) -> URL {
  URL(string: "lucidtracker://\(path)?homeWidget")!
}

struct DreamEntry: TimelineEntry {
  let date: Date
  let streak: Int
  let lastCapture: Date?
  let theme: String

  var recordedToday: Bool {
    guard let last = lastCapture else { return false }
    return Calendar.current.isDate(last, inSameDayAs: date)
  }

  /// The streak can only drop at midnight; show a dash once the last
  /// capture is older than yesterday.
  var streakAlive: Bool {
    guard let last = lastCapture else { return false }
    let startOfYesterday = Calendar.current.date(
      byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: date))!
    return last >= startOfYesterday
  }
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> DreamEntry {
    DreamEntry(date: Date(), streak: 7, lastCapture: Date(), theme: "dusk")
  }

  func getSnapshot(in context: Context, completion: @escaping (DreamEntry) -> Void) {
    completion(read(at: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<DreamEntry>) -> Void) {
    let now = Date()
    // One entry now and one at local midnight, so "today" resets on time.
    let midnight = Calendar.current.startOfDay(
      for: Calendar.current.date(byAdding: .day, value: 1, to: now)!)
    completion(Timeline(entries: [read(at: now), read(at: midnight)], policy: .atEnd))
  }

  private func read(at date: Date) -> DreamEntry {
    let defaults = UserDefaults(suiteName: appGroupId)
    let ms = defaults?.object(forKey: "last_capture_epoch_ms") as? NSNumber
    let last = (ms?.doubleValue ?? 0) > 0
      ? Date(timeIntervalSince1970: ms!.doubleValue / 1000) : nil
    return DreamEntry(
      date: date,
      streak: (defaults?.object(forKey: "streak_current") as? NSNumber)?.intValue ?? 0,
      lastCapture: last,
      theme: defaults?.string(forKey: "theme") ?? "dusk")
  }
}

// Colours copied from docs/design/tokens.json.
private extension Color {
  init(hex: UInt32) {
    self.init(
      red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
}

private struct Palette {
  let sky: [Color]
  let onSky: Color
  let record: Color
  let onRecord: Color

  static func forTheme(_ theme: String) -> Palette {
    switch theme {
    case "daydream":
      return Palette(
        sky: [Color(hex: 0x1E4FA8), Color(hex: 0x3C86D0), Color(hex: 0x9FC6EC)],
        onSky: .white, record: Color(hex: 0x9A4A22), onRecord: .white)
    case "ember":
      return Palette(
        sky: [Color(hex: 0x0C0605), Color(hex: 0x2E1814), Color(hex: 0x4F2219)],
        onSky: Color(hex: 0xE8B7A4), record: Color(hex: 0xF0A060),
        onRecord: Color(hex: 0x3A1A00))
    default:
      return Palette(
        sky: [Color(hex: 0x3B3778), Color(hex: 0x6F69B1), Color(hex: 0xB086B8)],
        onSky: Color(hex: 0xF2EAF5), record: Color(hex: 0xF7B38F),
        onRecord: Color(hex: 0x4A2210))
    }
  }
}

private struct RecordOrb: View {
  let palette: Palette
  let size: CGFloat

  var body: some View {
    ZStack {
      Circle()
        .fill(RadialGradient(
          colors: [palette.record.opacity(0.6), palette.record],
          center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size / 1.4))
        .shadow(color: palette.record.opacity(0.55), radius: 12, y: 6)
      Image(systemName: "mic.fill")
        .font(.system(size: size * 0.38, weight: .semibold))
        .foregroundColor(palette.onRecord)
    }
    .frame(width: size, height: size)
    .accessibilityLabel("Record dream")
  }
}

struct DreamWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: DreamEntry

  var body: some View {
    let palette = Palette.forTheme(entry.theme)
    let streakText = entry.streakAlive
      ? (entry.streak == 1 ? "1 night" : "\(entry.streak) nights") : "– nights"

    Group {
      switch family {
      case .systemMedium:
        HStack(spacing: 16) {
          Link(destination: link("capture/voice")) { RecordOrb(palette: palette, size: 84) }
          VStack(alignment: .leading, spacing: 8) {
            Text(streakText).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(entry.recordedToday ? "RECORDED TODAY" : "NOTHING YET TONIGHT")
              .font(.system(size: 11, design: .monospaced))
            HStack(spacing: 8) {
              Link(destination: link("capture/text")) {
                Label("Write", systemImage: "pencil").labelStyle(.iconOnly)
                  .frame(width: 44, height: 44)
                  .background(palette.onSky.opacity(0.2), in: Circle())
              }
              Link(destination: link("journal")) {
                Label("Journal", systemImage: "book").labelStyle(.iconOnly)
                  .frame(width: 44, height: 44)
                  .background(palette.onSky.opacity(0.2), in: Circle())
              }
            }
          }
          Spacer(minLength: 0)
        }
        .padding()
      default:
        VStack(spacing: 8) {
          RecordOrb(palette: palette, size: 80)
          Text("RECORD DREAM").font(.system(size: 11, design: .monospaced))
          Text(streakText).font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .widgetURL(link("capture/voice"))
      }
    }
    .foregroundColor(palette.onSky)
    .widgetBackground(LinearGradient(colors: palette.sky, startPoint: .top, endPoint: .bottom))
  }
}

private extension View {
  /// iOS 17 requires containerBackground; iOS 16 uses a plain background.
  @ViewBuilder
  func widgetBackground<B: View>(_ background: B) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { background }
    } else {
      self.background(background)
    }
  }
}

@main
struct DreamWidget: Widget {
  let kind = "DreamWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { entry in
      DreamWidgetView(entry: entry)
    }
    .configurationDisplayName("Dream journal")
    .description("Record or write a dream in one tap.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
