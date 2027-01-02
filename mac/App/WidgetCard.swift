import SwiftUI

/// The colours of the Windows widget, so both look alike.
enum Palette {
    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static func urgency(_ urgency: Countdown.Urgency, dark: Bool) -> Color {
        switch urgency {
        case .calm: return rgb(dark ? 0x5EC8B5 : 0x1F9D88)
        case .soon: return rgb(dark ? 0xF7B955 : 0xA96500)
        case .urgent: return rgb(dark ? 0xFF7A6B : 0xCB3A2A)
        }
    }

    static func background(dark: Bool) -> Color { rgb(dark ? 0x1B1E24 : 0xFAFAF7) }
    static func text(dark: Bool) -> Color { rgb(dark ? 0xF4F5F7 : 0x1E2126) }
    static func secondary(dark: Bool) -> Color { rgb(dark ? 0xA7ABB3 : 0x62666E) }
    static let track = Color(red: 128 / 255, green: 134 / 255, blue: 145 / 255).opacity(70 / 255)
    static let unlocked = rgb(0x4C9DFF)
}

/// Everything the widget draws. The window is always exactly this size.
struct WidgetCard: View {
    var settings: AppSettings
    var options: MacOptions
    var now: Date
    var dark: Bool

    private var s: CGFloat { CGFloat(options.scale) }

    /// Width at scale 1, padding included. Seconds need more room.
    static func width(seconds: Bool) -> CGFloat { seconds ? 302 : 242 }

    static func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    var body: some View {
        let day = settings.day(at: now)
        let left = day.remaining(at: now)
        let urgency = options.colorAlert ? Countdown.urgency(left) : .calm
        let accent = Palette.urgency(urgency, dark: dark)
        let others = settings.others(at: now)
        let faint = options.opacity < 0.45

        VStack(alignment: .leading, spacing: 0) {
            if options.showLabel || options.showClock {
                HStack(spacing: 8 * s) {
                    Text(Countdown.label(settings.name, over: left <= 0)).lineLimit(1).opacity(options.showLabel ? 1 : 0)
                    Spacer(minLength: 0)
                    if options.showClock { Text("Now " + Self.clock(now)).lineLimit(1).layoutPriority(1) }
                }
                .font(.system(size: 13 * s))
                .foregroundStyle(Palette.secondary(dark: dark))
            }
            BigNumber(interval: left, seconds: options.showSeconds, size: 46 * s)
                .foregroundStyle(urgency == .calm ? Palette.text(dark: dark) : accent)
            if options.showBar {
                DayTrack(fraction: day.fraction(at: now), color: accent, height: 5 * s)
                    .padding(.top, 5 * s).padding(.bottom, 3 * s)
            }
            ForEach(Array(others.enumerated()), id: \.element.id) { index, other in
                OtherLine(other: other, dark: dark, colorAlert: options.colorAlert, scale: s)
                    .padding(.top, (index == 0 ? 8 : 6) * s)
            }
        }
        .padding(EdgeInsets(top: 10 * s, leading: 16 * s, bottom: 12 * s, trailing: 16 * s))
        .frame(width: Self.width(seconds: options.showSeconds) * s, alignment: .leading)
        // With a faint background, a glow keeps the text readable on any wallpaper.
        .shadow(color: faint ? (dark ? Color.black : Color.white).opacity(0.9) : .clear, radius: 4 * s)
        .background { background }
        .overlay(alignment: .bottomTrailing) {
            if !options.locked { ResizeGrip().stroke(Palette.unlocked, lineWidth: 1.5).frame(width: 9, height: 9).padding(5) }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
        .accessibilityElement(children: .combine)
    }

    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: 12 * s, style: .continuous)
        // Fully transparent pixels cannot be clicked, so keep a trace of background while unlocked.
        let alpha = options.locked ? options.opacity : max(0.02, options.opacity)
        return shape.fill(Palette.background(dark: dark).opacity(alpha))
            .overlay { shape.strokeBorder(options.locked ? Color.clear : Palette.unlocked, lineWidth: 1.5) }
    }
}

/// "9h 21m" with large digits and small units.
struct BigNumber: View {
    var interval: TimeInterval
    var seconds: Bool
    var size: CGFloat

    var body: some View {
        Countdown.parts(interval, seconds: seconds).enumerated().reduce(Text("")) { text, item in
            text + Text((item.offset > 0 ? " " : "") + item.element.number).font(.system(size: size, weight: .semibold))
                + Text("\u{200A}" + item.element.unit).font(.system(size: size * 0.48, weight: .semibold))
        }
        .monospacedDigit()
        .lineLimit(1)
        .accessibilityLabel(Countdown.text(interval, seconds: seconds))
    }
}

struct DayTrack: View {
    var fraction: Double
    var color: Color
    var height: CGFloat

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.track)
                Capsule().fill(color).frame(width: max(fraction > 0 ? height : 0, geo.size.width * fraction))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// "18:00  Dinner            3h 51m left"
struct OtherLine: View {
    var other: OtherTime
    var dark: Bool
    var colorAlert: Bool
    var scale: CGFloat

    var body: some View {
        let urgency = colorAlert ? Countdown.urgency(other.remaining) : .calm
        HStack(spacing: 0) {
            Text(WidgetCard.clock(other.target)).font(.system(size: 12 * scale)).foregroundStyle(Palette.secondary(dark: dark))
                .lineLimit(1).padding(.trailing, 7 * scale)
            Text(other.name).font(.system(size: 13.5 * scale)).foregroundStyle(Palette.text(dark: dark)).lineLimit(1)
            Spacer(minLength: 8 * scale)
            Text(Countdown.text(other.remaining) + " left").font(.system(size: 13.5 * scale, weight: .semibold)).monospacedDigit()
                .foregroundStyle(urgency == .calm ? Palette.text(dark: dark) : Palette.urgency(urgency, dark: dark))
                .lineLimit(1).layoutPriority(1)
        }
    }
}

/// Three short diagonal lines in the corner you drag to resize.
struct ResizeGrip: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for inset in [0.0, 0.4, 0.8] {
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * inset))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * inset, y: rect.maxY))
        }
        return path
    }
}
