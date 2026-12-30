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

/// The day as a row of blocks, one per hour. Hours that are gone are empty.
struct HourBlocks: View {
    var hours: [Double]
    var color: Color

    var body: some View {
        let perRow = 12
        VStack(spacing: 5) {
            ForEach(Array(stride(from: 0, to: hours.count, by: perRow)), id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(row..<row + perRow, id: \.self) { i in
                        if i < hours.count { block(hours[i]) } else { Color.clear }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func block(_ left: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .trailing) {
                Rectangle().fill(.primary.opacity(0.12))
                Rectangle().fill(color).frame(width: geo.size.width * left).widgetAccentable()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

extension OtherTime {
    var text: String { Countdown.text(remaining) + (over ? " ago" : "") }
    var color: Color { over ? .secondary : Countdown.urgency(remaining).numberColor }
}

/// "Dinner   2h 10m" on one line.
struct OtherRow: View {
    var other: OtherTime
    var font: Font = .footnote
    var showsClock = false

    var body: some View {
        HStack(spacing: 6) {
            Text(other.name).foregroundStyle(other.over ? .secondary : .primary).lineLimit(1)
            if showsClock { Text(other.target, style: .time).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            Spacer(minLength: 2)
            Text(other.text).fontWeight(.semibold).monospacedDigit().foregroundStyle(other.color)
                .lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
        }
        .font(font)
        .accessibilityElement(children: .combine)
    }
}

/// The same with a large number, for when there is room.
struct OtherBlock: View {
    var other: OtherTime

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(other.name).lineLimit(1)
                Spacer(minLength: 2)
                Text(other.target, style: .time).lineLimit(1).layoutPriority(1)
            }
            .font(.footnote).foregroundStyle(.secondary)
            Text(other.text).font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(other.color).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One view for every widget size. The family is passed in so the app can also draw it.
struct CountdownWidgetView: View {
    var name: String
    var day: Countdown.Day
    var others: [OtherTime] = []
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
                if let next = others.first { OtherRow(other: next, font: .caption) } else { DayBar(fraction: fraction, color: .primary, height: 4) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            medium.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        case .systemLarge:
            large.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        default:
            small.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    // MARK: Home Screen sizes

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            label
            Spacer(minLength: 2)
            number(38)
            Spacer(minLength: 2)
            DayBar(fraction: fraction, color: urgency.color)
            if let next = others.first { OtherRow(other: next).padding(.top, 9) } else { clock.padding(.top, 6) }
        }
    }

    @ViewBuilder private var medium: some View {
        if others.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                label
                Spacer(minLength: 4)
                number(58)
                Spacer(minLength: 4)
                DayBar(fraction: fraction, color: urgency.color)
                shareAndClock.padding(.top, 6)
            }
        } else {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    label
                    Spacer(minLength: 2)
                    number(40)
                    Spacer(minLength: 2)
                    DayBar(fraction: fraction, color: urgency.color)
                    clock.padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 10) {
                    if others.count <= 2 {
                        ForEach(others) { OtherBlock(other: $0) }
                    } else {
                        ForEach(others.prefix(4)) { OtherRow(other: $0) }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 0) {
            label
            number(others.isEmpty ? 76 : 62).padding(.vertical, others.isEmpty ? 8 : 2)
            if others.count <= 2 {
                HourBlocks(hours: day.hours(at: now), color: urgency.color).frame(maxHeight: others.isEmpty ? .infinity : 90)
                shareAndClock.padding(.top, 8)
            } else {
                DayBar(fraction: fraction, color: urgency.color, height: 8)
                shareAndClock.padding(.top, 6)
            }
            if !others.isEmpty {
                Spacer(minLength: 8)
                VStack(spacing: 0) {
                    ForEach(others.prefix(5)) { other in
                        Rectangle().fill(.primary.opacity(0.12)).frame(height: 1)
                        OtherRow(other: other, font: .callout, showsClock: true).padding(.vertical, 7)
                    }
                }
            }
        }
    }

    private var label: some View {
        Text(Countdown.label(name, over: over)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
    }

    private func number(_ size: CGFloat) -> some View {
        BigTime(interval: left, size: size).foregroundStyle(urgency.numberColor)
    }

    private var clock: some View { Text(day.target, style: .time).font(.caption).foregroundStyle(.secondary) }

    private var shareAndClock: some View {
        HStack {
            Text("\(Int((fraction * 100).rounded()))% of the day left").font(.caption).foregroundStyle(.secondary)
            Spacer()
            clock
        }
    }

    /// The ring only has room for one unit.
    private var circularText: String {
        let part = Countdown.parts(left)[0]
        return (over ? "+" : "") + part.number + part.unit
    }
}
