#if DEBUG
import SwiftUI
import WidgetKit

/// Every widget size and state on one screen, for the screenshots taken in CI.
struct Gallery: View {
    private func widget(_ left: TimeInterval, _ family: WidgetFamily, _ size: CGSize) -> some View {
        let now = Date.now, target = now.addingTimeInterval(left)
        let day = Countdown.Day(start: target.addingTimeInterval(-23.5 * 3600), target: target)
        let home = family == .systemSmall || family == .systemMedium
        return CountdownWidgetView(name: "bedtime", day: day, now: now, family: family)
            .padding(home ? 16 : 0)
            .frame(width: size.width, height: size.height)
            .background(home ? Color(uiColor: .systemBackground) : .clear, in: RoundedRectangle(cornerRadius: 22))
    }

    var body: some View {
        let small = CGSize(width: 158, height: 158)
        VStack(spacing: 14) {
            HStack(spacing: 14) { widget(9.7 * 3600, .systemSmall, small); widget(80 * 60, .systemSmall, small) }
            HStack(spacing: 14) { widget(17 * 60, .systemSmall, small); widget(-50 * 60, .systemSmall, small) }
            widget(9.7 * 3600, .systemMedium, CGSize(width: 338, height: 158))
            HStack(spacing: 14) {
                widget(9.7 * 3600, .accessoryCircular, CGSize(width: 72, height: 72))
                widget(17 * 60, .accessoryCircular, CGSize(width: 72, height: 72))
                widget(9.7 * 3600, .accessoryRectangular, CGSize(width: 160, height: 72))
            }
            widget(9.7 * 3600, .accessoryInline, CGSize(width: 300, height: 26))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGray4))
    }
}
#endif
