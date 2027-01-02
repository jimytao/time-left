import Foundation

/// How the widget looks and behaves on the Mac. The times themselves are `AppSettings`, the same as on the iPhone.
struct MacOptions: Codable, Equatable {
    enum Placement: String, Codable, CaseIterable {
        case onTop, onDesktop
    }

    enum Theme: String, Codable, CaseIterable {
        case system, light, dark
    }

    var placement = Placement.onTop
    /// Locked means clicks pass through to whatever is underneath.
    var locked = false
    var visible = true
    var showLabel = true
    var showClock = true
    var showBar = true
    var showSeconds = false
    var colorAlert = true
    var theme = Theme.system
    var opacity = 0.85
    /// 1 is the natural size. Dragging the corner changes it, so the text grows with the widget.
    var scale = 1.0
    var menuBarText = true
    /// Top-left corner of the widget on screen, in AppKit coordinates. Nil until it has been moved.
    var origin: CGPoint?

    init() {}

    /// Settings from an older version lack some keys: those get their defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = MacOptions()
        placement = (try? c.decodeIfPresent(Placement.self, forKey: .placement)) ?? d.placement
        locked = try c.decodeIfPresent(Bool.self, forKey: .locked) ?? d.locked
        visible = try c.decodeIfPresent(Bool.self, forKey: .visible) ?? d.visible
        showLabel = try c.decodeIfPresent(Bool.self, forKey: .showLabel) ?? d.showLabel
        showClock = try c.decodeIfPresent(Bool.self, forKey: .showClock) ?? d.showClock
        showBar = try c.decodeIfPresent(Bool.self, forKey: .showBar) ?? d.showBar
        showSeconds = try c.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? d.showSeconds
        colorAlert = try c.decodeIfPresent(Bool.self, forKey: .colorAlert) ?? d.colorAlert
        theme = (try? c.decodeIfPresent(Theme.self, forKey: .theme)) ?? d.theme
        opacity = min(1, max(0, try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity))
        scale = min(MacOptions.scales.upperBound, max(MacOptions.scales.lowerBound, try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale))
        menuBarText = try c.decodeIfPresent(Bool.self, forKey: .menuBarText) ?? d.menuBarText
        origin = try c.decodeIfPresent(CGPoint.self, forKey: .origin)
    }

    static let scales = 0.5...4.0
}

/// The settings, saved to the app's preferences whenever they change.
final class Store: ObservableObject {
    @Published var settings: AppSettings {
        didSet { if settings != oldValue { save() } }
    }

    @Published var options: MacOptions {
        didSet { if options != oldValue { save() } }
    }

    let defaults: UserDefaults
    /// True when nothing had been saved yet.
    let isFirstLaunch: Bool

    private static let settingsKey = "settings", optionsKey = "mac"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        settings = defaults.data(forKey: Self.settingsKey).flatMap { try? decoder.decode(AppSettings.self, from: $0) } ?? AppSettings()
        options = defaults.data(forKey: Self.optionsKey).flatMap { try? decoder.decode(MacOptions.self, from: $0) } ?? MacOptions()
        isFirstLaunch = defaults.data(forKey: Self.optionsKey) == nil
    }

    func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(settings) { defaults.set(data, forKey: Self.settingsKey) }
        if let data = try? encoder.encode(options) { defaults.set(data, forKey: Self.optionsKey) }
    }
}
