import SwiftUI

struct ContentView: View {
    @ObservedObject var store: Store
    @Environment(\.scenePhase) private var scenePhase
    @State private var live = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section { TimelineView(.periodic(from: .now, by: 1)) { summary(at: $0.date) } }

                Section {
                    Toggle("Dynamic Island and Lock Screen", isOn: Binding(get: { live }, set: setLive))
                    if let problem { Text(problem).font(.footnote).foregroundStyle(.red) }
                } header: {
                    Text("While you use other apps")
                } footer: {
                    Text("iOS ends this after 8 hours. To start it automatically, open Shortcuts, make an automation for when a video app opens, and add Show Countdown.")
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

                Section("Widgets") {
                    Text("Touch and hold the Home Screen or Lock Screen to add a Time Left widget. Widgets have their own target: touch and hold one, then choose Edit Widget.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Time Left")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onChange(of: scenePhase, initial: true) { if scenePhase == .active { live = LiveCountdown.isRunning } }
        .onChange(of: store.settings) { if live { setLive(true) } }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-live") { setLive(true) }
            #endif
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

    private func setLive(_ on: Bool) {
        live = on
        problem = nil
        Task { @MainActor in
            if !on { await LiveCountdown.stop(); return }
            do { try await LiveCountdown.start(store.settings) } catch {
                live = false
                problem = "Could not start. Check that Live Activities are allowed in Settings > Apps > Time Left."
            }
        }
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
