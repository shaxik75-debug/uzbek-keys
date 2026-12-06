import UIKit
import WebKit
import EventKit
import QuickLook

/// Hosts the web app and provides native helpers to it through
/// window.webkit.messageHandlers.bolajon.postMessage({ id, action, ... }).
/// Answers come back as window.__bjNative(id, ok, message).
final class WebViewController: UIViewController, WKUIDelegate, WKNavigationDelegate,
                                WKScriptMessageHandler, QLPreviewControllerDataSource {
    private var webView: WKWebView!
    private let eventStore = EKEventStore()
    private var previewURL: URL?
    private static let background = UIColor(red: 0xF4 / 255, green: 0xF6 / 255, blue: 0xF8 / 255, alpha: 1)

    override func loadView() {
        let config = WKWebViewConfiguration()
        let www = Bundle.main.resourceURL!.appendingPathComponent("www", isDirectory: true)
        config.setURLSchemeHandler(BundleSchemeHandler(root: www), forURLScheme: "bolajon")
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        let controller = WKUserContentController()
        controller.add(WeakMessageHandler(self), name: "bolajon")
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = Self.background
        webView.scrollView.backgroundColor = Self.background
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        self.webView = webView
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: URL(string: "bolajon://app/index.html")!))
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }

    // MARK: Navigation: app pages stay inside, web links open in Safari

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }
        if ["bolajon", "about", "blob", "data"].contains(scheme) || navigationAction.targetFrame?.isMainFrame == false {
            decisionHandler(.allow)
            return
        }
        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            UIApplication.shared.open(url)
        }
        return nil
    }

    // MARK: alert() and confirm()

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: Self.cancelTitle, style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true)
    }

    private static var cancelTitle: String {
        let lang = Locale.preferredLanguages.first?.lowercased() ?? ""
        if lang.hasPrefix("ru") { return "Отмена" }
        if lang.hasPrefix("uz") { return "Bekor qilish" }
        return "Cancel"
    }

    // MARK: Messages from the web app

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let action = body["action"] as? String else { return }
        let id = (body["id"] as? NSNumber)?.intValue ?? 0
        switch action {
        case "share": share(body, id: id)
        case "preview": preview(body, id: id)
        case "addEvents": addEvents(body["events"] as? [[String: Any]] ?? [], id: id)
        default: reply(id, ok: false, message: "unknown action")
        }
    }

    private func reply(_ id: Int, ok: Bool, message: String = "") {
        let safe = message
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: " ")
        webView.evaluateJavaScript("window.__bjNative && window.__bjNative(\(id), \(ok), '\(safe)')", completionHandler: nil)
    }

    private func writeTempFile(_ body: [String: Any]) -> URL? {
        guard let base64 = body["base64"] as? String, let data = Data(base64Encoded: base64) else { return nil }
        var name = (body["name"] as? String) ?? "file"
        name = name.replacingOccurrences(of: "/", with: "-")
        if name.isEmpty { name = "file" }
        let ext = Self.fileExtension(for: body["mime"] as? String ?? "")
        if !ext.isEmpty && (name as NSString).pathExtension.lowercased() != ext {
            name = (name as NSString).deletingPathExtension + "." + ext
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent(name)
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    private static func fileExtension(for mime: String) -> String {
        switch mime.lowercased() {
        case "application/pdf": return "pdf"
        case "image/jpeg": return "jpg"
        case "image/png": return "png"
        case "application/json": return "json"
        case "text/calendar": return "ics"
        default: return ""
        }
    }

    private func share(_ body: [String: Any], id: Int) {
        guard let url = writeTempFile(body) else { return reply(id, ok: false, message: "file") }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 80, width: 1, height: 1)
        sheet.completionWithItemsHandler = { [weak self] _, completed, _, _ in
            self?.reply(id, ok: completed)
        }
        present(sheet, animated: true)
    }

    private func preview(_ body: [String: Any], id: Int) {
        guard let url = writeTempFile(body) else { return reply(id, ok: false, message: "file") }
        previewURL = url
        let controller = QLPreviewController()
        controller.dataSource = self
        present(controller, animated: true) { [weak self] in self?.reply(id, ok: true) }
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
        (previewURL ?? URL(fileURLWithPath: "/")) as NSURL
    }

    // MARK: Calendar reminders

    private func addEvents(_ events: [[String: Any]], id: Int) {
        let handler: (Bool, Error?) -> Void = { [weak self] granted, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard granted else { return self.reply(id, ok: false, message: "denied") }
                self.saveEvents(events, id: id)
            }
        }
        if #available(iOS 17.0, *) {
            eventStore.requestWriteOnlyAccessToEvents(completion: handler)
        } else {
            eventStore.requestAccess(to: .event, completion: handler)
        }
    }

    private func saveEvents(_ events: [[String: Any]], id: Int) {
        guard let calendar = eventStore.defaultCalendarForNewEvents else {
            return reply(id, ok: false, message: "no calendar")
        }
        var saved = 0
        for item in events {
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = item["title"] as? String ?? "Bolajon"
            event.notes = item["note"] as? String
            let startMs = (item["start"] as? NSNumber)?.doubleValue ?? Date().timeIntervalSince1970 * 1000
            let minutes = (item["minutes"] as? NSNumber)?.doubleValue ?? 15
            event.startDate = Date(timeIntervalSince1970: startMs / 1000)
            event.endDate = event.startDate.addingTimeInterval(minutes * 60)
            let alarms = (item["alarms"] as? [NSNumber]) ?? [0]
            for before in alarms {
                event.addAlarm(EKAlarm(relativeOffset: -before.doubleValue * 60))
            }
            if (item["repeatDaily"] as? NSNumber)?.boolValue == true {
                var end: EKRecurrenceEnd?
                if let until = item["until"] as? NSNumber {
                    end = EKRecurrenceEnd(end: Date(timeIntervalSince1970: until.doubleValue / 1000))
                }
                event.addRecurrenceRule(EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: end))
            }
            do {
                try eventStore.save(event, span: .futureEvents, commit: false)
                saved += 1
            } catch {
                continue
            }
        }
        do {
            try eventStore.commit()
        } catch {
            return reply(id, ok: false, message: error.localizedDescription)
        }
        reply(id, ok: saved > 0, message: String(saved))
    }
}

/// Avoids a retain cycle between WKUserContentController and the view controller.
final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
