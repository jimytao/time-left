import ActivityKit
import Foundation

/// What the Dynamic Island and Lock Screen activity needs to draw itself.
struct CountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var name: String
        var start: Date
        var target: Date
        var over: Bool
    }
}
