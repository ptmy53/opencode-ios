import SwiftUI

struct RootView: View {
    @EnvironmentObject private var serverStore: ServerStore

    var body: some View {
        if let url = serverStore.serverURL {
            BrowserView(serverURL: url)
                .id(url.absoluteString)
        } else {
            SetupView()
        }
    }
}
