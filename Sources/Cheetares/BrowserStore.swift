import AppKit
import Combine
import Foundation
import WebKit

let homePageURL = URL(string: "https://cheetares.netlify.app/")!

struct HistoryItem: Codable, Identifiable, Hashable {
    let id: UUID
    let title: String
    let url: String
    let visitedAt: Date
}

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [HistoryItem] = []

    private let fileURL: URL

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Cheetares", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("history.json")
        load()
    }

    func add(title: String, url: URL) {
        guard url != homePageURL, !url.absoluteString.hasPrefix("data:") else { return }
        items.insert(HistoryItem(id: UUID(), title: title.isEmpty ? url.host() ?? url.absoluteString : title, url: url.absoluteString, visitedAt: .now), at: 0)
        if items.count > 500 { items = Array(items.prefix(500)) }
        save()
    }

    func clear() {
        items = []
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL), let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) else { return }
        items = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

@MainActor
final class BrowserTab: NSObject, ObservableObject, Identifiable {
    let id = UUID()
    let webView: WKWebView
    @Published var title = "Yeni Sekme"
    @Published var url = homePageURL
    @Published var canGoBack = false
    @Published var canGoForward = false

    private weak var history: HistoryStore?

    init(history: HistoryStore, initialURL: URL = homePageURL) {
        self.history = history
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.load(URLRequest(url: initialURL))
    }

    func load(_ url: URL) {
        webView.load(URLRequest(url: url))
    }

    private func updateNavigationState() {
        url = webView.url ?? homePageURL
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }
}

extension BrowserTab: WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            title = webView.title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? webView.title! : "Yeni Sekme"
            updateNavigationState()
            if let currentURL = webView.url { history?.add(title: title, url: currentURL) }
        }
    }

    nonisolated func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        Task { @MainActor in updateNavigationState() }
    }

    nonisolated func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void) {
        Task { @MainActor in
            decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
        }
    }

    nonisolated func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        Task { @MainActor in download.delegate = self }
    }

    nonisolated func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping @MainActor @Sendable (URL?) -> Void) {
        DispatchQueue.main.async {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = suggestedFilename
            panel.canCreateDirectories = true
            completionHandler(panel.runModal() == .OK ? panel.url : nil)
        }
    }
}

@MainActor
final class BrowserStore: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var selectedTabID: UUID?
    @Published var addressText = ""
    let history = HistoryStore()

    init() {
        addTab()
    }

    var currentTab: BrowserTab? {
        tabs.first { $0.id == selectedTabID }
    }

    func addTab(url: URL = homePageURL) {
        let tab = BrowserTab(history: history, initialURL: url)
        tabs.append(tab)
        selectedTabID = tab.id
        addressText = url.absoluteString
    }

    func closeTab(_ tab: BrowserTab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        if tabs.count == 1 {
            goHome()
            return
        }
        tabs.remove(at: index)
        selectedTabID = tabs[max(0, index - 1)].id
        syncAddress()
    }

    func navigate() {
        let value = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if value.contains(" ") || (!value.contains(".") && !value.contains(":")) {
            let query = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            currentTab?.load(URL(string: "https://www.google.com/search?q=\(query)")!)
        } else {
            let candidate = value.contains("://") || value.hasPrefix("about:") || value.hasPrefix("file:") ? value : "https://\(value)"
            if let url = URL(string: candidate) { currentTab?.load(url) }
        }
    }

    func goHome() { currentTab?.load(homePageURL) }

    func syncAddress() { addressText = currentTab?.webView.url?.absoluteString ?? "" }
}
