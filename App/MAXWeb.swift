import SwiftUI
import WebKit
import UIKit

enum MAXTab: Int, CaseIterable, Identifiable {
    case chats, calls, contacts, settings

    var id: Int { rawValue }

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

    var fallbackPath: String? {
        switch self {
        case .chats: return "/"
        case .calls: return "/calls"
        case .contacts: return "/contacts"
        case .settings: return "/settings"
        }
    }
}

final class MAXWebSession: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    static let shared = MAXWebSession()
    static let home = URL(string: "https://web.max.ru/")!

    static let safariUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1"

    @Published var progress: Double = 0
    @Published var isLoading = false
    @Published var failure: String?
    @Published var serverBarHidden = false
    @Published var detectedLabels: [String] = []
    @Published var activeTab: MAXTab = .chats

    let webView: WKWebView
    private var progressObservation: NSKeyValueObservation?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.websiteDataStore = .default()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let controller = WKUserContentController()
        controller.addUserScript(WKUserScript(
            source: MAXWebSession.bootstrapScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        configuration.userContentController = controller

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        controller.add(self, name: "maxair")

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

    static let bootstrapScript = #"""
    (() => {
      if (window.__maxAirInit) { window.__maxAirHide(); return; }
      window.__maxAirInit = true;

      const send = (payload) => {
        try { window.webkit.messageHandlers.maxair.postMessage(payload); } catch (e) {}
      };

      const WORDS = ['чаты', 'звонки', 'контакты', 'настройки', 'chats', 'calls', 'contacts', 'settings'];

      const clickable = (el) => {
        if (!el) return null;
        let node = el;
        let depth = 0;
        while (node && node !== document.body && depth < 10) {
          const tag = node.tagName;
          const role = node.getAttribute('role');
          if (tag === 'A' || tag === 'BUTTON' || role === 'button' || role === 'link' || role === 'tab' || node.tabIndex >= 0) {
            return node;
          }
          node = node.parentElement;
          depth++;
        }
        return null;
      };

      function findBar() {
        const vh = window.innerHeight;
        const nodes = document.body.getElementsByTagName('*');
        let best = null;
        for (let i = 0; i < nodes.length; i++) {
          const el = nodes[i];
          if (el.children.length < 3) continue;
          const r = el.getBoundingClientRect();
          if (!r || r.height < 34 || r.height > 150) continue;
          if (r.width < window.innerWidth * 0.6) continue;
          if (r.bottom < vh - 26) continue;
          if (el.querySelector('input, textarea, [contenteditable="true"]')) continue;
          const kids = Array.from(el.querySelectorAll('a,button,[role="button"],[role="link"],[role="tab"]'))
            .filter(k => { const b = k.getBoundingClientRect(); return b.width > 14 && b.height > 14; });
          if (kids.length < 3) continue;
          const texts = kids.map(k => (k.textContent || '').trim().toLowerCase()).filter(Boolean);
          const hits = texts.filter(t => WORDS.some(w => t.indexOf(w) >= 0)).length;
          if (hits < 1) continue;
          const score = hits * 100 + kids.length;
          if (!best || score > best.score) best = { el, kids, score, hits };
        }
        return best;
      }

      let lastSig = '';
      let lastEl = null;

      window.__maxAirHide = () => {
        const bar = findBar();
        if (!bar) {
          if (lastSig !== '') { lastSig = ''; send({ hidden: false, labels: [] }); }
          return;
        }
        lastEl = bar.el;
        bar.el.style.setProperty('visibility', 'hidden', 'important');
        bar.el.style.setProperty('pointer-events', 'none', 'important');

        if (!document.getElementById('maxair-pad')) {
          const st = document.createElement('style');
          st.id = 'maxair-pad';
          st.textContent = 'body{padding-bottom:104px !important;}';
          document.documentElement.appendChild(st);
        }

        const labels = bar.kids.map(k => (k.textContent || '').trim()).filter(Boolean);
        const sig = labels.join('|');
        if (sig !== lastSig) { lastSig = sig; send({ hidden: true, labels: labels }); }
      };

      window.__maxAirTap = (label) => {
        const want = (label || '').trim().toLowerCase();
        const nodes = document.body.getElementsByTagName('*');
        const matches = [];
        for (let i = 0; i < nodes.length; i++) {
          const t = (nodes[i].textContent || '').trim().toLowerCase();
          if (t === want) matches.push(nodes[i]);
        }
        for (const m of matches) {
          const target = clickable(m);
          if (!target) continue;
          try {
            const box = target.getBoundingClientRect();
            const x = box.left + box.width / 2;
            const y = box.top + box.height / 2;
            ['pointerover','pointerenter','pointerdown','mousedown','pointerup','mouseup','click'].forEach(type => {
              const ev = type.startsWith('pointer')
                ? new PointerEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y })
                : new MouseEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y });
              target.dispatchEvent(ev);
            });
            return 'clicked';
          } catch (e) {}
        }
        return 'not-found';
      };

      window.__maxAirHide();
      setInterval(window.__maxAirHide, 800);
      try {
        new MutationObserver(() => window.__maxAirHide())
          .observe(document.documentElement, { childList: true, subtree: true });
      } catch (e) {}
    })();
    """#

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "maxair", let body = message.body as? [String: Any] else { return }
        let hidden = body["hidden"] as? Bool ?? false
        let labels = body["labels"] as? [String] ?? []
        DispatchQueue.main.async { [weak self] in
            self?.serverBarHidden = hidden
            self?.detectedLabels = labels
        }
    }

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

    func tap(_ tab: MAXTab) {
        activeTab = tab
        webView.evaluateJavaScript("window.__maxAirHide(); window.__maxAirTap('\(tab.title)')") { [weak self] result, _ in
            guard let self else { return }
            if (result as? String) == "not-found" {
                self.openByPath(tab)
            }
        }
    }

    private func openByPath(_ tab: MAXTab) {
        guard let path = tab.fallbackPath else { return }
        webView.evaluateJavaScript("location.assign('https://web.max.ru\(path)')") { _, _ in }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        failure = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        webView.evaluateJavaScript(Self.bootstrapScript) { _, _ in }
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
