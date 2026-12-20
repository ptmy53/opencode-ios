import SwiftUI

@main
struct OpenCodeApp: App {
    @StateObject private var serverStore = ServerStore()
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("textSize") private var textSize = "system"

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(serverStore)
                .tint(AppTheme.accent)
                .preferredColorScheme(colorScheme)
                .modifier(DynamicTypeModifier(size: dynamicTypeSize))
        }
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private var dynamicTypeSize: DynamicTypeSize? {
        switch textSize {
        case "small": return .small
        case "large": return .xLarge
        case "xlarge": return .xxLarge
        default: return nil
        }
    }
}

struct DynamicTypeModifier: ViewModifier {
    let size: DynamicTypeSize?

    func body(content: Content) -> some View {
        if let size {
            content.dynamicTypeSize(size)
        } else {
            content
        }
    }
}
