import SwiftUI
import WebKit

struct BrowserView: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var isShowingHistory = false

    var body: some View {
        VStack(spacing: 0) {
            tabStrip
            Divider()
            navigationBar
            Divider()
            if let tab = browser.currentTab {
                WebView(tab: tab)
                    .id(tab.id)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: browser.selectedTabID) { _, _ in browser.syncAddress() }
        .sheet(isPresented: $isShowingHistory) { HistoryView().environmentObject(browser) }
    }

    private var tabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(browser.tabs) { tab in
                    Button {
                        browser.selectedTabID = tab.id
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.id == browser.selectedTabID ? "circle.fill" : "circle")
                                .font(.system(size: 7))
                                .foregroundStyle(tab.id == browser.selectedTabID ? .orange : .secondary)
                            Text(tab.title)
                                .lineLimit(1)
                            Button { browser.closeTab(tab) } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Sekmeyi kapat")
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .frame(maxWidth: 205)
                        .background(tab.id == browser.selectedTabID ? Color.orange.opacity(0.14) : Color.primary.opacity(0.05), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.title)
                }
                Button { browser.addTab() } label: {
                    Image(systemName: "plus")
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Yeni sekme")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private var navigationBar: some View {
        HStack(spacing: 10) {
            Button { browser.currentTab?.webView.goBack() } label: { Image(systemName: "chevron.left") }
                .disabled(!(browser.currentTab?.canGoBack ?? false))
                .accessibilityLabel("Geri")
            Button { browser.currentTab?.webView.goForward() } label: { Image(systemName: "chevron.right") }
                .disabled(!(browser.currentTab?.canGoForward ?? false))
                .accessibilityLabel("İleri")
            Button { browser.currentTab?.webView.reload() } label: { Image(systemName: "arrow.clockwise") }
                .accessibilityLabel("Yenile")
            Button { browser.goHome() } label: { Image(systemName: "house") }
                .accessibilityLabel("Ana sayfa")
            TextField("Adres yazın veya arama yapın", text: $browser.addressText)
                .textFieldStyle(.roundedBorder)
                .onSubmit { browser.navigate() }
                .accessibilityLabel("Adres veya arama")
            Button { isShowingHistory = true } label: { Image(systemName: "clock.arrow.circlepath") }
                .accessibilityLabel("Geçmiş")
        }
        .padding(10)
        .buttonStyle(.borderless)
    }
}

private struct WebView: NSViewRepresentable {
    let tab: BrowserTab

    func makeNSView(context: Context) -> WKWebView { tab.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct HistoryView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Geçmiş").font(.title2.weight(.semibold))
                Spacer()
                Button("Geçmişi Temizle", role: .destructive) { browser.history.clear() }
            }
            .padding()
            Divider()
            List(browser.history.items) { item in
                Button {
                    if let url = URL(string: item.url) { browser.currentTab?.load(url) }
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).lineLimit(1)
                        Text(item.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minWidth: 620, minHeight: 460)
    }
}
