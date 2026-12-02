// Uzbek Keys for Mac — a menu bar app that types the new Uzbek Latin letters while you write.
// o' -> ö, g' -> ğ, sh -> ş, ch -> ç (and capitals); aa / vv / rr + space -> phrases.
// Backspace right after a replacement brings back what was typed. Ctrl+Option+U switches it off / on.
// Built by .github/workflows/macos.yml (it puts the version in place of @@VERSION@@). by işax
import Cocoa
import ApplicationServices

let appVersion = "@@VERSION@@"
let releaseBase = "https://github.com/shaxik75-debug/uzbek-keys/releases/download/macos/"
let ownEventMark: Int64 = 0x555A4B          // marks the key presses this app sends itself

// MARK: - Settings

enum Prefs {
    static let d = UserDefaults.standard
    static var enabled: Bool {
        get { d.object(forKey: "enabled") as? Bool ?? true }
        set { d.set(newValue, forKey: "enabled") }
    }
    static var phrases: Bool {
        get { d.object(forKey: "phrases") as? Bool ?? true }
        set { d.set(newValue, forKey: "phrases") }
    }
    static var lastVersion: String? {
        get { d.string(forKey: "lastVersion") }
        set { d.set(newValue, forKey: "lastVersion") }
    }
}

// MARK: - Typing engine (keyboard event tap)

final class Engine {
    var tap: CFMachPort?
    var buffer: [Character] = []
    var undo: (inserted: String, original: String)?
    var frontExcluded = false
    var onToggle: (() -> Void)?

    /// Terminals and code editors: nothing is replaced there (as on Windows).
    static let excludedApps: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "com.microsoft.VSCode", "com.apple.dt.Xcode",
        "dev.warp.Warp-Stable", "com.sublimetext.4", "com.sublimetext.3"
    ]

    static let phraseTable: [String: String] = [
        "aa": "Assalomu Alaykum", "Aa": "Assalomu Alaykum", "AA": "Assalomu Alaykum",
        "vv": "Va Alaykum Assalom", "Vv": "Va Alaykum Assalom", "VV": "Va Alaykum Assalom",
        "rr": "Rahmat", "Rr": "Rahmat", "RR": "Rahmat"
    ]

    func reset() {
        buffer.removeAll()
        undo = nil
    }

    func appChanged(_ bundleID: String?) {
        let id = bundleID ?? ""
        frontExcluded = Engine.excludedApps.contains(id) || id.hasPrefix("com.jetbrains.")
        reset()
    }

    /// Starts listening to the keyboard. Needs the Accessibility permission.
    func start() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        var mask: CGEventMask = 0
        for t in types { mask |= CGEventMask(1) << CGEventMask(t.rawValue) }
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: mask,
                                        callback: engineCallback, userInfo: me) else { return false }
        tap = t
        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    private func isEndChar(_ c: Character) -> Bool {
        return " \r\n\t-()[]{}':;\"/\\,.?!".contains(c)
    }

    private func replacement(after p: Character, typed c: Character) -> String? {
        if c == "'" || c == "\u{2019}" {
            switch p {
            case "o": return "ö"
            case "O": return "Ö"
            case "g": return "ğ"
            case "G": return "Ğ"
            default: return nil
            }
        }
        if c == "h" {
            switch p {
            case "s": return "ş"
            case "S": return "Ş"
            case "c": return "ç"
            case "C": return "Ç"
            default: return nil
            }
        }
        if c == "H" {
            switch p {
            case "S": return "Ş"
            case "C": return "Ç"
            default: return nil
            }
        }
        return nil
    }

    /// aa, Aa, AA (as a whole word) right before the cursor.
    private func phraseBefore() -> (typed: String, phrase: String)? {
        let n = buffer.count
        guard n >= 2 else { return nil }
        if n >= 3 {
            let z = buffer[n - 3]
            if z.isLetter || z.isNumber { return nil }
        }
        let typed = String([buffer[n - 2], buffer[n - 1]])
        guard let phrase = Engine.phraseTable[typed] else { return nil }
        return (typed, phrase)
    }

    private func bufferEnds(with s: String) -> Bool {
        let a = Array(s)
        return buffer.count >= a.count && Array(buffer.suffix(a.count)) == a
    }

    private func remember(_ s: String) {
        buffer.append(contentsOf: s)
        if buffer.count > 40 { buffer.removeFirst(buffer.count - 40) }
    }

    /// Sends Backspace a few times, then the text, then (optionally) Return.
    private func send(backspaces: Int, text: String, thenReturn: Bool = false) {
        let src = CGEventSource(stateID: .privateState)
        func post(_ e: CGEvent?) {
            guard let e = e else { return }
            e.flags = []
            e.setIntegerValueField(.eventSourceUserData, value: ownEventMark)
            e.post(tap: .cgSessionEventTap)
        }
        func key(_ code: CGKeyCode) {
            post(CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true))
            post(CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false))
        }
        for _ in 0..<backspaces { key(51) }
        let units = Array(text.utf16)
        var i = 0
        while i < units.count {
            let chunk = Array(units[i..<min(i + 16, units.count)])
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
                e?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                post(e)
            }
            i += 16
        }
        if thenReturn { key(36) }
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return pass
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            reset()                                  // the cursor may have moved
            return pass
        case .keyDown:
            break
        default:
            return pass
        }
        if event.getIntegerValueField(.eventSourceUserData) == ownEventMark { return pass }

        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        // Ctrl+Option+U: switch off / on.
        if code == 32 && flags.contains(.maskControl) && flags.contains(.maskAlternate) {
            DispatchQueue.main.async { [weak self] in self?.onToggle?() }
            return nil
        }
        if flags.contains(.maskCommand) || flags.contains(.maskControl) {
            reset()
            return pass
        }

        // Backspace: right after a replacement it brings back what was typed.
        if code == 51 {
            if Prefs.enabled, !frontExcluded, let u = undo, bufferEnds(with: u.inserted) {
                undo = nil
                buffer.removeLast(Array(u.inserted).count)
                remember(u.original)
                send(backspaces: Array(u.inserted).count, text: u.original)
                return nil
            }
            undo = nil
            if !buffer.isEmpty { buffer.removeLast() }
            return pass
        }
        // Arrows, Home / End, Page Up / Down, Escape, forward delete: the cursor moves.
        if [123, 124, 125, 126, 115, 119, 116, 121, 53, 117].contains(code) {
            reset()
            return pass
        }

        var length = 0
        var units = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &units)
        guard length > 0 else { return pass }
        let typed = String(utf16CodeUnits: units, count: length)
        guard typed.count == 1, let c = typed.first else {
            reset()
            return pass
        }
        undo = nil

        guard Prefs.enabled, !frontExcluded else {
            remember(String(c))
            return pass
        }

        if let p = buffer.last, let rep = replacement(after: p, typed: c) {
            buffer.removeLast()
            remember(rep)
            undo = (rep, String(p) + String(c))
            send(backspaces: 1, text: rep)
            return nil
        }

        if Prefs.phrases && isEndChar(c), let found = phraseBefore() {
            let abbr = found.typed
            let phrase = found.phrase
            buffer.removeLast(abbr.count)
            let isReturn = c == "\r" || c == "\n"
            remember(phrase + (isReturn ? "\n" : String(c)))
            send(backspaces: abbr.count, text: isReturn ? phrase : phrase + String(c), thenReturn: isReturn)
            return nil
        }

        remember(c == "\r" ? "\n" : String(c))
        return pass
    }
}

let engineCallback: CGEventTapCallBack = { _, type, event, refcon in
    guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
    let engine = Unmanaged<Engine>.fromOpaque(refcon).takeUnretainedValue()
    return engine.handle(type, event)
}

// MARK: - Version helpers

func versionCompare(_ a: String, _ b: String) -> Int {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }
    let y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0
        let q = i < y.count ? y[i] : 0
        if p != q { return p > q ? 1 : -1 }
    }
    return 0
}

// MARK: - App (menu bar)

final class AppDelegate: NSObject, NSApplicationDelegate {
    let engine = Engine()
    var statusItem: NSStatusItem!
    let enabledItem = NSMenuItem(title: "Yoqilgan / Включено (⌃⌥U)", action: #selector(AppDelegate.toggleEnabled), keyEquivalent: "")
    let phrasesItem = NSMenuItem(title: "Tezkor iboralar / Быстрые фразы (aa, vv, rr)", action: #selector(AppDelegate.togglePhrases), keyEquivalent: "")
    let loginItem = NSMenuItem(title: "Kompyuter yoqilganda işga tuşiş / Запускать при входе", action: #selector(AppDelegate.toggleLogin), keyEquivalent: "")
    var permissionTimer: Timer?
    var updating = false

    let helpText = """
    Odatdagidek yozing — harflar özi almaşadi.
    Пишите как обычно — буквы меняются сами.

    o'  →  ö          g'  →  ğ
    sh  →  ş          ch  →  ç
    aa + probel / пробел  →  Assalomu Alaykum
    vv + probel / пробел  →  Va Alaykum Assalom
    rr + probel / пробел  →  Rahmat
    (Aa, AA ham işlaydi / работают и Aa, AA)

    ⌫ darhol bossangiz — almaşiş bekor böladi.
    ⌫ сразу после замены — вернуть как было (например, для английского «sh»).

    Ctrl+Option+U yoki menyudagi öğ — öçiriş / yoqiş.
    Ctrl+Option+U или значок öğ в строке меню — выключить / включить.

    Terminal va kod muharrirlarida almaşmaydi.
    В терминалах и редакторах кода замена не работает.

    Yangilanişlar özi örnatiladi. / Обновления ставятся сами.

    by işax
    """

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        let title = NSMenuItem(title: "Uzbek Keys \(appVersion) — by işax", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())
        for item in [enabledItem, phrasesItem] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Qanday foydalaniş / Инструкция", action: #selector(showHelp), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Yangiliklar / Что нового", action: #selector(showWhatsNew), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Yangilanişni tekşiriş / Проверить обновления", action: #selector(checkNow), keyEquivalent: "").target = self
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Çiqiş / Выход", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        engine.onToggle = { [weak self] in self?.toggleEnabled() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.engine.appChanged(app?.bundleIdentifier)
        }
        engine.appChanged(NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        refreshMenu()

        // First start: instructions. After an update: what is new.
        let last = Prefs.lastVersion
        Prefs.lastVersion = appVersion
        if last == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showHelp() }
        } else if last != appVersion {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showWhatsNew() }
        }

        startEngine()

        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.checkUpdate(manual: false) }
        Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            self?.checkUpdate(manual: false)
        }
    }

    // MARK: Permission

    func startEngine() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        if AXIsProcessTrustedWithOptions([key: true] as CFDictionary) && engine.start() {
            refreshMenu()
            return
        }
        alert("Ruxsat kerak / Нужно разрешение",
              "Harflarni almaştiriş uçun Uzbek Keys ga ruxsat bering:\nTizim sozlamalari → Maxfiylik va xavfsizlik → Universal kiriş (Accessibility) → Uzbek Keys ni yoqing.\n\nЧтобы заменять буквы, разрешите Uzbek Keys управлять компьютером:\nСистемные настройки → Конфиденциальность и безопасность → Универсальный доступ → включите Uzbek Keys.\n\nRuxsatdan keyin özi işlaydi. / После этого программа заработает сама.")
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            if AXIsProcessTrusted() && self.engine.start() {
                t.invalidate()
                self.refreshMenu()
            }
        }
    }

    // MARK: Menu

    func refreshMenu() {
        let on = Prefs.enabled && engine.tap != nil
        enabledItem.state = Prefs.enabled ? .on : .off
        phrasesItem.state = Prefs.phrases ? .on : .off
        loginItem.state = FileManager.default.fileExists(atPath: launchAgentPath) ? .on : .off
        if let b = statusItem.button {
            let color: NSColor = on ? .labelColor : .tertiaryLabelColor
            b.attributedTitle = NSAttributedString(string: "öğ", attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: color
            ])
            b.toolTip = on ? "Uzbek Keys — yoqilgan / включено" : "Uzbek Keys — öçiq / выключено"
        }
    }

    @objc func toggleEnabled() {
        Prefs.enabled.toggle()
        engine.reset()
        refreshMenu()
    }

    @objc func togglePhrases() {
        Prefs.phrases.toggle()
        refreshMenu()
    }

    var launchAgentPath: String {
        NSHomeDirectory() + "/Library/LaunchAgents/uz.uzbekkeys.mac.plist"
    }

    @objc func toggleLogin() {
        let path = launchAgentPath
        if FileManager.default.fileExists(atPath: path) {
            try? FileManager.default.removeItem(atPath: path)
        } else {
            let plist: [String: Any] = [
                "Label": "uz.uzbekkeys.mac",
                "ProgramArguments": ["/usr/bin/open", "-a", Bundle.main.bundlePath],
                "RunAtLoad": true
            ]
            try? FileManager.default.createDirectory(atPath: NSHomeDirectory() + "/Library/LaunchAgents",
                                                     withIntermediateDirectories: true)
            _ = (plist as NSDictionary).write(toFile: path, atomically: true)
        }
        refreshMenu()
    }

    func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    @objc func showHelp() {
        alert("Uzbek Keys \(appVersion) — by işax", helpText)
    }

    @objc func showWhatsNew() {
        var text = "Yangiliklar yöq. / Нет описания изменений."
        if let url = Bundle.main.url(forResource: "whatsnew", withExtension: "txt"),
           let s = try? String(contentsOf: url, encoding: .utf8), !s.isEmpty {
            text = s
        }
        alert("Uzbek Keys \(appVersion) — Yangiliklar / Что нового", text)
    }

    // MARK: Updates

    @objc func checkNow() { checkUpdate(manual: true) }

    func checkUpdate(manual: Bool) {
        guard !updating, let url = URL(string: releaseBase + "version.txt") else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let remote = String(data: data ?? Data(), encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !remote.isEmpty, remote.allSatisfy({ $0.isNumber || $0 == "." }) else {
                    if manual { self.alert("Uzbek Keys", "Yangilaniş serveriga ulanib bölmadi.\nНе удалось связаться с сервером обновлений.") }
                    return
                }
                guard versionCompare(remote, appVersion) > 0 else {
                    if manual { self.alert("Uzbek Keys", "Sizda eng yangi versiya (\(appVersion)).\nУ вас самая новая версия (\(appVersion)).") }
                    return
                }
                self.downloadUpdate(remote, manual: manual)
            }
        }.resume()
    }

    func downloadUpdate(_ version: String, manual: Bool) {
        guard let url = URL(string: releaseBase + "UzbekKeys-mac.zip") else { return }
        updating = true
        URLSession.shared.downloadTask(with: url) { [weak self] file, _, _ in
            guard let self = self else { return }
            let fm = FileManager.default
            let dir = fm.temporaryDirectory.appendingPathComponent("uzbekkeys-update-\(UUID().uuidString)")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let zip = dir.appendingPathComponent("update.zip")
            var ok = false
            if let file = file, (try? fm.moveItem(at: file, to: zip)) != nil {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                p.arguments = ["-x", "-k", zip.path, dir.path]
                if (try? p.run()) != nil {
                    p.waitUntilExit()
                    ok = p.terminationStatus == 0 && fm.fileExists(atPath: dir.appendingPathComponent("Uzbek Keys.app").path)
                }
            }
            DispatchQueue.main.async {
                self.updating = false
                guard ok else {
                    if manual { self.alert("Uzbek Keys", "Yangilanişni yuklab bölmadi.\nНе удалось скачать обновление.") }
                    return
                }
                self.install(dir.appendingPathComponent("Uzbek Keys.app").path, scratch: dir.path)
            }
        }.resume()
    }

    /// Replaces this app with the new one after it quits, then starts the new one.
    func install(_ newApp: String, scratch: String) {
        let current = Bundle.main.bundlePath
        let pid = ProcessInfo.processInfo.processIdentifier
        func q(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
        let script = """
        #!/bin/bash
        while kill -0 \(pid) 2>/dev/null; do sleep 0.3; done
        rm -rf \(q(current))
        mv \(q(newApp)) \(q(current))
        xattr -dr com.apple.quarantine \(q(current)) 2>/dev/null
        open \(q(current))
        rm -rf \(q(scratch))
        """
        let path = scratch + "/update.sh"
        do {
            try script.write(toFile: path, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/bash")
            p.arguments = [path]
            try p.run()
        } catch {
            return
        }
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
_ = app.setActivationPolicy(.accessory)
app.run()
