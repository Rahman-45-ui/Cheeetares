import SwiftUI

@main
struct CheetaresApp: App {
    @StateObject private var browser = BrowserStore()

    var body: some Scene {
        WindowGroup("Cheetares") {
            BrowserView()
                .environmentObject(browser)
                .frame(minWidth: 900, minHeight: 620)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Yeni Sekme") { browser.addTab() }
                    .keyboardShortcut("t", modifiers: .command)
            }
            CommandMenu("Gezinme") {
                Button("Geri") { browser.currentTab?.webView.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!(browser.currentTab?.canGoBack ?? false))
                Button("İleri") { browser.currentTab?.webView.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!(browser.currentTab?.canGoForward ?? false))
                Button("Yenile") { browser.currentTab?.webView.reload() }
                    .keyboardShortcut("r", modifiers: .command)
                Divider()
                Button("Ana Sayfa") { browser.goHome() }
                    .keyboardShortcut("h", modifiers: [.command, .shift])
            }
        }
    }
}
