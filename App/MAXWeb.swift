import SwiftUI
import WebKit
import UIKit

enum MAXTab: Int, CaseIterable, Identifiable {
    case chats, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .chats: return "Чаты"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .chats: return "bubble.left.and.bubble.right.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var url: URL {
        switch self {
        case .chats: return URL(string: "https://web.max.ru/")!
        case .settings: return URL(string: "https://web.max.ru/:settings")!
        }
    }

    func matches(_ url: URL?) -> Bool {
        guard let text = url?.absoluteString.lowercased() else { return false }
        let showsSettings = text.contains(":settings")
        return (self == .settings) == showsSettings
    }
}

final class MAXWebSession: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    static let home = URL(string: "https://web.max.ru/")!

    static let safariUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1"

    let tab: MAXTab
    @Published var progress: Double = 0
    @Published var isLoading = false
    @Published var failure: String?

    let webView: WKWebView
    private var progressObservation: NSKeyValueObservation?

    init(tab: MAXTab) {
        self.tab = tab

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let controller = WKUserContentController()
        controller.addUserScript(WKUserScript(
            source: MAXWebSession.navigationScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        configuration.userContentController = controller

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = true
        webView.scrollView.backgroundColor = .systemBackground
        webView.customUserAgent = Self.safariUserAgent

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            let value = view.estimatedProgress
            DispatchQueue.main.async { self?.progress = value }
        }
    }

    static let navigationScript = #"""
    (() => {
      if (window.__maxAirNav) {
        window.__maxAirFix();
        return;
      }
      window.__maxAirNav = true;

      const isFixedOrSticky = (el) => {
        let node = el;
        let depth = 0;
        while (node && node !== document.body && depth < 3) {
          const pos = getComputedStyle(node).position;
          if (pos === 'fixed' || pos === 'sticky') return true;
          node = node.parentElement;
          depth++;
        }
        return false;
      };

      function findPanel() {
        const vw = window.innerWidth;
        const vh = window.innerHeight;
        const found = [];
        const nodes = document.body.getElementsByTagName('*');

        for (let i = 0; i < nodes.length; i++) {
          const el = nodes[i];
          if (!el.children || el.children.length < 2) continue;
          const r = el.getBoundingClientRect();
          if (!r || r.height < 30 || r.height > 150) continue;
          if (vh - r.bottom > 104) continue;
          if (r.width < vw * 0.7) continue;
          if (el.querySelector('input, textarea, [contenteditable="true"], video')) continue;

          let items = Array.from(el.querySelectorAll('a,button,[role="button"],[role="tab"],[role="link"],li'))
            .filter(k => { const b = k.getBoundingClientRect(); return b.height > 18 && b.width > 18; });
          if (items.length < 3) continue;

          let known = 0;
          items.forEach(k => {
            const t = ((k.textContent || '') + ' ' + (k.getAttribute('aria-label') || '')).toLowerCase();
            if (/чат|звон|контакт|настрой|профил|chat|call|contact|setting/.test(t)) known++;
          });

          found.push({
            el,
            items,
            known,
            sticky: isFixedOrSticky(el),
            score: known * 100 + (isFixedOrSticky(el) ? 60 : 0) + items.length * 5
          });
        }
        return found;
      }

      let applied = [];

      window.__maxAirClear = () => {
        applied.forEach(el => {
          el.style.removeProperty('visibility');
          el.style.removeProperty('pointer-events');
          el.removeAttribute('data-maxair-panel');
        });
        applied = [];
      };

      window.__maxAirFix = () => {
        if (window.location.pathname.indexOf('settings') >= 0) {
          window.__maxAirClear();
          return;
        }

        const panels = findPanel();
        if (!panels.length) {
          window.__maxAirClear();
          return;
        }

        panels.sort((a, b) => b.score - a.score);
        const best = panels[0];

        if (applied.indexOf(best.el) < 0) {
          window.__maxAirClear();
          best.el.setAttribute('data-maxair-panel', '1');
          best.el.style.setProperty('visibility', 'hidden', 'important');
          best.el.style.setProperty('pointer-events', 'none', 'important');
          applied = [best.el];

          let p = best.el.parentElement;
          let depth = 0;
          while (p && p !== document.body && depth < 3) {
            const pos = getComputedStyle(p).position;
            if (pos === 'fixed' || pos === 'absolute') {
              p.style.setProperty('visibility', 'hidden', 'important');
              applied.push(p);
              break;
            }
            p = p.parentElement;
            depth++;
          }
        }

        if (!document.getElementById('maxair-pad')) {
          const st = document.createElement('style');
          st.id = 'maxair-pad';
          st.textContent = '#app, body { padding-bottom: 104px !important; }';
          document.documentElement.appendChild(st);
        }
      };

      window.__maxAirFix();
      setInterval(window.__maxAirFix, 500);
      try {
        new MutationObserver(() => window.__maxAirFix())
          .observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ['style', 'class'] });
      } catch (e) {}
    })();
    """#

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) { }

    func loadIfNeeded() {
        guard webView.url == nil else { return }
        load()
    }

    func load() {
        failure = nil
        isLoading = true
        var request = URLRequest(url: tab.url)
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
                self?.webView.load(URLRequest(url: MAXWebSession.home))
                completion()
            }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        failure = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        webView.evaluateJavaScript(Self.navigationScript) { _, _ in }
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
                 forNavigationAction navigationAction: WKNavigationAction,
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

struct TabScreen: View {
    let tab: MAXTab

    @StateObject private var session: MAXWebSession
    @State private var showSettingsSheet = false

    init(tab: MAXTab) {
        self.tab = tab
        _session = StateObject(wrappedValue: MAXWebSession(tab: tab))
    }

    var body: some View {
        ZStack(alignment: .top) {
            MAXWebView(session: session)
                .ignoresSafeArea(.keyboard)

            if session.isLoading {
                ProgressBar(value: session.progress)
            }

            if let failure = session.failure {
                Color(.systemBackground).ignoresSafeArea()
                ConnectionView(text: failure) {
                    Haptics.tap()
                    session.reload()
                }
            }
        }
        .onAppear { session.loadIfNeeded() }
    }
}

private struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.clear)
                Capsule()
                    .fill(Theme.brand)
                    .frame(width: max(28, proxy.size.width * min(max(value, 0.04), 1)), height: 3)
                    .animation(.easeOut(duration: 0.25), value: value)
            }
        }
        .frame(height: 3)
        .frame(maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }
}

struct ConnectionView: View {
    let text: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accent)

            Text(text)
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("Проверьте интернет и попробуйте снова.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button(action: retry) {
                Text("Повторить")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Theme.brand, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(30)
        .frame(maxWidth: 320)
    }
}
