import SwiftUI

struct ContentView: View {
    @ObservedObject var store: Store

    private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    var body: some View {
        NavigationStack {
            Form {
                Section { TimelineView(.periodic(from: .now, by: 1)) { summary(at: $0.date) } }

                Section {
                    Label("Touch and hold an empty spot on the Home Screen", systemImage: "1.circle")
                    Label("Tap Edit, then Add Widget, and search for Time Left", systemImage: "2.circle")
                    Label("To change its target, touch and hold the widget and choose Edit Widget", systemImage: "3.circle")
                } header: {
                    Text("Put it on your Home Screen")
                } footer: {
                    Text("Each widget has its own target, so you can add one for bedtime and another for dinner. The settings below are for this app only.")
                }

                Section {
                    HStack {
                        Text("Until")
                        TextField("bedtime", text: $store.settings.name).multilineTextAlignment(.trailing)
                    }
                    DatePicker("Time", selection: time($store.settings.targetMinutes), displayedComponents: .hourAndMinute)
                    DatePicker("A new day starts at", selection: time($store.settings.resetMinutes), displayedComponents: .hourAndMinute)
                } header: {
                    Text("Daily target")
                } footer: {
                    if targetIsAfterMidnight {
                        Text("Your target is after midnight. Start the new day at about 6:00, or this will read as overdue all day.").foregroundStyle(.red)
                    }
                }

                Section("Other times") {
                    ForEach($store.settings.extras) { $point in
                        HStack {
                            TextField("Name", text: $point.name)
                            DatePicker(point.name, selection: time($point.minutes), displayedComponents: .hourAndMinute).labelsHidden()
                        }
                    }
                    .onDelete { store.settings.extras.remove(atOffsets: $0) }
                    Button("Add a time") { store.settings.extras.append(TimePoint()) }
                }

                Section {} footer: { Text("Time Left \(Self.version)").frame(maxWidth: .infinity) }
            }
            .navigationTitle("Time Left")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func summary(at now: Date) -> some View {
        let day = store.settings.day(at: now), left = day.remaining(at: now), urgency = Countdown.urgency(left)
        return VStack(alignment: .leading, spacing: 8) {
            Text(Countdown.label(store.settings.name, over: left <= 0)).foregroundStyle(.secondary)
            BigTime(interval: left, seconds: true, size: 54).foregroundStyle(urgency.numberColor)
            DayBar(fraction: day.fraction(at: now), color: urgency.color, height: 8)
            ForEach(store.settings.extras) { point in
                let rest = store.settings.day(at: now, minutes: point.minutes).remaining(at: now)
                HStack {
                    Text(point.name)
                    Spacer()
                    Text(Countdown.text(rest) + (rest <= 0 ? " ago" : " left")).fontWeight(.semibold).monospacedDigit()
                }
                .foregroundStyle(rest <= 0 ? .secondary : .primary)
                .padding(.top, 4)
            }
        }
        .padding(.vertical, 8)
    }

    private var targetIsAfterMidnight: Bool {
        store.settings.targetMinutes > store.settings.resetMinutes && store.settings.targetMinutes <= 6 * 60
    }

    /// Settings store minutes since midnight; DatePicker wants a Date.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}
