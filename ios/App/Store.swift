import Foundation
import WidgetKit

final class Store: ObservableObject {
    @Published var settings: AppSettings {
        didSet { if settings != oldValue { settings.save() } }
    }

    let widgetsFollowApp = SharedStorage.defaults != nil

    init() {
        settings = AppSettings.load()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            settings.extras = AppSettings.parseTimes("Breakfast 0:01, Lunch 12:30, Dinner 18:00, Gym 20:30, Read 22:15")
        }
        #endif
        settings.save() // Moves settings from version 1.0 to where the widgets can read them.
    }

    func updateWidgets() { WidgetCenter.shared.reloadAllTimelines() }
}
