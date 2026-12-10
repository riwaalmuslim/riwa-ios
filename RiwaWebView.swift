import SwiftUI
import WebKit
import WidgetKit
import UIKit

private final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

struct RiwaWebViewContainer: UIViewRepresentable {
    let urlString: String

    func makeCoordinator() -> Coordinator {
        Coordinator(urlString: urlString)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let controller = WKUserContentController()
        controller.add(WeakScriptHandler(context.coordinator), name: "riwaBridge")
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 7/255, green: 19/255, blue: 18/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.bounces = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 15_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 RiwaMuslimiOS/1.0"

        context.coordinator.webView = webView

        if let url = URL(string: urlString) {
            let req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 20)
            webView.load(req)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let urlString: String
        weak var webView: WKWebView?

        init(urlString: String) {
            self.urlString = urlString
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "riwaBridge",
                  let dict = message.body as? [String: Any],
                  let action = dict["action"] as? String else { return }
            let payload = dict["payload"] as? [String: Any] ?? [:]

            switch action {
            case "ready":
                Task { @MainActor in
                    if let price = await RiwaStoreKitManager.shared.fetchLocalizedPrice() {
                        self.sendIapResultToWeb(["status": "price", "priceLabel": price])
                    }
                }

            case "updateWidgets":
                if let json = payload["json"] as? String, !json.isEmpty {
                    RiwaSharedStorage.savePayload(json)
                    WidgetCenter.shared.reloadAllTimelines()
                }

            case "setMuezzin":
                if let path = payload["path"] as? String, !path.isEmpty {
                    RiwaSharedStorage.saveMuezzin(path)
                }

            case "instantNotification":
                let title = (payload["title"] as? String) ?? "🕌 رواء المسلم"
                let body = (payload["body"] as? String) ?? ""
                RiwaNotificationManager.shared.showInstant(title: title, body: body)

            case "delayedNotification":
                let title = (payload["title"] as? String) ?? "🕌 رواء المسلم"
                let body = (payload["body"] as? String) ?? ""
                let delayMs = (payload["delayMs"] as? Double) ?? 1000
                RiwaNotificationManager.shared.showDelayed(title: title, body: body, delayMs: delayMs)

            case "schedulePrayers":
                if let json = payload["json"] as? String {
                    RiwaNotificationManager.shared.schedulePrayers(jsonArrayString: json)
                }

            case "haptic":
                let style = (payload["style"] as? String) ?? "light"
                let gen = UIImpactFeedbackGenerator(style: style == "medium" ? .medium : .light)
                gen.impactOccurred()

            case "purchaseVip":
                let productId = (payload["productId"] as? String) ?? RiwaStoreKitManager.vipYearlyProductId
                Task { @MainActor in
                    let res = await RiwaStoreKitManager.shared.purchase(productId: productId)
                    self.sendIapResultToWeb(res)
                }

            case "restorePurchases":
                Task { @MainActor in
                    let res = await RiwaStoreKitManager.shared.restore()
                    self.sendIapResultToWeb(res)
                }

            default:
                break
            }
        }

        private func sendIapResultToWeb(_ result: [String: Any]) {
            guard let data = try? JSONSerialization.data(withJSONObject: result),
                  let jsonStr = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self.webView?.evaluateJavaScript("window.onAppleIapResult && window.onAppleIapResult(\(jsonStr));", completionHandler: nil)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let str = url.absoluteString
            if str.hasPrefix(urlString) ||
               str.contains("riwa-almuslim") ||
               str.contains("youtube.com/embed") ||
               str.hasPrefix("about:") ||
               str.hasPrefix("data:") ||
               str.hasPrefix("blob:") {
                decisionHandler(.allow)
                return
            }
            if navigationAction.navigationType == .linkActivated || str.hasPrefix("https://wa.me") || str.hasPrefix("mailto:") || str.hasPrefix("tel:") {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let offlineHtml = """
            <!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="UTF-8">
            <meta name="viewport" content="width=device-width,initial-scale=1.0,viewport-fit=cover">
            <style>
              body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;
              background:#071312;color:#fff;font-family:-apple-system,sans-serif;text-align:center;padding:24px;}
              .card{background:#0E2220;border:1.5px solid #C8A962;border-radius:24px;padding:28px;max-width:340px;}
              h2{color:#C8A962;margin:0 0 12px;}p{font-size:14px;color:#cbd5e1;line-height:1.8;}
              button{margin-top:16px;background:#C8A962;color:#071312;border:none;border-radius:14px;
              padding:12px 24px;font-weight:bold;font-size:14px;width:100%;}
            </style></head><body><div class="card">
              <h2>🕌 رواء المسلم</h2>
              <p>يرجى الاتصال بالإنترنت في المرة الأولى لتحميل المصحف والمواقيت والأذكار، وبعدها يعمل التطبيق معك بسلاسة.</p>
              <button onclick="location.href='\(urlString)'">إعادة المحاولة ↻</button>
            </div></body></html>
            """
            webView.loadHTMLString(offlineHtml, baseURL: URL(string: urlString))
        }

        private func topViewController() -> UIViewController? {
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return nil }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            return top
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            guard let vc = topViewController() else { completionHandler(); return }
            let alert = UIAlertController(title: "رواء المسلم", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "حسناً", style: .default) { _ in completionHandler() })
            vc.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            guard let vc = topViewController() else { completionHandler(false); return }
            let alert = UIAlertController(title: "تأكيد", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "إلغاء", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "نعم", style: .default) { _ in completionHandler(true) })
            vc.present(alert, animated: true)
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            guard let vc = topViewController() else { completionHandler(nil); return }
            let alert = UIAlertController(title: "رواء المسلم", message: prompt, preferredStyle: .alert)
            alert.addTextField { tf in tf.text = defaultText }
            alert.addAction(UIAlertAction(title: "إلغاء", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "موافق", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
            vc.present(alert, animated: true)
        }
    }
}
