import SwiftUI
import WebKit
import UIKit

enum MAXTab: String, CaseIterable, Identifiable {
    case chats
    case calls
    case contacts
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chats: return "Чаты"
        case .calls: return "Звонки"
        case .contacts: return "Контакты"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .calls: return "phone.fill"
        case .contacts: return "person.2.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var iconOutline: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right"
        case .calls: return "phone"
        case .contacts: return "person.2"
        case .settings: return "gearshape"
        }
    }

    var paths: [String] {
        switch self {
        case .chats: return ["/chats", "/", "/index.html"]
        case .calls: return ["/calls"]
        case .contacts: return ["/contacts"]
        case .settings: return ["/settings"]
        }
    }

    var hashRoutes: [String] {
        switch self {
        case .chats: return ["#/chats", "#/", "#"]
        case .calls: return ["#/calls"]
        case .contacts: return ["#/contacts"]
        case .settings: return ["#/settings"]
        }
    }
}

final class MAXWebSession: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    static let shared = MAXWebSession()
    static let home = URL(string: "https://web.max.ru/")!

    static let safariUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1"

    @Published var progress: Double = 0
    @Published var isLoading = false
    @Published var failure: String?
    @Published var activeTab: MAXTab = .chats
    @Published var hideServerBar = true
    @Published var loggedIn = false

    let webView: WKWebView
    private var progressObservation: NSKeyValueObservation?
    private var hideScript: WKUserScript?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let barHider = WKUserScript(
            source: Self.barHidingScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(barHider)

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = true
        webView.scrollView.backgroundColor = .systemBackground
        webView.customUserAgent = Self.safariUserAgent
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            let value = view.estimatedProgress
            DispatchQueue.main.async { self?.progress = value }
        }
    }

    static let barHidingScript = """
    (() => {
      if (window.__maxAirBarHider) return;
      window.__maxAirBarHider = true;
      const css = document.createElement('style');
      css.id = 'maxair-hide-bar';
      css.textContent = `
        [class*="tabbar"], [class*="TabBar"], [class*="tab-bar"],
        [class*="navigation-bar"]:not([class*="desktop"]),
        [class*="bottom-nav"], [class*="bottomNav"],
        nav[class*="bottom"], footer[class*="bottom"] {
          display: none !important;
        }
        body { padding-bottom: 96px !important; }
      `;
      document.documentElement.appendChild(css);
    })();
    """

    func loadIfNeeded() {
        guard webView.url == nil else { return }
        load()
    }

    func load() {
        failure = nil
        isLoading = true
        var request = URLRequest(url: Self.home)
        request.setValue(Self.safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("ru-RU,ru;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        webView.load(request)
    }

    func reload() {
        failure = nil
        if webView.url == nil { load() } else { webView.reload() }
    }

    func clearCache() {
        let types: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: .distantPast) { }
    }

    func signOut(_ completion: @escaping () -> Void) {
        WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        ) { [weak self] in
            DispatchQueue.main.async {
                self?.load()
                completion()
            }
        }
    }

    func select(_ tab: MAXTab) {
        guard tab != activeTab else { return }
        activeTab = tab
        navigate(to: tab)
    }

    private func navigate(to tab: MAXTab) {
        webView.evaluateJavaScript("window.location.hash") { [weak self] value, _ in
            guard let self else { return }
            let current = (value as? String) ?? ""
            for route in tab.hashRoutes where route != "#" {
                if current.contains(route.dropFirst(2)) { return }
            }
            DispatchQueue.main.async {
                self.webView.evaluateJavaScript(self.navigationScript(for: tab)) { _, error in
                    if let error {
                        self.webView.evaluateJavaScript("window.__maxAirGo('\(tab.rawValue)')") { _, _ in }
                        _ = error
                    }
                }
            }
        }
    }

    private func navigationScript(for tab: MAXTab) -> String {
        let label = tab.title
        let path = tab.paths.first ?? "/"
        return """
        (() => {
          const label = '\(label)';
          const path = '\(path)';
          const nodes = Array.from(document.querySelectorAll('[role="link"],[role="button"],a,button,[class*="tab"],[class*="nav"]'));
          const match = nodes.find(n => (n.textContent || '').trim().toLowerCase() === label.toLowerCase()
                                    || (n.getAttribute('aria-label') || '').toLowerCase().indexOf(label.toLowerCase()) >= 0);
          if (match) { match.click(); return 'clicked'; }
          if (path !== '/') { window.location.hash = '#' + path; return 'hash'; }
          return 'none';
        })();
        """
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        failure = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        if hideServerBar {
            webView.evaluateJavaScript(Self.barHidingScript) { _, _ in }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        if (error as NSError).code == NSURLErrorCancelled { return }
        failure = "Не удалось загрузить MAX"
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        if (error as NSError).code == NSURLErrorCancelled { return }
        failure = "Нет соединения с серверами MAX"
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }

        if ["http", "https", "about", "data", "blob", "javascript"].contains(scheme) {
            decisionHandler(.allow)
            return
        }

        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(_ webView: WKWebView,
                 requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.grant)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "ОК", style: .default) { _ in completionHandler() })
        TopPresenter.present(alert)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "ОК", style: .default) { _ in completionHandler(true) })
        TopPresenter.present(alert)
    }
}

enum TopPresenter {
    static func top() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var controller = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }

    static func present(_ controller: UIViewController) {
        DispatchQueue.main.async {
            top()?.present(controller, animated: true)
        }
    }
}

struct MAXWebView: UIViewRepresentable {
    let session: MAXWebSession

    func makeUIView(context: Context) -> WKWebView {
        session.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) { }
}
