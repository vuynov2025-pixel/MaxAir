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

    var aliases: [String] {
        switch self {
        case .chats: return ["чаты", "чати", "chats", "сообщения"]
        case .calls: return ["звонки", "calls"]
        case .contacts: return ["контакты", "contacts", "люди"]
        case .settings: return ["настройки", "settings", "профиль", "profile"]
        }
    }

    var fallbackPath: String {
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
    @Published var detectedLabels: [String] = []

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

      const labelOf = (el) => {
        if (!el) return '';
        const own = (el.getAttribute('aria-label') || el.getAttribute('title') || '').trim();
        if (own) return own;
        const t = (el.textContent || '').replace(/\s+/g, ' ').trim();
        if (t) return t.slice(0, 20);
        const img = el.querySelector('img[alt]');
        return img ? (img.getAttribute('alt') || '').trim() : '';
      };

      function findBars() {
        const vw = window.innerWidth;
        const vh = window.innerHeight;
        const out = [];
        const nodes = document.body.getElementsByTagName('*');
        for (let i = 0; i < nodes.length; i++) {
          const el = nodes[i];
          if (el.hasAttribute('data-maxair-bar')) continue;
          if (el.children.length < 2) continue;
          const r = el.getBoundingClientRect();
          if (!r || r.height < 34 || r.height > 170) continue;
          if (r.width < vw * 0.6) continue;
          if (vh - r.bottom > 32) continue;
          if (el.querySelector('input, textarea, [contenteditable="true"], video')) continue;

          let items = Array.from(el.querySelectorAll('a,button,[role="button"],[role="link"],[role="tab"]'))
            .filter(k => { const b = k.getBoundingClientRect(); return b.width > 14 && b.height > 14; });
          if (items.length < 2) {
            items = Array.from(el.children).filter(k => {
              const b = k.getBoundingClientRect();
              return b.height >= 20 && b.width >= 20;
            });
          }
          if (items.length < 2) continue;

          let anchored = false;
          let node = el;
          let depth = 0;
          while (node && node !== document.body && depth < 6) {
            const pos = getComputedStyle(node).position;
            if (pos === 'fixed' || pos === 'sticky' || pos === 'absolute') { anchored = true; break; }
            node = node.parentElement;
            depth++;
          }

          const labels = items.map(labelOf);
          const known = labels.filter(t => t && ['чат','звон','контакт','настрой','профил','chat','call','contact','setting'].some(w => t.toLowerCase().indexOf(w) >= 0)).length;

          out.push({ el, items, labels, anchored, known, score: (anchored ? 120 : 0) + items.length * 12 + known * 60 - Math.abs(72 - r.height) });
        }
        return out;
      }

      let sig = '';
      window.__maxAirItems = [];

      window.__maxAirHide = () => {
        const bars = findBars();
        if (!bars.length) {
          if (sig !== '') { sig = ''; window.__maxAirItems = []; send({ labels: [] }); }
          return;
        }
        bars.sort((a, b) => b.score - a.score);
        const best = bars[0];

        const toHide = [best.el];
        let p = best.el.parentElement;
        let depth = 0;
        while (p && p !== document.body && depth < 4) {
          const r = p.getBoundingClientRect();
          const pos = getComputedStyle(p).position;
          if ((pos === 'fixed' || pos === 'absolute') && r.height <= 220 && r.width >= window.innerWidth * 0.6) {
            toHide.push(p);
          }
          p = p.parentElement;
          depth++;
        }

        toHide.forEach(el => {
          el.setAttribute('data-maxair-bar', '1');
          el.style.setProperty('visibility', 'hidden', 'important');
          el.style.setProperty('pointer-events', 'none', 'important');
        });

        if (!document.getElementById('maxair-pad')) {
          const st = document.createElement('style');
          st.id = 'maxair-pad';
          st.textContent = 'body{padding-bottom:96px !important;}';
          document.documentElement.appendChild(st);
        }

        window.__maxAirItems = best.items;
        const labels = best.labels.map(t => (t || '').trim());
        const next = labels.join('|');
        if (next !== sig) { sig = next; send({ labels: labels }); }
      };

      const fire = (target) => {
        const box = target.getBoundingClientRect();
        const x = box.left + Math.max(1, box.width / 2);
        const y = box.top + Math.max(1, box.height / 2);
        ['pointerover','pointerenter','pointerdown','mousedown','pointerup','mouseup','click'].forEach(type => {
          try {
            const ev = type.indexOf('pointer') === 0
              ? new PointerEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y, pointerId: 1, isPrimary: true, pointerType: 'touch' })
              : new MouseEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y });
            target.dispatchEvent(ev);
          } catch (e) {}
        });
      };

      window.__maxAirTapIndex = (index) => {
        const el = window.__maxAirItems[index];
        if (!el) return 'no-item';
        try {
          const inner = el.querySelector('a, button, [role="button"], [role="link"], [role="tab"]');
          fire(inner || el);
          return 'clicked';
        } catch (e) { return 'error'; }
      };

      window.__maxAirHide();
      setInterval(window.__maxAirHide, 600);
      try {
        new MutationObserver(() => window.__maxAirHide())
          .observe(document.documentElement, { childList: true, subtree: true });
      } catch (e) {}
    })();
    """#

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "maxair", let body = message.body as? [String: Any] else { return }
        let labels = body["labels"] as? [String] ?? []
        DispatchQueue.main.async { [weak self] in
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
        webView.evaluateJavaScript("window.__maxAirHide(); window.__maxAirTapIndex(\(indexFor(tab)))") { [weak self] result, _ in
            guard let self else { return }
            if (result as? String) != "clicked" {
                self.openByPath(tab)
            }
        }
    }

    private func indexFor(_ tab: MAXTab) -> Int {
        for (index, label) in detectedLabels.enumerated() {
            let lowered = label.lowercased()
            if tab.aliases.contains(where: { lowered.contains($0) }) {
                return index
            }
        }
        return tab.rawValue
    }

    private func openByPath(_ tab: MAXTab) {
        webView.evaluateJavaScript("location.assign('https://web.max.ru\(tab.fallbackPath)')") { _, _ in }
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
