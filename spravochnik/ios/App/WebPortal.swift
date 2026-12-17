import SwiftUI
import WebKit
import AVFoundation
import UserNotifications

// Веб-справочник Grand Pharm (чаты, новости, профиль со штрихкодом) внутри приложения.
// Страница открывается с сервера справочника в офисной сети, а приложение даёт ей то,
// чего нет у браузера по http: запись голосовых, яркость для штрихкода, звонки tel:, сохранение файлов.
enum Portal {
    static let key = "portalURL"
    static var url: String {
        get { UserDefaults.standard.string(forKey: key) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
    static func normalized(_ s: String) -> URL? {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        if !t.lowercased().hasPrefix("http://") && !t.lowercased().hasPrefix("https://") {
            // адрес Tailscale (*.ts.net) работает только по https без порта
            let host = t.split(separator: "/").first.map(String.init)?.lowercased() ?? ""
            t = (host.hasSuffix(".ts.net") ? "https://" : "http://") + t
        }
        guard var c = URLComponents(string: t), c.host != nil else { return nil }
        if c.port == nil && c.scheme == "http" { c.port = 8800 }
        if c.path.isEmpty { c.path = "/" }
        return c.url
    }
}

struct PortalScreen: View {
    let url: URL
    var onSettings: () -> Void
    @State private var failed: String?
    @State private var reloadToken = 0

    var body: some View {
        ZStack {
            Color(hex: 0x0D1B26).ignoresSafeArea()
            PortalWebView(url: url, reloadToken: reloadToken, failed: $failed)
                .ignoresSafeArea(.container, edges: .bottom)
            if let f = failed {
                VStack(spacing: 14) {
                    Image("Logo").resizable().scaledToFit().frame(width: 64, height: 64)
                    Text("Нет связи со справочником").font(.title3.bold()).foregroundStyle(Theme.text)
                    Text(f).font(.footnote).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                    Text("Справочник работает в офисной сети: подключитесь к офисному Wi-Fi или VPN.")
                        .font(.footnote).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                    Button { failed = nil; reloadToken += 1 } label: { Label("Повторить", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button { onSettings() } label: { Label("Адрес сервера и старый справочник", systemImage: "gearshape").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                }
                .padding(28)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
                .padding(24)
            }
        }
    }
}

struct PortalWebView: UIViewRepresentable {
    let url: URL
    let reloadToken: Int
    @Binding var failed: String?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.websiteDataStore = .default()
        cfg.userContentController.add(WeakHandler(context.coordinator), name: "gp")
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = UIColor(red: 0.05, green: 0.106, blue: 0.149, alpha: 1)
        wv.scrollView.backgroundColor = wv.backgroundColor
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        // экран не увеличивается: ни щипком, ни двойным касанием, ни при вводе текста
        wv.scrollView.minimumZoomScale = 1
        wv.scrollView.maximumZoomScale = 1
        wv.scrollView.bouncesZoom = false
        let noZoom = WKUserScript(source: "(function(){var m=document.querySelector('meta[name=viewport]');var c='width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover';if(m){m.setAttribute('content',c)}else{m=document.createElement('meta');m.name='viewport';m.content=c;document.head.appendChild(m)}})();", injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        cfg.userContentController.addUserScript(noZoom)
        wv.allowsBackForwardNavigationGestures = false
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        let rc = UIRefreshControl()
        rc.addTarget(context.coordinator, action: #selector(Coordinator.pull(_:)), for: .valueChanged)
        wv.scrollView.refreshControl = rc
        context.coordinator.web = wv
        context.coordinator.lastToken = reloadToken
        wv.load(URLRequest(url: url))
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.lastToken != reloadToken || context.coordinator.loadedURL != url {
            context.coordinator.lastToken = reloadToken
            context.coordinator.loadedURL = url
            wv.load(URLRequest(url: url))
        }
    }

    final class WeakHandler: NSObject, WKScriptMessageHandler {
        weak var target: Coordinator?
        init(_ t: Coordinator) { target = t }
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { target?.userContentController(c, didReceive: m) }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKDownloadDelegate, AVAudioRecorderDelegate {
        var parent: PortalWebView
        weak var web: WKWebView?
        var lastToken = 0
        var loadedURL: URL?
        var recorder: AVAudioRecorder?
        var recStart = Date()
        var savedBrightness: CGFloat?
        var downloads: [WKDownload: URL] = [:]

        init(_ p: PortalWebView) { parent = p; loadedURL = p.url }

        @objc func pull(_ rc: UIRefreshControl) { web?.reload(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { rc.endRefreshing() } }

        // ----- навигация -----
        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = a.request.url else { return decisionHandler(.allow) }
            let s = (u.scheme ?? "").lowercased()
            if ["tel", "mailto", "sms", "tg"].contains(s) { UIApplication.shared.open(u); return decisionHandler(.cancel) }
            if (s == "http" || s == "https"), let host = u.host, host != parent.url.host, a.targetFrame?.isMainFrame ?? true {
                UIApplication.shared.open(u); return decisionHandler(.cancel)
            }
            decisionHandler(a.shouldPerformDownload ? .download : .allow)
        }

        func webView(_ w: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if let h = r.response as? HTTPURLResponse,
               let cd = h.value(forHTTPHeaderField: "Content-Disposition"), cd.lowercased().contains("attachment") {
                return decisionHandler(.download)
            }
            decisionHandler(r.canShowMIMEType ? .allow : .download)
        }

        func webView(_ w: WKWebView, navigationAction: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self }
        func webView(_ w: WKWebView, navigationResponse: WKNavigationResponse, didBecome d: WKDownload) { d.delegate = self }

        func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let dest = dir.appendingPathComponent(suggestedFilename.isEmpty ? "file" : suggestedFilename)
            downloads[d] = dest
            completionHandler(dest)
        }

        func downloadDidFinish(_ d: WKDownload) {
            guard let f = downloads.removeValue(forKey: d) else { return }
            DispatchQueue.main.async { self.share(f) }
        }

        func download(_ d: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            downloads.removeValue(forKey: d)
            toast("Файл не скачался: \(error.localizedDescription)")
        }

        func share(_ f: URL) {
            guard let vc = web?.window?.rootViewController else { return }
            var top = vc; while let p = top.presentedViewController { top = p }
            let a = UIActivityViewController(activityItems: [f], applicationActivities: nil)
            a.popoverPresentationController?.sourceView = web
            top.present(a, animated: true)
        }

        func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
            w.scrollView.pinchGestureRecognizer?.isEnabled = false
            w.scrollView.setZoomScale(1, animated: false)
            DispatchQueue.main.async { self.parent.failed = nil }
        }
        func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { fail(e) }
        func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { fail(e) }
        func fail(_ e: Error) {
            let ns = e as NSError
            if ns.code == NSURLErrorCancelled || ns.code == 102 { return }   // 102 — загрузка ушла в скачивание
            DispatchQueue.main.async { self.parent.failed = "\(ns.localizedDescription)\n\(self.parent.url.absoluteString)" }
        }
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

        // window.open / target=_blank — открыть в этом же окне
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url { w.load(URLRequest(url: u)) }
            return nil
        }
        // камера и микрофон для страницы — без повторных вопросов
        func webView(_ w: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host == parent.url.host ? .grant : .prompt)
        }
        func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping () -> Void) {
            toast(m); completionHandler()
        }

        // ----- мост для страницы: window.webkit.messageHandlers.gp.postMessage({cmd: ...}) -----
        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard m.frameInfo.securityOrigin.host == parent.url.host, let d = m.body as? [String: Any], let cmd = d["cmd"] as? String else { return }
            switch cmd {
            case "rec": (d["on"] as? Bool ?? false) ? startRec() : stopRec()
            case "bright":
                if d["on"] as? Bool ?? false {
                    if savedBrightness == nil { savedBrightness = UIScreen.main.brightness }
                    UIScreen.main.brightness = 1
                } else if let b = savedBrightness { UIScreen.main.brightness = b; savedBrightness = nil }
            case "badge":
                let n = d["n"] as? Int ?? 0
                UNUserNotificationCenter.current().requestAuthorization(options: [.badge]) { ok, _ in
                    if ok { UNUserNotificationCenter.current().setBadgeCount(n) }
                }
            default: break
            }
        }

        func startRec() {
            AVAudioApplication.requestRecordPermission { ok in
                DispatchQueue.main.async {
                    guard ok else { self.toast("Разрешите доступ к микрофону: Настройки → Справочник → Микрофон"); self.js("window.gpNativeRec && window.gpNativeRec('', 'audio/mp4', 0)"); return }
                    do {
                        let s = AVAudioSession.sharedInstance()
                        try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
                        try s.setActive(true)
                        let f = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).m4a")
                        let r = try AVAudioRecorder(url: f, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 22050, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32000])
                        r.delegate = self
                        r.record()
                        self.recorder = r; self.recStart = Date()
                    } catch { self.toast("Не удалось начать запись: \(error.localizedDescription)") }
                }
            }
        }

        func stopRec() {
            guard let r = recorder else { return }
            let dur = Date().timeIntervalSince(recStart)
            r.stop(); recorder = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            guard let data = try? Data(contentsOf: r.url) else { return }
            try? FileManager.default.removeItem(at: r.url)
            js("window.gpNativeRec && window.gpNativeRec('\(data.base64EncodedString())', 'audio/mp4', \(String(format: "%.1f", dur)))")
        }

        func js(_ s: String) { web?.evaluateJavaScript(s, completionHandler: nil) }
        func toast(_ s: String) {
            let q = s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'").replacingOccurrences(of: "\n", with: " ")
            js("(function(){var t=document.getElementById('toast');if(t){t.textContent='\(q)';t.className='toast on bad';setTimeout(function(){t.className='toast'},4000)}})()")
        }
    }
}

// Экран адреса сервера: первый запуск и настройки
struct PortalSetupView: View {
    @Binding var address: String
    var onOpen: (URL) -> Void
    var onOld: () -> Void
    @State private var text = ""
    @State private var error = ""

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image("Logo").resizable().scaledToFit().frame(width: 72, height: 72)
                Text("Grand Pharm").font(.title.bold()).foregroundStyle(Theme.text)
                Text("Справочник, чаты, новости и пропуск в столовую").font(.subheadline).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Адрес справочника").font(.caption).foregroundStyle(Theme.text2)
                    TextField("например 192.168.1.20:8800", text: $text)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .padding(12).background(Theme.card, in: RoundedRectangle(cornerRadius: 12)).foregroundStyle(Theme.text)
                    if !error.isEmpty { Text(error).font(.caption).foregroundStyle(.red) }
                    Text("Адрес даёт IT-отдел. Работает в офисной сети или по VPN.").font(.caption).foregroundStyle(Theme.text3)
                }
                Button {
                    guard let u = Portal.normalized(text) else { error = "Введите адрес, например 192.168.1.20:8800"; return }
                    address = text; Portal.url = text; onOpen(u)
                } label: { Text("Открыть").frame(maxWidth: .infinity).padding(.vertical, 6) }
                    .buttonStyle(.borderedProminent)
                Button("Старый справочник (прямо к АТС)", action: onOld).font(.footnote).foregroundStyle(Theme.text2)
            }
            .padding(28)
        }
        .onAppear { text = address }
    }
}
