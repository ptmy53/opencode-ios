import SwiftUI

struct RootView: View {
    @EnvironmentObject private var serverStore: ServerStore

    var body: some View {
        Group {
            if serverStore.serverURL != nil {
                SessionListView()
                    .id(serverStore.serverURL?.absoluteString ?? "")
            } else {
                SetupView()
            }
        }
    }
}
