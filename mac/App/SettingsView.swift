import ServiceManagement
import SwiftUI

final class SettingsWindowController {
    private let store: Store
    private(set) var window: NSWindow?

    init(store: Store) { self.store = store }

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(store: store)))
            window.title = "Time Left Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject var store: Store
    @State private var loginError: String?
    @State private var loginChanged = 0

    private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    var body: some View {
        Form {
            Section {
                TextField("Until", text: $store.settings.name, prompt: Text("bedtime"))
                DatePicker("Time", selection: time($store.settings.targetMinutes), displayedComponents: .hourAndMinute)
                DatePicker("A new day starts at", selection: time($store.settings.resetMinutes), displayedComponents: .hourAndMinute)
                if targetIsAfterMidnight {
                    Text("Your target is after midnight. Start the new day at about 6:00, or this will read as overdue all day.")
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Daily target")
            }

            Section {
                ForEach($store.settings.extras) { $point in
                    HStack {
                        TextField("Name", text: $point.name).labelsHidden()
                        DatePicker(point.name, selection: time($point.minutes), displayedComponents: .hourAndMinute).labelsHidden()
                        Button {
                            store.settings.extras.removeAll { $0.id == point.id }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Remove this time")
                    }
                }
                Button("Add a time") { store.settings.extras.append(TimePoint()) }
            } header: {
                Text("Other times")
            } footer: {
                Text("Once a time has passed, it is hidden until the next day.").foregroundStyle(.secondary)
            }

            Section {
                Picker("Placement", selection: $store.options.placement) {
                    Text("Always on top").tag(MacOptions.Placement.onTop)
                    Text("On the desktop, below every window").tag(MacOptions.Placement.onDesktop)
                }
                Toggle("Lock, so clicks pass through", isOn: $store.options.locked)
                Picker("Theme", selection: $store.options.theme) {
                    Text("Same as the Mac").tag(MacOptions.Theme.system)
                    Text("Light").tag(MacOptions.Theme.light)
                    Text("Dark").tag(MacOptions.Theme.dark)
                }
                Slider(value: $store.options.opacity, in: 0...1) { Text("Background") }
                Slider(value: $store.options.scale, in: 0.5...3) { Text("Size") }
                Toggle("Show the label", isOn: $store.options.showLabel)
                Toggle("Show the current time", isOn: $store.options.showClock)
                Toggle("Show the day bar", isOn: $store.options.showBar)
                Toggle("Show seconds", isOn: $store.options.showSeconds)
                Toggle("Change colour when time is short", isOn: $store.options.colorAlert)
            } header: {
                Text("Widget")
            } footer: {
                Text("Unlocked, drag the widget to move it and its bottom right corner to resize it. Locked, use the menu bar to unlock it.")
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Show time left in the menu bar", isOn: $store.options.menuBarText)
                Toggle("Open at login", isOn: openAtLogin)
                if let loginError { Text(loginError).foregroundStyle(.red) }
            } header: {
                Text("Menu bar and login")
            } footer: {
                Text("Time Left \(Self.version)").foregroundStyle(.secondary).frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 680)
    }

    private var openAtLogin: Binding<Bool> {
        Binding(
            get: { _ = loginChanged; return SMAppService.mainApp.status == .enabled },
            set: { on in
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    loginError = nil
                } catch {
                    loginError = "macOS did not allow this: \(error.localizedDescription)"
                }
                loginChanged += 1
            }
        )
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
