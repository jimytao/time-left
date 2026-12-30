import SwiftUI
import WidgetKit

extension Countdown.Urgency {
    var color: Color {
        switch self {
        case .calm: return Color(light: 0x1F9D88, dark: 0x5EC8B5)
        case .soon: return Color(light: 0xA96500, dark: 0xF7B955)
        case .urgent: return Color(light: 0xCB3A2A, dark: 0xFF7A6B)
        }
    }

    var numberColor: Color { self == .calm ? .primary : color }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// "9h 40m" with large digits and small units.
struct BigTime: View {
    var interval: TimeInterval
    var seconds = false
    var size: CGFloat

    var body: some View {
        Countdown.parts(interval, seconds: seconds).enumerated().reduce(Text("")) { text, item in
            text + Text((item.offset > 0 ? " " : "") + item.element.number).font(.system(size: size, weight: .semibold, design: .rounded))
                + Text("\u{200A}" + item.element.unit).font(.system(size: size * 0.45, weight: .semibold, design: .rounded))
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityLabel(Countdown.text(interval, seconds: seconds))
    }
}

struct DayBar: View {
    var fraction: Double
    var color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.15))
                Capsule().fill(color).frame(width: max(fraction > 0 ? height : 0, geo.size.width * fraction)).widgetAccentable()
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// One view for every widget size. The family is passed in so the app can also draw it.
struct CountdownWidgetView: View {
    var name: String
    var day: Countdown.Day
    var now: Date
    var family: WidgetFamily

    private var left: TimeInterval { day.remaining(at: now) }
    private var over: Bool { left <= 0 }
    private var urgency: Countdown.Urgency { Countdown.urgency(left) }
    private var fraction: Double { day.fraction(at: now) }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(over ? "\(Countdown.text(left)) past \(name)" : "\(Countdown.text(left)) until \(name)")
        case .accessoryCircular:
            Gauge(value: fraction) {
                Text(name)
            } currentValueLabel: {
                Text(circularText).minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(Countdown.label(name, over: over)).font(.caption).lineLimit(1)
                BigTime(interval: left, size: 26)
                DayBar(fraction: fraction, color: .primary, height: 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: 0) {
                Text(Countdown.label(name, over: over)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                BigTime(interval: left, size: family == .systemSmall ? 38 : 58).foregroundStyle(urgency.numberColor)
                Spacer(minLength: 4)
                DayBar(fraction: fraction, color: urgency.color)
                Text(day.target, style: .time).font(.caption).foregroundStyle(.secondary).padding(.top, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    /// The ring only has room for one unit.
    private var circularText: String {
        let part = Countdown.parts(left)[0]
        return (over ? "+" : "") + part.number + part.unit
    }
}
