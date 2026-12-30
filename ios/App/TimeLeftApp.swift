import SwiftUI

@main
struct TimeLeftApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let page = UserDefaults.standard.string(forKey: "gallery") { Gallery(page: page) } else { ContentView(store: store) }
            #else
            ContentView(store: store)
            #endif
        }
    }
}
