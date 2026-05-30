import SwiftUI

@main
struct DesktopAssistantApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No window scenes — the app lives entirely in the status bar.
        // Settings scene is required by SwiftUI but never shown (LSUIElement hides the menu bar).
        Settings { EmptyView() }
    }
}
