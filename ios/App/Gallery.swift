#if DEBUG
import SwiftUI
import WidgetKit

/// Every widget size and state, for the screenshots taken in CI.
struct Gallery: View {
    var page: String

    private let small = CGSize(width: 158, height: 158), medium = CGSize(width: 338, height: 158), large = CGSize(width: 338, height: 354)

    private func widget(_ left: TimeInterval, _ family: WidgetFamily, _ size: CGSize, others count: Int = 0) -> some View {
        let now = Date.now, target = now.addingTimeInterval(left)
        let day = Countdown.Day(start: target.addingTimeInterval(-23.5 * 3600), target: target)
        let home = [.systemSmall, .systemMedium, .systemLarge].contains(family)
        let samples: [(String, Double)] = [("Dinner", 0.4), ("Gym", 2.7), ("Read", 8.5), ("Lunch", -5.2), ("Breakfast", -10)]
        let others = samples.prefix(count).map { OtherTime(id: UUID(), name: $0.0, target: now + $0.1 * 3600, remaining: $0.1 * 3600) }
        return CountdownWidgetView(name: "bedtime", day: day, others: others, now: now, family: family)
            .padding(home ? 16 : 0)
            .frame(width: size.width, height: size.height)
            .background(home ? Color(uiColor: .systemBackground) : .clear, in: RoundedRectangle(cornerRadius: 22))
    }

    var body: some View {
        VStack(spacing: 12) {
            switch page {
            case "large":
                widget(9.7 * 3600, .systemLarge, large, others: 5)
                widget(9.7 * 3600, .systemLarge, large, others: 2)
            case "empty":
                widget(9.7 * 3600, .systemLarge, large)
                widget(9.7 * 3600, .systemMedium, medium)
                HStack(spacing: 12) { widget(9.7 * 3600, .systemSmall, small); widget(-50 * 60, .systemSmall, small) }
            default:
                HStack(spacing: 12) { widget(9.7 * 3600, .systemSmall, small, others: 1); widget(17 * 60, .systemSmall, small, others: 1) }
                widget(9.7 * 3600, .systemMedium, medium, others: 1)
                widget(80 * 60, .systemMedium, medium, others: 2)
                widget(9.7 * 3600, .systemMedium, medium, others: 4)
                HStack(spacing: 12) {
                    widget(9.7 * 3600, .accessoryCircular, CGSize(width: 60, height: 60))
                    widget(9.7 * 3600, .accessoryRectangular, CGSize(width: 160, height: 66), others: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGray4))
    }
}
#endif
