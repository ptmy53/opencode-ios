import SwiftUI

@main
struct OpenCodeApp: App {
    @StateObject private var serverStore = ServerStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(serverStore)
        }
    }
}
