import SwiftUI

@main
struct TimeLeftApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-gallery") { Gallery() } else { ContentView(store: store) }
            #else
            ContentView(store: store)
            #endif
        }
    }
}
