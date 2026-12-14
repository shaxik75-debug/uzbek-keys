import UIKit
import UIKit.UIGestureRecognizerSubclass
import AudioToolbox
import AVFoundation

/// Uzbek Keys keyboard for iPhone, laid out and behaving like the Apple keyboard (iOS 26 look). by işax
/// Keyboards: Yangi lotin (o' -> ö, g' -> ğ, sh -> ş, ch -> ç), Oʻzbekcha (o' -> oʻ, g' -> gʻ),
/// Ўзбекча (Cyrillic), Русский, English; the flag key switches between the ones turned on in ⚙.
/// aa / Aa / AA -> "Assalomu Alaykum", vv -> "Va Alaykum Assalom", rr -> "Rahmat" (Cyrillic: аа, вв, рр).
/// Backspace right after a replacement brings back what was typed; the space bar shows the last replacement.
/// Word suggestions, emoji panel, settings (⚙): keyboards, key colour / shape / height / weight, volume, theme.
/// Apple-like behaviour: key popups, fast typing with several fingers, long-press alternates,
/// double space = ". ", hold space and slide to move the cursor, hold 123 and slide to a symbol.

// MARK: - Settings (shared with the app through an App Group when possible; otherwise kept inside the keyboard)

final class KeyPrefs {
    static let langIds = ["YA", "OZ", "UZ", "RU", "EN"]
    static let flags = ["🇺🇿", "🇺🇿", "🇺🇿", "🇷🇺", "🇺🇸"]
    static let shorts = ["YA", "OʻZ", "ЎЗ", "RU", "EN"]
    static let names = ["Yangi lotin", "Oʻzbekcha", "Ўзбекча", "Русский", "English"]
    static let descs = ["ö ğ ş ç", "oʻ gʻ", "кириллица", "ЙЦУКЕН", "QWERTY"]
    static let swatches: [Int] = [0xFFFFFF, 0xD1D3D9, 0x8E8E93, 0x3A3A3C, 0x000000, 0xFF6B6B, 0xFF9F43,
                                  0xFFD93D, 0x6BCB77, 0x4ECDC4, 0x4D96FF, 0x9B5DE5, 0xF15BB5, 0xA47148]
    static let weights: [UIFont.Weight] = [.light, .regular, .medium, .bold]

    /// Keyboards offered in this version: the three Uzbek ones and Russian (English was removed).
    static let available = ["YA", "OZ", "UZ", "RU"]

    static func index(_ id: String) -> Int { langIds.firstIndex(of: id) ?? 0 }

    /// Where the settings live: the store shared with the app, or the keyboard's own (chosen by the keyboard).
    static var store: UserDefaults = .standard
    private var d: UserDefaults { KeyPrefs.store }

    private func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) as? Bool ?? def }
    private func int(_ k: String, _ def: Int) -> Int { d.object(forKey: k) as? Int ?? def }
    private func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { min(max(v, lo), hi) }

    var enabledLangs: [String] {
        let s = d.string(forKey: "langs") ?? "YA,RU,EN"
        let set = Set(s.split(separator: ",").map { String($0) })
        let out = KeyPrefs.available.filter { set.contains($0) }
        return out.isEmpty ? ["YA"] : out
    }

    /// Returns false when this would switch off the last keyboard.
    func setLang(_ id: String, on: Bool) -> Bool {
        var list = enabledLangs
        if on {
            if !list.contains(id) { list.append(id) }
        } else {
            if list.contains(id) && list.count <= 1 { return false }
            list.removeAll { $0 == id }
        }
        let ordered = KeyPrefs.available.filter { list.contains($0) }
        d.set(ordered.joined(separator: ","), forKey: "langs")
        return true
    }

    var lang: String {
        get {
            let l = d.string(forKey: "lang") ?? "YA"
            let on = enabledLangs
            return on.contains(l) ? l : on[0]
        }
        set { d.set(newValue, forKey: "lang") }
    }

    var replace: Bool { get { bool("enabled", true) } set { d.set(newValue, forKey: "enabled") } }
    var haptic: Bool { get { bool("haptic", true) } set { d.set(newValue, forKey: "haptic") } }
    /// Letters on the keys: 0 normal, 1 bold, 2 italic, 3 bold italic.
    var fontStyle: Int { get { clamp(int("fstyle", 0), 0, 3) } set { d.set(newValue, forKey: "fstyle") } }
    var phrases: Bool { get { bool("phrases", true) } set { d.set(newValue, forKey: "phrases") } }
    var suggest: Bool { get { bool("suggest", true) } set { d.set(newValue, forKey: "suggest") } }
    var shape: Int { get { clamp(int("shape", 0), 0, 2) } set { d.set(newValue, forKey: "shape") } }
    var height: Int { get { clamp(int("height", 1), 0, 2) } set { d.set(newValue, forKey: "height") } }
    var weight: Int { get { clamp(int("weight", 1), 0, 3) } set { d.set(newValue, forKey: "weight") } }
    var theme: Int { get { clamp(int("theme", 0), 0, 2) } set { d.set(newValue, forKey: "theme") } }
    var volume: Int { get { clamp(int("volume", 40), 0, 100) } set { d.set(newValue, forKey: "volume") } }
    var colorMode: Int { get { clamp(int("cmode", 0), 0, 3) } set { d.set(newValue, forKey: "cmode") } }
    var oneColor: Int { get { int("one", 0x4D96FF) } set { d.set(newValue, forKey: "one") } }
    var oneSpecial: Int { get { int("oneSp", 0x3A3A3C) } set { d.set(newValue, forKey: "oneSp") } }
    var brush: Int { get { int("brush", 0xFF6B6B) } set { d.set(newValue, forKey: "brush") } }
    /// Language of the settings: 0 Uzbek, 1 Russian, 2 English.
    var ui: Int { get { clamp(int("ui", 1), 0, 2) } set { d.set(newValue, forKey: "ui") } }
    /// Key transparency, 0...90 %.
    var transparency: Int { get { clamp(int("transp", 0), 0, 90) } set { d.set(newValue, forKey: "transp") } }
    /// Key brightness, 0...100 % (0 = as on the Apple keyboard).
    var brightness: Int { get { clamp(int("bright", 0), 0, 100) } set { d.set(newValue, forKey: "bright") } }
    var custom: [String: Int] {
        get { d.dictionary(forKey: "custom") as? [String: Int] ?? [:] }
        set { d.set(newValue, forKey: "custom") }
    }
    var recent: [String] {
        get { d.stringArray(forKey: "recent") ?? [] }
        set { d.set(newValue, forKey: "recent") }
    }

    func addRecent(_ e: String) {
        var r = recent.filter { $0 != e }
        r.insert(e, at: 0)
        recent = Array(r.prefix(32))
    }
}

func rgb(_ v: Int) -> UIColor {
    UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
            blue: CGFloat(v & 255) / 255, alpha: 1)
}

/// Black text on light keys, white text on dark keys.
func textOn(_ c: UIColor) -> UIColor {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    guard c.getRed(&r, green: &g, blue: &b, alpha: &a) else { return .black }
    return (0.299 * r + 0.587 * g + 0.114 * b) > 0.6 ? .black : .white
}

func darker(_ c: UIColor) -> UIColor {
    var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    guard c.getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return c }
    return UIColor(hue: h, saturation: s, brightness: b * 0.8, alpha: a)
}

/// The same colour made lighter by f (0...1), for the «Key brightness» setting.
func lighter(_ c: UIColor, _ f: CGFloat) -> UIColor {
    var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    if c.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
        return UIColor(hue: h, saturation: s * (1 - 0.3 * f), brightness: b + (1 - b) * f, alpha: a)
    }
    var w: CGFloat = 0
    if c.getWhite(&w, alpha: &a) { return UIColor(white: w + (1 - w) * f, alpha: a) }
    return c
}

// MARK: - Word memory

/// Remembers the words typed with each keyboard and suggests the most frequent ones.
final class WordMemory {
    private var dicts: [String: [String: Int]] = [:]
    private var dirty = Set<String>()
    private var pending = 0

    static func isWordChar(_ c: Character) -> Bool {
        c.isLetter || c == "'" || c == "ʻ" || c == "ʼ" || c == "‘" || c == "’"
    }

    private func dict(_ lang: String) -> [String: Int] {
        if let x = dicts[lang] { return x }
        let x = UserDefaults.standard.dictionary(forKey: "words_" + lang) as? [String: Int] ?? [:]
        dicts[lang] = x
        return x
    }

    func learn(_ lang: String, _ word: String) {
        let w = word.lowercased()
        guard w.count >= 2, w.count <= 30, w.allSatisfy({ WordMemory.isWordChar($0) }) else { return }
        if dicts[lang] == nil { _ = dict(lang) }
        dicts[lang]![w, default: 0] += 1
        if dicts[lang]!.count > 5000 {
            var d = dicts[lang]!
            for (k, _) in d.sorted(by: { $0.value < $1.value }).prefix(1000) { d[k] = nil }
            dicts[lang] = d
        }
        dirty.insert(lang)
        pending += 1
        if pending >= 40 { save() }
    }

    /// A copy of the words for a keyboard (cheap: copied only if changed later).
    func snapshot(_ lang: String) -> [String: Int] { dict(lang) }

    func suggest(_ lang: String, _ prefix: String, max n: Int) -> [String] {
        WordMemory.suggest(in: dict(lang), prefix, max: n)
    }

    static func suggest(in d: [String: Int], _ prefix: String, max n: Int) -> [String] {
        let p = prefix.lowercased()
        guard !p.isEmpty else { return [] }
        var found: [(String, Int)] = []
        for (k, v) in d where k.hasPrefix(p) && k != p { found.append((k, v)) }
        found.sort { a, b in a.1 != b.1 ? a.1 > b.1 : a.0.count < b.0.count }
        return found.prefix(n).map { $0.0 }
    }

    func save() {
        let toWrite = dirty.map { ($0, dicts[$0] ?? [:]) }
        dirty.removeAll()
        pending = 0
        guard !toWrite.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            for (l, d) in toWrite { UserDefaults.standard.set(d, forKey: "words_" + l) }
        }
    }

    func clear() {
        for l in KeyPrefs.langIds { UserDefaults.standard.removeObject(forKey: "words_" + l) }
        dicts = [:]
        dirty.removeAll()
        pending = 0
    }
}

// MARK: - Key click sound with adjustable volume

final class ClickSound {
    private var players: [AVAudioPlayer] = []
    private var next = 0

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        let data = ClickSound.wav()
        for _ in 0..<4 {
            if let p = try? AVAudioPlayer(data: data) {
                p.prepareToPlay()
                players.append(p)
            }
        }
    }

    func play(volume: Float) {
        if players.isEmpty {
            AudioServicesPlaySystemSound(1104)
            return
        }
        let p = players[next]
        next = (next + 1) % players.count
        p.volume = volume
        p.currentTime = 0
        p.play()
    }

    /// A short "tick" made in code (16-bit mono WAV).
    private static func wav() -> Data {
        let rate = 44100
        let count = rate / 50
        var pcm = Data(capacity: count * 2)
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let env = exp(-t * 350)
            let v = (sin(2 * Double.pi * 1900 * t) * 0.55 + sin(2 * Double.pi * 3300 * t) * 0.2) * env
            var s = Int16(max(-1, min(1, v)) * 32767).littleEndian
            withUnsafeBytes(of: &s) { pcm.append(contentsOf: $0) }
        }
        var d = Data()
        func u32(_ x: UInt32) {
            var v = x.littleEndian
            withUnsafeBytes(of: &v) { d.append(contentsOf: $0) }
        }
        func u16(_ x: UInt16) {
            var v = x.littleEndian
            withUnsafeBytes(of: &v) { d.append(contentsOf: $0) }
        }
        d.append(contentsOf: Array("RIFF".utf8))
        u32(UInt32(36 + pcm.count))
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8))
        u32(16)
        u16(1)
        u16(1)
        u32(UInt32(rate))
        u32(UInt32(rate * 2))
        u16(2)
        u16(16)
        d.append(contentsOf: Array("data".utf8))
        u32(UInt32(pcm.count))
        d.append(pcm)
        return d
    }
}

// MARK: - Emoji

enum Emojis {
    static let icons = ["🕘", "😀", "👋", "❤️", "🐱", "🍎", "⚽", "🚗", "💡", "🇺🇿"]
    static let titles = [
        "OXIRGILAR / НЕДАВНИЕ", "SMAYLIKLAR / СМАЙЛИКИ", "QÖLLAR VA ODAMLAR / ЖЕСТЫ И ЛЮДИ",
        "YURAKLAR VA BELGILAR / СЕРДЕЧКИ И ЗНАКИ", "TABIAT / ПРИРОДА", "OVQAT / ЕДА",
        "FAOLIYAT / ЗАНЯТИЯ", "SAYOHAT / ПУТЕШЕСТВИЯ", "BUYUMLAR / ПРЕДМЕТЫ", "BAYROQLAR / ФЛАГИ"
    ]
    private static let lists = [
        "",
        "😀 😃 😄 😁 😆 😅 😂 🤣 🥲 ☺️ 😊 😇 🙂 🙃 😉 😌 😍 🥰 😘 😗 😙 😚 😋 😛 😝 😜 🤪 🤨 🧐 🤓 😎 🥸 🤩 🥳 😏 😒 😞 😔 😟 😕 🙁 ☹️ 😣 😖 😫 😩 🥺 😢 😭 😤 😠 😡 🤬 🤯 😳 🥵 🥶 😱 😨 😰 😥 😓 🤗 🤔 🤭 🤫 🤥 😶 😐 😑 😬 🙄 😯 😦 😧 😮 😲 🥱 😴 🤤 😪 😵 🤐 🥴 🤢 🤮 🤧 😷 🤒 🤕 🤑 🤠 😈 👻 💀 🤡 💩 👽 🤖 🎃 😺 😸 😹 😻 😼 😽 🙀 😿 😾",
        "👋 🤚 🖐️ ✋ 🖖 👌 🤌 🤏 ✌️ 🤞 🫶 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 👐 🤲 🤝 🙏 ✍️ 💅 🤳 💪 🦵 🦶 👂 👃 🧠 👀 👁️ 👅 👄 💋 👶 🧒 👦 👧 🧑 👨 👩 🧔 👴 👵 🙍 🙎 🙅 🙆 💁 🙋 🙇 🤦 🤷 👮 👷 💂 🧕 👰 🤰 🤱 👼 🎅 🤶 🧙 🧚 🧞 🚶 🏃 💃 🕺 👫 👭 👬 💏 💑 👪",
        "❤️ 🧡 💛 💚 💙 💜 🤎 🖤 🤍 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 ♥️ 💯 💢 💥 💫 💦 💨 💬 💭 💤 🔥 ✨ ⭐ 🌟 ✅ ☑️ ✔️ ❌ ❎ ⚠️ ❗ ❓ ‼️ ⁉️ 🆗 🆕 🆒 🆓 🔝 🔴 🟠 🟡 🟢 🔵 🟣 🟤 ⚫ ⚪ 🔶 🔷 🔸 🔹 ▶️ ⏸️ ⏹️ ⏺️ ⏭️ ⏮️ 🔀 🔁 🔂 ➕ ➖ ➗ ✖️ 💲 ♻️ ⚜️ 🔱 📛 🔰 ⭕ ☪️ ☮️ ☯️ 🕉️ ♈ ♉ ♊ ♋ ♌ ♍ ♎ ♏ ♐ ♑ ♒ ♓",
        "🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐸 🐵 🙈 🙉 🙊 🐔 🐧 🐦 🐤 🦆 🦅 🦉 🐺 🐴 🦄 🐝 🐛 🦋 🐌 🐞 🐢 🐍 🦎 🐙 🐠 🐟 🐬 🐳 🦈 🐊 🐅 🐆 🦓 🐘 🐪 🐫 🦒 🐄 🐎 🐑 🐐 🦌 🐕 🐈 🐓 🦃 🕊️ 🐇 🌵 🎄 🌲 🌳 🌴 🌱 🌿 ☘️ 🍀 🍁 🍂 🍃 🌷 🌹 🌺 🌸 🌼 🌻 🌞 🌝 🌙 ⭐ ☀️ 🌤️ ⛅ 🌧️ ⛈️ 🌩️ ❄️ ☃️ ⛄ 🌈 ☔ 🌊",
        "🍏 🍎 🍐 🍊 🍋 🍌 🍉 🍇 🍓 🫐 🍈 🍒 🍑 🥭 🍍 🥥 🥝 🍅 🍆 🥑 🥦 🥬 🥒 🌶️ 🌽 🥕 🧄 🧅 🥔 🍠 🥐 🍞 🥖 🧀 🥚 🍳 🧈 🥞 🍗 🍖 🌭 🍔 🍟 🍕 🥪 🌮 🌯 🥗 🍝 🍜 🍲 🍛 🍣 🍱 🥟 🍚 🍙 🍘 🍢 🍡 🍧 🍨 🍦 🥧 🧁 🍰 🎂 🍮 🍭 🍬 🍫 🍿 🍩 🍪 🌰 🥜 🍯 🥛 ☕ 🍵 🧃 🥤 🧋 🧊 🍽️ 🥄 🍴",
        "⚽ 🏀 🏈 ⚾ 🥎 🎾 🏐 🏉 🥏 🎱 🏓 🏸 🏒 🏑 🥍 🏏 ⛳ 🏹 🎣 🥊 🥋 🎽 🛹 ⛸️ 🥌 🎿 ⛷️ 🏂 🏋️ 🤸 ⛹️ 🤺 🤾 🏌️ 🏇 🧘 🏄 🏊 🤽 🚣 🧗 🚴 🚵 🏆 🥇 🥈 🥉 🏅 🎖️ 🎗️ 🎫 🎟️ 🎪 🎭 🎨 🎬 🎤 🎧 🎼 🎹 🥁 🎷 🎺 🎸 🎻 🎲 ♟️ 🎯 🎳 🎮 🎰 🧩 🎉 🎊 🎁 🎈 🎀",
        "🚗 🚕 🚙 🚌 🚎 🏎️ 🚓 🚑 🚒 🚐 🛻 🚚 🚛 🚜 🛵 🏍️ 🛺 🚲 🛴 🚨 🚔 🚍 🚘 🚖 🚡 🚠 🚃 🚋 🚝 🚄 🚅 🚈 🚂 🚆 🚇 🚊 🚉 ✈️ 🛫 🛬 💺 🚀 🛸 🚁 🛶 ⛵ 🚤 🛥️ 🛳️ ⛴️ 🚢 ⚓ ⛽ 🚧 🚦 🚥 🗺️ 🗽 🗼 🏰 🏯 🏟️ 🎡 🎢 🎠 ⛲ ⛱️ 🏖️ 🏝️ 🏜️ 🌋 ⛰️ 🏔️ 🗻 🏕️ ⛺ 🏠 🏡 🏘️ 🏗️ 🏭 🏢 🏬 🏣 🏤 🏥 🏦 🏨 🏪 🏫 🏩 💒 🏛️ ⛪ 🕌 🕍 🕋",
        "⌚ 📱 💻 ⌨️ 🖥️ 🖨️ 🖱️ 💾 💿 📷 📸 📹 🎥 📞 ☎️ 📠 📺 📻 🎙️ ⏱️ ⏰ 🕰️ ⌛ ⏳ 📡 🔋 🔌 💡 🔦 🕯️ 🧯 💸 💵 💴 💶 💷 💰 💳 💎 ⚖️ 🔧 🔨 🛠️ 🔩 ⚙️ 🧲 🧰 🔮 📿 💈 🔭 🔬 💊 💉 🩹 🩺 🧬 🧪 🌡️ 🧹 🧺 🧻 🚽 🚿 🛁 🧼 🪥 🧽 🧴 🛎️ 🔑 🗝️ 🚪 🪑 🛋️ 🛏️ 🧸 🖼️ 🛍️ 🛒 ✉️ 📩 📨 📧 💌 📦 🏷️ 📫 📮 📜 📃 📄 📑 🧾 📊 📈 📉 🗒️ 🗓️ 📆 📅 🗑️ 📇 🗃️ 📋 📁 📂 🗂️ 📰 📓 📔 📒 📕 📗 📘 📙 📚 📖 🔖 🧷 🔗 📎 📐 📏 🧮 📌 📍 ✂️ 🖊️ 🖋️ ✒️ 🖌️ 🖍️ 📝 ✏️ 🔍 🔎 🔐 🔒 🔓",
        "🇺🇿 🇷🇺 🇰🇿 🇰🇬 🇹🇯 🇹🇲 🇦🇿 🇹🇷 🇸🇦 🇦🇪 🇶🇦 🇰🇼 🇪🇬 🇺🇸 🇬🇧 🇩🇪 🇫🇷 🇮🇹 🇪🇸 🇵🇹 🇳🇱 🇧🇪 🇨🇭 🇦🇹 🇵🇱 🇨🇿 🇸🇪 🇳🇴 🇫🇮 🇩🇰 🇬🇷 🇨🇳 🇯🇵 🇰🇷 🇮🇳 🇵🇰 🇦🇫 🇮🇷 🇮🇶 🇮🇩 🇲🇾 🇹🇭 🇻🇳 🇺🇦 🇧🇾 🇬🇪 🇦🇲 🇲🇩 🇱🇹 🇱🇻 🇪🇪 🇨🇦 🇲🇽 🇧🇷 🇦🇷 🇦🇺 🇳🇿 🇿🇦 🇳🇬 🏳️ 🏴 🏁 🚩 🎌"
    ]

    static func list(_ i: Int) -> [String] {
        guard i >= 0, i < lists.count else { return [] }
        return lists[i].split(separator: " ").map { String($0) }
    }
}

// MARK: - Views

/// One key. Touches are handled by TouchView.
final class KeyView: UIView {
    let id: String
    var index = 0
    var cornerShape = 0 { didSet { if cornerShape != oldValue { setNeedsLayout() } } }
    let label = UILabel()
    let subLabel = UILabel()
    let icon = UIImageView()
    var baseColor: UIColor = .white { didSet { applyColor() } }
    var pressedColor: UIColor = .lightGray { didSet { applyColor() } }
    var isPressed = false { didSet { applyColor() } }

    init(id: String) {
        self.id = id
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = 8.5
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.baselineAdjustment = .alignCenters
        subLabel.textAlignment = .right
        subLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        icon.contentMode = .center
        addSubview(label)
        addSubview(subLabel)
        addSubview(icon)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func applyColor() {
        backgroundColor = isPressed ? pressedColor : baseColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r: CGFloat = cornerShape == 2 ? min(bounds.width, bounds.height) / 2 : (cornerShape == 1 ? 13 : 8.5)
        layer.cornerRadius = r
        label.frame = bounds.insetBy(dx: 4, dy: 0)
        subLabel.frame = CGRect(x: 0, y: bounds.height - 17, width: bounds.width - 9, height: 14)
        icon.frame = bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: r).cgPath
    }
}

/// Receives every touch of the keyboard (multi-touch); the keys themselves ignore touches.
///
/// The touches come through a gesture recognizer, not the view's own touch methods: iOS holds back touches
/// sent to views near the screen edges while it waits for its own edge gestures (so "a", "q", "p" were typed
/// late), but gesture recognizers get every touch the moment it happens.
final class TouchView: UIView {
    var onBegan: ((UITouch, UIEvent?) -> Void)?
    var onMoved: ((UITouch, UIEvent?) -> Void)?
    var onEnded: ((UITouch, UIEvent?, Bool) -> Void)?
    /// Counts touches the recognizer missed and the view caught instead (shown in the speed check).
    var onRescued: (() -> Void)?

    private var catcher: InstantTouchRecognizer?
    /// Touches whose start has been passed on, so each touch is handled exactly once.
    private var begun = Set<UITouch>()
    /// Touches already finished: iOS may still hand them to the view late (near the screen edges),
    /// and they must not be typed a second time.
    private var finished: [UITouch: CFTimeInterval] = [:]

    /// Called once by the keyboard after the handlers are set.
    func catchTouches() {
        guard catcher == nil else { return }
        let g = InstantTouchRecognizer(target: nil, action: nil)
        g.cancelsTouchesInView = false
        g.delaysTouchesBegan = false
        g.delaysTouchesEnded = false
        g.owner = self
        addGestureRecognizer(g)
        catcher = g
    }

    func began(_ t: UITouch, _ e: UIEvent?, rescued: Bool = false) {
        guard finished[t] == nil, begun.insert(t).inserted else { return }
        if rescued { onRescued?() }
        onBegan?(t, e)
    }

    func moved(_ t: UITouch, _ e: UIEvent?) {
        if begun.contains(t) { onMoved?(t, e) }
    }

    func ended(_ t: UITouch, _ e: UIEvent?, cancelled: Bool) {
        guard begun.remove(t) != nil else { return }
        let now = CACurrentMediaTime()
        finished[t] = now
        if finished.count > 30 { finished = finished.filter { now - $0.value < 2 } }
        onEnded?(t, e, cancelled)
    }

    func forgetAll() {
        begun.removeAll()
        finished.removeAll()
    }

    // Normally the recognizer has already handled these touches and the calls below do nothing.
    // They are the safety net: a touch the recognizer did not get (for example when a finger lands in
    // the very moment the previous one is lifted, during fast typing) is still typed, never lost.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) { began(t, event, rescued: true) }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { moved(t, event) }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) { ended(t, event, cancelled: false) }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { ended(t, event, cancelled: true) }
    }
}

/// Passes every touch on at once and never takes over, so it does not get in the way of anything.
final class InstantTouchRecognizer: UIGestureRecognizer {
    weak var owner: TouchView?
    private var active = Set<UITouch>()

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        // Several fingers in one event: handle them in the order they touched (no swapped or lost letters).
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            active.insert(t)
            owner?.began(t, event)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches { owner?.moved(t, event) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            active.remove(t)
            owner?.ended(t, event, cancelled: false)
        }
        finishLater()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches {
            active.remove(t)
            owner?.ended(t, event, cancelled: true)
        }
        finishLater()
    }

    /// The recognizer stops (so iOS resets it) only after the current event: a finger that lands in the
    /// same moment the last one is lifted is still delivered to it. Before, it stopped at once and such a
    /// touch was lost — the "missed" letters when typing fast.
    private func finishLater() {
        guard active.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.active.isEmpty, self.state == .possible else { return }
            self.state = .failed
        }
    }

    override func reset() {
        super.reset()
        active.removeAll()
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

// MARK: - Freeze watch (speed check)

/// What the main thread is busy with right now. Written on the main thread, read by FreezeWatch.
/// 0 = none of our code (iOS itself: drawing, layout, talking to the app).
var mainStage: Int32 = 0

/// Notices from the background when the main thread does not answer for 100 ms or more (the keyboard
/// "hangs") and remembers what it was busy with, so the speed check shows where the freeze is.
final class FreezeWatch {
    private let q = DispatchQueue(label: "uz.uzbekkeys.watch", qos: .userInitiated)
    private var timer: DispatchSourceTimer?
    private var sentAt: CFTimeInterval = 0
    private var waiting = false
    private var lateStage: Int32 = -1
    private let lock = NSLock()

    // Results, used on the main thread.
    var freezes = 0
    var longest = 0.0
    var longestStage: Int32 = 0

    func start() {
        guard timer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: q)
        t.schedule(deadline: .now() + 0.05, repeating: 0.05, leeway: .milliseconds(5))
        t.setEventHandler { [weak self] in self?.tick() }
        timer = t
        t.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
        q.async { self.waiting = false }
    }

    func reset() {
        freezes = 0
        longest = 0
        longestStage = 0
    }

    private func tick() {
        let now = CACurrentMediaTime()
        if waiting {
            // Still no answer: note what the main thread is doing while it is stuck.
            lock.lock()
            if lateStage < 0 && now - sentAt > 0.1 { lateStage = mainStage }
            lock.unlock()
            return
        }
        waiting = true
        sentAt = now
        lock.lock()
        lateStage = -1
        lock.unlock()
        let sent = now
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let d = (CACurrentMediaTime() - sent) * 1000
            self.lock.lock()
            let stage = self.lateStage
            self.lock.unlock()
            if d >= 100 {
                self.freezes += 1
                if d > self.longest {
                    self.longest = d
                    self.longestStage = stage < 0 ? mainStage : stage
                }
            }
            self.q.async { self.waiting = false }
        }
    }
}

/// Marks the main thread as busy with `stage` until the returned value is dropped (see FreezeWatch).
@inline(__always) func busy(_ stage: Int32) -> Int32 {
    let old = mainStage
    mainStage = stage
    return old
}

// MARK: - Keyboard

final class KeyboardViewController: UIInputViewController {

    private enum Mode { case letters, symbols, symbols2, emoji }

    private let latUz = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let latEn = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let cyrUz = ["йцукенгшўзх", "фқвапролджэ", "ячсмитғбюҳ"]
    private let cyrRu = ["йцукенгшщзх", "фывапролджэ", "ячсмитьбю"]
    private let symbolsRows: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""],
        [".", ",", "?", "!", "'"]
    ]
    private let symbols2Rows: [[String]] = [
        ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
        ["_", "\\", "|", "~", "<", ">", "€", "£", "₽", "•"],
        [".", ",", "?", "!", "'"]
    ]
    // Russian symbols as on the Apple keyboard: ₽ in the first layer, $ in the second.
    private let symbolsRowsRu: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "₽", "&", "@", "\""],
        [".", ",", "?", "!", "'"]
    ]
    private let symbols2RowsRu: [[String]] = [
        ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="],
        ["_", "\\", "|", "~", "<", ">", "$", "€", "£", "•"],
        [".", ",", "?", "!", "'"]
    ]
    private let latPhrases = [("aa", "Assalomu Alaykum"), ("vv", "Va Alaykum Assalom"), ("rr", "Rahmat")]
    private let cyrPhrases = [("аа", "Ассалому алайкум"), ("вв", "Ва алайкум ассалом"), ("рр", "Раҳмат")]
    private let alternatesByLang: [String: [String: String]] = [
        "YA": ["o": "ö", "g": "ğ", "s": "ş", "c": "ç"],
        "OZ": ["o": "oʻ", "g": "gʻ"],
        "UZ": ["е": "ё", "х": "ъ", "ш": "щ", "и": "ы", "б": "ь"],
        "RU": ["е": "ё", "ь": "ъ"]
    ]

    // MARK: State

    private let prefs = KeyPrefs()
    private let memory = WordMemory()
    private var mode: Mode = .letters
    private var shift = 0                       // 0 off, 1 next letter, 2 caps lock
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTap = Date.distantPast
    private var lastOriginal: String?
    private var lastReplacement: String?
    private var toggleNotice: String?

    // Settings, read from prefs.
    private var replacementsOn = true
    private var lang = "YA"
    private var langCount = 1
    private var phrasesOn = true
    private var suggestOn = true
    private var shapeIdx = 0
    private var heightIdx = 1
    private var weightIdx = 1
    private var themeMode = 0
    private var volume = 40
    private var transparency = 0
    private var brightness = 0
    private var colorMode = 0
    private var oneColor = 0x4D96FF
    private var oneSpecial = 0x3A3A3C
    private var custom: [String: Int] = [:]
    private var hapticOn = true
    private var fontStyle = 0

    private var suggestions: [String] = []
    private var painting = false
    private var emojiCat = 1
    private var emojiItems: [String] = []
    private var keyCount = 1

    private var alternates: [String: String] { alternatesByLang[lang] ?? [:] }
    private var hasToggle: Bool { lang == "YA" || lang == "OZ" }
    private var isCyrillic: Bool { lang == "UZ" || lang == "RU" }
    private var letterRows: [String] {
        switch lang {
        case "UZ": return cyrUz
        case "RU": return cyrRu
        case "EN": return latEn
        default: return latUz
        }
    }

    // MARK: Views

    private let keysView = TouchView()
    private let bar = UIView()
    private let gearButton = UIButton(type: .system)
    private let pasteButton = UIButton(type: .system)
    private let toggleButton = UIButton(type: .system)
    private var sugButtons: [UIButton] = []
    private var sugSeparators: [UIView] = []
    private let paintLabel = UILabel()
    private let paintDone = UIButton(type: .system)
    private let emojiView = UIView()
    private let emojiTitle = UILabel()
    private let emojiHint = UILabel()
    private let emojiScroll = UIScrollView()
    private var emojiLabels: [UILabel] = []
    private var emojiTabButtons: [UIButton] = []
    private let settingsView = UIView()
    private let settingsTitle = UILabel()
    private let settingsDone = UIButton(type: .system)
    private let settingsScroll = UIScrollView()
    private let settingsStack = UIStackView()
    private let colorStack = UIStackView()
    private let settingsMessage = UILabel()
    private let popup = UIView()
    private let popupLabel = UILabel()
    private weak var popupKey: KeyView?
    private var rows: [[KeyView]] = []
    private var heightConstraint: NSLayoutConstraint?
    private let haptic = UIImpactFeedbackGenerator(style: .light)
    private var clickSound: ClickSound?

    // Grid metrics, kept for hit testing.
    private var gridTop: CGFloat = 10
    private var gridKeyH: CGFloat = 42
    private var gridGap: CGFloat = 11

    // MARK: Touch tracking

    private var touchKeys: [UITouch: KeyView] = [:]
    private var armed: Set<UITouch> = []        // touches that type their key when released
    private var downTimes: [UITouch: CFTimeInterval] = [:]
    private var typedOnDown: Set<UITouch> = []  // letters already typed when the finger touched the key
    private var downUpper: [UITouch: Bool] = [:]
    private var modeTouch: UITouch?
    private var altTouch: UITouch?
    private var altText: String?
    private var cursorTouch: UITouch?
    private var cursorX: CGFloat = 0
    private var holdTimer: Timer?
    private var holdTouch: UITouch?
    private var deleteTimer: Timer?
    private var deleteCount = 0

    // MARK: Appearance

    private var isDark = false
    private var appearanceReady = false
    private var keyColor: UIColor = .white
    private var specialColor: UIColor = .white
    private var pressedSpecialColor: UIColor = .lightGray
    private var textColor: UIColor = .black
    private var shadowCG: CGColor = UIColor.black.cgColor
    private var shadowOpacity: Float = 0
    private var symbolCache: [String: UIImage] = [:]
    private var fullAccess = false
    private let soundQueue = DispatchQueue(label: "uz.uzbekkeys.sound", qos: .userInteractive)
    private let freezeWatch = FreezeWatch()

    private var isLandscape: Bool {
        let s = UIScreen.main.bounds.size
        return s.width > s.height
    }
    /// iOS 26 draws every key in the same colour and without a shadow.
    private let glassStyle: Bool = {
        if #available(iOS 26.0, *) { return true }
        return false
    }()

    private var lastFieldType: UIKeyboardType?
    private var isNumberField: Bool {
        switch textDocumentProxy.keyboardType ?? .default {
        case .numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad, .numbersAndPunctuation: return true
        default: return false
        }
    }

    private var barHeight: CGFloat { isLandscape ? 30 : 36 }
    /// The touch area of the keys reaches this far up into the suggestion bar.
    private let touchExtra: CGFloat = 12
    private var keyboardHeight: CGFloat {
        let keys: CGFloat = isLandscape ? 160 : [190, 206, 236][heightIdx]
        let normal = barHeight + keys
        if !settingsView.isHidden {
            // Settings open on the whole screen: only the status bar / Dynamic Island on top
            // and the system globe-mic row below stay outside the keyboard.
            return max(normal, UIScreen.main.bounds.height - (isLandscape ? 44 : 130))
        }
        return normal
    }

    private func loadSettings() {
        langCount = prefs.enabledLangs.count
        lang = prefs.lang
        replacementsOn = prefs.replace
        phrasesOn = prefs.phrases
        suggestOn = prefs.suggest
        shapeIdx = prefs.shape
        heightIdx = 2                   // always the tall keyboard
        weightIdx = prefs.weight
        themeMode = prefs.theme
        volume = prefs.volume
        transparency = prefs.transparency
        brightness = prefs.brightness
        colorMode = prefs.colorMode
        oneColor = prefs.oneColor
        oneSpecial = prefs.oneSpecial
        custom = prefs.custom
        hapticOn = prefs.haptic
        fontStyle = 0                   // normal letters
    }

    /// Returns true when the colours changed (the keys then need restyling).
    @discardableResult
    private func refreshAppearance(force: Bool = false) -> Bool {
        let d: Bool
        switch themeMode {
        case 1: d = false
        case 2: d = true
        default: d = textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark
        }
        if appearanceReady && d == isDark && !force { return false }
        appearanceReady = true
        isDark = d
        keyColor = d ? UIColor(white: 0.43, alpha: 1) : .white
        if glassStyle {
            specialColor = keyColor
            pressedSpecialColor = d ? UIColor(white: 0.62, alpha: 1) : UIColor(white: 0.80, alpha: 1)
        } else {
            specialColor = d ? UIColor(white: 0.27, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
            pressedSpecialColor = keyColor
        }
        textColor = d ? .white : .black
        shadowCG = UIColor(white: 0, alpha: d ? 0.45 : 0.3).cgColor
        shadowOpacity = glassStyle ? 0 : 1
        if themeMode == 0 {
            view.backgroundColor = .clear
        } else {
            view.backgroundColor = d ? UIColor(white: 0.17, alpha: 1) : UIColor(red: 0.82, green: 0.84, blue: 0.86, alpha: 1)
        }
        styleBar()
        return true
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        chooseStore()
        view.backgroundColor = .clear
        loadSettings()

        keysView.isMultipleTouchEnabled = true
        keysView.backgroundColor = .clear
        keysView.onBegan = { [weak self] t, e in self?.touchBegan(t, e) }
        keysView.onMoved = { [weak self] t, e in self?.touchMoved(t, e) }
        keysView.onEnded = { [weak self] t, e, c in self?.touchEnded(t, e, cancelled: c) }
        keysView.onRescued = { [weak self] in self?.lagRescued += 1 }
        keysView.catchTouches()
        view.addSubview(keysView)

        setupBar()
        view.insertSubview(keysView, aboveSubview: bar)
        setupEmoji()
        setupSettings()

        popup.isUserInteractionEnabled = false
        popup.isHidden = true
        popup.layer.cornerRadius = 10
        popup.layer.shadowColor = UIColor.black.cgColor
        popup.layer.shadowOffset = CGSize(width: 0, height: 1)
        popup.layer.shadowRadius = 4
        popup.layer.shadowOpacity = 0.3
        popupLabel.textAlignment = .center
        popupLabel.font = .systemFont(ofSize: 34, weight: .light)
        popupLabel.adjustsFontSizeToFitWidth = true
        popupLabel.minimumScaleFactor = 0.5
        popup.addSubview(popupLabel)
        view.addSubview(popup)

        let h = view.heightAnchor.constraint(equalToConstant: keyboardHeight)
        h.priority = UILayoutPriority(999)
        h.isActive = true
        heightConstraint = h

        refreshAppearance(force: true)
        buildKeys()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        beforeCache = nil
        chooseStore()
        resetLagInfo()
        freezeWatch.start()
        loadSettings()
        lastOriginal = nil
        lastReplacement = nil
        toggleNotice = nil
        painting = false
        if shift == 2 { shift = 0 }
        fullAccess = hasFullAccess
        if fullAccess && hapticOn { haptic.prepare() }
        mode = .letters
        lastFieldType = textDocumentProxy.keyboardType ?? .default
        if isNumberField { mode = .symbols }        // number / decimal / phone fields open with digits
        emojiView.isHidden = true
        settingsView.isHidden = true
        keysView.isHidden = false
        bar.isHidden = false
        heightConstraint?.constant = keyboardHeight
        refreshAppearance(force: true)
        buildKeys()
        updateAutoShift()
        updateSuggestions()
        // "Paint keys" pressed in the app: start painting right away.
        if sharedSettings, let d = SharedStore.shared, d.bool(forKey: "paintNext") {
            d.set(false, forKey: "paintNext")
            if colorMode == 3 { startPainting() }
        }
    }

    /// True when the settings come from the app (App Group available and Full Access on).
    private var sharedSettings = false

    private func chooseStore() {
        guard hasFullAccess, let d = SharedStore.shared else {
            KeyPrefs.store = .standard
            sharedSettings = false
            return
        }
        SharedStore.migrate(from: .standard)
        KeyPrefs.store = d
        sharedSettings = true
        d.set(Date().timeIntervalSince1970, forKey: "kbSeen")
        // "Clear word memory" pressed in the app.
        let clear = d.double(forKey: "memClear")
        if clear > UserDefaults.standard.double(forKey: "memClearDone") {
            memory.clear()
            UserDefaults.standard.set(clear, forKey: "memClearDone")
        }
    }

    /// Opens the Uzbek Keys app (its settings) from the keyboard. Calls done(false) if that is not possible.
    private func openContainingApp(_ url: URL, done: @escaping (Bool) -> Void) {
        let sel = NSSelectorFromString("openURL:options:completionHandler:")
        var r: UIResponder? = self
        while let cur = r {
            if let appClass = NSClassFromString("UIApplication"), cur.isKind(of: appClass), cur.responds(to: sel) {
                typealias OpenFn = @convention(c) (AnyObject, Selector, NSURL, NSDictionary,
                                                   @convention(block) (Bool) -> Void) -> Void
                let fn = unsafeBitCast(cur.method(for: sel), to: OpenFn.self)
                let block: @convention(block) (Bool) -> Void = { ok in DispatchQueue.main.async { done(ok) } }
                fn(cur, sel, url as NSURL, NSDictionary(), block)
                return
            }
            r = cur.next
        }
        done(false)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveLagInfo()
        freezeWatch.stop()
        keysView.forgetAll()
        hostSyncTimer?.invalidate()
        hostSyncTimer = nil
        memory.save()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // Only when the height really changes: setting it on every layout pass makes iOS resize the
        // keyboard again and again (between our process and the app), which shows up as freezes.
        let h = keyboardHeight
        if let c = heightConstraint, abs(c.constant - h) > 0.5 { c.constant = h }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutAll()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        let prevStage = busy(9); defer { mainStage = prevStage }
        super.textDidChange(textInput)
        let ft = textDocumentProxy.keyboardType ?? .default
        if ft != lastFieldType {
            // Moved to another field: number fields get the digits, text fields the letters.
            lastFieldType = ft
            let want: Mode = isNumberField ? .symbols : .letters
            if mode != want && mode != .emoji && settingsView.isHidden {
                mode = want
                buildKeys()
                updateAutoShift()
            }
        }
        if isOwnEcho {
            // The app is only reporting the letters we have just typed: our copy of the text is already
            // right, so nothing is redone between two keys. Everything is checked again when typing pauses.
            scheduleHostSync()
            return
        }
        syncWithHost()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        let prevStage = busy(9); defer { mainStage = prevStage }
        super.selectionDidChange(textInput)
        if isOwnEcho {
            scheduleHostSync()
        } else {
            beforeCache = nil
        }
    }

    /// When we last changed the text ourselves.
    private var lastOwnEdit: CFTimeInterval = 0
    private var isOwnEcho: Bool { CACurrentMediaTime() - lastOwnEdit < 0.4 }
    private var hostSyncTimer: Timer?

    private func scheduleHostSync() {
        hostSyncTimer?.invalidate()
        hostSyncTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            self?.hostSyncTimer = nil
            self?.syncWithHost()
        }
    }

    /// Reads the text again from the app and brings shift, the space bar and the suggestions up to date.
    private func syncWithHost() {
        let prevStage = busy(5); defer { mainStage = prevStage }
        beforeCache = nil
        if refreshAppearance() { restyleKeys() } else { restyleDynamicKeys() }
        updateAutoShift()
        scheduleSuggestions()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The system delays touches near the screen edges (q, p, the bottom row) while it waits for its own
        // gestures. Apple's keyboard has no such delay, so switch it off for our window.
        freeSystemGestures()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.freeSystemGestures() }
    }

    /// Asks iOS to let the keyboard have touches at the screen edges first (a, l on the sides, the space
    /// bar at the bottom) instead of holding them back for its own swipe gestures.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    /// System gesture recognizers on the keyboard window and the views around it hold back touches
    /// (and with fast two-thumb typing a held-back touch can be lost). Apple's keyboard has no such wait.
    private func freeSystemGestures() {
        var v: UIView? = view
        while let x = v {
            for g in x.gestureRecognizers ?? [] where !(g.view === keysView) {
                g.delaysTouchesBegan = false
                g.delaysTouchesEnded = false
            }
            v = x.superview
        }
        for g in view.window?.gestureRecognizers ?? [] {
            g.delaysTouchesBegan = false
            g.delaysTouchesEnded = false
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if refreshAppearance() { restyleKeys() }
    }

    // MARK: Suggestions bar

    private func setupBar() {
        bar.backgroundColor = .clear
        view.addSubview(bar)
        gearButton.setImage(UIImage(systemName: "gearshape"), for: .normal)
        gearButton.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        bar.addSubview(gearButton)
        pasteButton.setImage(UIImage(systemName: "doc.on.clipboard"), for: .normal)
        pasteButton.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)
        bar.addSubview(pasteButton)
        toggleButton.setTitle("öğ", for: .normal)
        toggleButton.titleLabel?.font = .systemFont(ofSize: 19, weight: .semibold)
        toggleButton.addTarget(self, action: #selector(toggleTapped), for: .touchUpInside)
        bar.addSubview(toggleButton)
        for i in 0..<3 {
            let b = UIButton(type: .system)
            b.titleLabel?.font = .systemFont(ofSize: 16)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.tag = i
            b.addTarget(self, action: #selector(suggestionTapped(_:)), for: .touchUpInside)
            bar.addSubview(b)
            sugButtons.append(b)
            if i > 0 {
                let s = UIView()
                bar.addSubview(s)
                sugSeparators.append(s)
            }
        }
        paintLabel.font = .systemFont(ofSize: 13)
        paintLabel.numberOfLines = 2
        paintLabel.adjustsFontSizeToFitWidth = true
        paintLabel.minimumScaleFactor = 0.6
        paintLabel.text = "Tugmalarga bosing — böyaladi\nНажимайте на клавиши — они окрасятся"
        paintDone.setTitle("Tayyor / Готово", for: .normal)
        paintDone.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        paintDone.addTarget(self, action: #selector(stopPainting), for: .touchUpInside)
        bar.addSubview(paintLabel)
        bar.addSubview(paintDone)
    }

    private func layoutBar() {
        let W = bar.bounds.width
        let H = bar.bounds.height
        // ⚙ and «paste» on the left, öğ on the right (Uzbek Latin keyboards), suggestions in between.
        gearButton.frame = CGRect(x: 0, y: 0, width: 44, height: H)
        pasteButton.frame = CGRect(x: 44, y: 0, width: 40, height: H)
        toggleButton.frame = CGRect(x: W - 52, y: 0, width: 52, height: H)
        let left: CGFloat = 84
        let right: CGFloat = toggleButton.isHidden ? 0 : 52
        let cw = (W - left - right) / 3
        for (i, b) in sugButtons.enumerated() {
            b.frame = CGRect(x: left + CGFloat(i) * cw + 4, y: 0, width: cw - 8, height: H)
        }
        for (i, s) in sugSeparators.enumerated() {
            s.frame = CGRect(x: left + CGFloat(i + 1) * cw, y: H * 0.28, width: 1, height: H * 0.44)
        }
        paintLabel.frame = CGRect(x: 12, y: 0, width: W - 150, height: H)
        paintDone.frame = CGRect(x: W - 136, y: 0, width: 128, height: H)
    }

    private func styleBar() {
        gearButton.tintColor = textColor.withAlphaComponent(0.6)
        pasteButton.tintColor = textColor.withAlphaComponent(0.6)
        for b in sugButtons { b.setTitleColor(textColor, for: .normal) }
        for s in sugSeparators { s.backgroundColor = textColor.withAlphaComponent(0.2) }
        paintLabel.textColor = textColor
        updateBar()
    }

    private func suggestionForSlot(_ slot: Int) -> String? {
        let idx = slot == 1 ? 0 : (slot == 0 ? 1 : 2)        // best guess in the middle, like Apple
        return idx < suggestions.count ? suggestions[idx] : nil
    }

    private func updateBar() {
        let prevStage = busy(4); defer { mainStage = prevStage }
        gearButton.isHidden = painting
        pasteButton.isHidden = painting
        let showToggle = hasToggle && !painting
        if toggleButton.isHidden == showToggle {
            toggleButton.isHidden = !showToggle
            layoutBar()
        }
        toggleButton.setTitleColor(replacementsOn ? UIColor.systemGreen : textColor.withAlphaComponent(0.35), for: .normal)
        paintLabel.isHidden = !painting
        paintDone.isHidden = !painting
        for (i, b) in sugButtons.enumerated() {
            b.isHidden = painting
            let t = suggestionForSlot(i)
            if b.title(for: .normal) != t {
                UIView.performWithoutAnimation {
                    b.setTitle(t, for: .normal)
                    b.layoutIfNeeded()
                }
            }
        }
        for s in sugSeparators { s.isHidden = painting || !suggestOn }
    }

    /// öğ in the bar: switches the Uzbek letter replacements on and off.
    @objc private func toggleTapped() {
        clickFeedback()
        replacementsOn.toggle()
        prefs.replace = replacementsOn
        lastOriginal = nil
        lastReplacement = nil
        toggleNotice = replacementsOn ? "öğ ✓" : "öğ — off"
        updateBar()
        afterEdit()
    }

    /// «Paste» in the bar: types the text on the clipboard (a keyboard can read it only with Full Access).
    @objc private func pasteTapped() {
        clickFeedback()
        lastOriginal = nil
        lastReplacement = nil
        guard hasFullAccess else {
            toggleNotice = t("Töliq ruxsat kerak", "Нужен «Полный доступ»", "Needs Full Access")
            afterEdit()
            return
        }
        guard let s = UIPasteboard.general.string, !s.isEmpty else {
            toggleNotice = t("Bufer böş", "Буфер пуст", "Clipboard is empty")
            afterEdit()
            return
        }
        toggleNotice = nil
        insert(s)
        beforeCache = nil
        if shift == 1 { setShift(0) }
        afterEdit()
    }

    @objc private func suggestionTapped(_ b: UIButton) {
        guard let word = suggestionForSlot(b.tag) else { return }
        let w = trailingWord(self.before())
        for _ in 0..<w.count { deleteBack() }
        insert(word + " ")
        memory.learn(lang, word)
        lastOriginal = nil
        lastReplacement = nil
        toggleNotice = nil
        clickFeedback()
        if shift == 1 { setShift(0) }
        afterEdit()
    }

    private func trailingWord(_ b: String) -> String {
        var chars: [Character] = []
        for c in b.reversed() {
            if WordMemory.isWordChar(c) { chars.append(c) } else { break }
        }
        var w = String(chars.reversed())
        while let f = w.first, !f.isLetter { w.removeFirst() }
        return w
    }

    private var suggestionRound = 0
    private let suggestionQueue = DispatchQueue(label: "uz.uzbekkeys.suggest", qos: .userInitiated)

    /// Suggestions are searched in the background, so the keys never wait for them.
    private func updateSuggestions() {
        let prevStage = busy(4); defer { mainStage = prevStage }
        suggestionRound += 1
        let round = suggestionRound
        var word = ""
        if suggestOn && mode == .letters && !hasSelection() { word = trailingWord(self.before()) }
        guard let f = word.first else {
            if !suggestions.isEmpty {
                suggestions = []
                updateBar()
            }
            return
        }
        let cap = f.isUppercase
        let words = memory.snapshot(lang)
        suggestionQueue.async { [weak self] in
            let out = WordMemory.suggest(in: words, word, max: 3).map { s in
                cap ? String(s.prefix(1)).uppercased() + String(s.dropFirst()) : s
            }
            DispatchQueue.main.async {
                guard let self = self, round == self.suggestionRound else { return }
                if out != self.suggestions {
                    self.suggestions = out
                    self.updateBar()
                }
            }
        }
    }

    private func learnBefore(_ b: String) {
        guard suggestOn else { return }
        let w = trailingWord(b)
        guard w.count >= 2, phraseFor(w) == nil else { return }
        memory.learn(lang, w)
    }

    // MARK: Emoji

    private func setupEmoji() {
        emojiView.isHidden = true
        view.addSubview(emojiView)
        emojiTitle.font = .systemFont(ofSize: 12, weight: .semibold)
        emojiView.addSubview(emojiTitle)
        emojiHint.font = .systemFont(ofSize: 14)
        emojiHint.textAlignment = .center
        emojiHint.numberOfLines = 2
        emojiHint.text = "Bu yerda oxirgi smayliklar böladi\nЗдесь будут недавние смайлики"
        emojiView.addSubview(emojiHint)
        emojiScroll.showsVerticalScrollIndicator = false
        emojiScroll.alwaysBounceVertical = true
        let tap = UITapGestureRecognizer(target: self, action: #selector(emojiTapped(_:)))
        emojiScroll.addGestureRecognizer(tap)
        emojiView.addSubview(emojiScroll)

        let abc = UIButton(type: .system)
        abc.titleLabel?.font = .systemFont(ofSize: 16)
        abc.tag = -1
        abc.addTarget(self, action: #selector(emojiTabTapped(_:)), for: .touchUpInside)
        emojiTabButtons.append(abc)
        for (i, icon) in Emojis.icons.enumerated() {
            let b = UIButton(type: .custom)
            b.setTitle(icon, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 19)
            b.layer.cornerRadius = 8
            b.tag = i
            b.addTarget(self, action: #selector(emojiTabTapped(_:)), for: .touchUpInside)
            emojiTabButtons.append(b)
        }
        let del = UIButton(type: .system)
        del.setImage(UIImage(systemName: "delete.left"), for: .normal)
        del.tag = -2
        del.addTarget(self, action: #selector(emojiDeleteDown), for: .touchDown)
        del.addTarget(self, action: #selector(emojiDeleteUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        emojiTabButtons.append(del)
        for b in emojiTabButtons { emojiView.addSubview(b) }
    }

    private func openEmoji() {
        mode = .emoji
        hidePopup()
        touchKeys.removeAll()
        armed.removeAll()
        keysView.isHidden = true
        bar.isHidden = true
        emojiView.isHidden = false
        showEmojiCategory(prefs.recent.isEmpty ? 1 : 0)
    }

    private func closeEmoji() {
        mode = .letters
        emojiView.isHidden = true
        keysView.isHidden = false
        bar.isHidden = false
        buildKeys()
        updateAutoShift()
        updateSuggestions()
    }

    private func showEmojiCategory(_ cat: Int) {
        emojiCat = cat
        emojiItems = cat == 0 ? prefs.recent : Emojis.list(cat)
        for l in emojiLabels { l.removeFromSuperview() }
        emojiLabels = emojiItems.map { e in
            let l = UILabel()
            l.text = e
            l.font = .systemFont(ofSize: 30)
            l.textAlignment = .center
            emojiScroll.addSubview(l)
            return l
        }
        emojiHint.isHidden = !emojiItems.isEmpty
        emojiTitle.text = Emojis.titles[cat]
        emojiScroll.contentOffset = .zero
        styleEmoji()
        layoutEmoji()
    }

    private func styleEmoji() {
        emojiTitle.textColor = textColor.withAlphaComponent(0.55)
        emojiHint.textColor = textColor.withAlphaComponent(0.55)
        for b in emojiTabButtons {
            if b.tag == -1 {
                b.setTitle(isCyrillic ? "АБВ" : "ABC", for: .normal)
                b.setTitleColor(textColor, for: .normal)
            } else if b.tag == -2 {
                b.tintColor = textColor
            } else {
                b.backgroundColor = b.tag == emojiCat ? textColor.withAlphaComponent(0.15) : .clear
            }
        }
    }

    private func layoutEmoji() {
        let W = emojiView.bounds.width
        let H = emojiView.bounds.height
        guard W > 0, H > 0 else { return }
        let tabsH: CGFloat = 44
        let capH: CGFloat = 26
        emojiTitle.frame = CGRect(x: 12, y: 6, width: W - 24, height: 16)
        emojiScroll.frame = CGRect(x: 0, y: capH, width: W, height: H - capH - tabsH)
        emojiHint.frame = emojiScroll.frame
        let cw = W / 8
        let ch: CGFloat = 44
        for (i, l) in emojiLabels.enumerated() {
            l.frame = CGRect(x: CGFloat(i % 8) * cw, y: CGFloat(i / 8) * ch, width: cw, height: ch)
        }
        let rowsN = (emojiLabels.count + 7) / 8
        emojiScroll.contentSize = CGSize(width: W, height: CGFloat(rowsN) * ch)
        let uw = W / CGFloat(Emojis.icons.count + 3)
        var x: CGFloat = 0
        for (i, b) in emojiTabButtons.enumerated() {
            let w = (i == 0 || i == emojiTabButtons.count - 1) ? uw * 1.5 : uw
            b.frame = CGRect(x: x, y: H - tabsH + 4, width: w, height: tabsH - 8)
            x += w
        }
    }

    @objc private func emojiTapped(_ g: UITapGestureRecognizer) {
        let p = g.location(in: emojiScroll)
        let cw = emojiScroll.bounds.width / 8
        guard cw > 0, p.x >= 0, p.y >= 0 else { return }
        let idx = Int(p.y / 44) * 8 + min(7, Int(p.x / cw))
        guard idx >= 0, idx < emojiItems.count else { return }
        clickFeedback()
        let e = emojiItems[idx]
        insert(e)
        prefs.addRecent(e)
        lastOriginal = nil
        lastReplacement = nil
    }

    @objc private func emojiTabTapped(_ b: UIButton) {
        clickFeedback()
        if b.tag == -1 {
            closeEmoji()
        } else if b.tag >= 0 {
            showEmojiCategory(b.tag)
        }
    }

    @objc private func emojiDeleteDown() {
        clickFeedback()
        deleteBegan()
    }

    @objc private func emojiDeleteUp() {
        deleteEnded()
    }

    // MARK: Settings (⚙)

    private func setupSettings() {
        settingsView.isHidden = true
        view.addSubview(settingsView)
        settingsTitle.text = "Sozlamalar / Настройки"
        settingsTitle.font = .systemFont(ofSize: 17, weight: .semibold)
        settingsView.addSubview(settingsTitle)
        settingsDone.setTitle("Tayyor / Готово", for: .normal)
        settingsDone.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        settingsDone.addTarget(self, action: #selector(closeSettings), for: .touchUpInside)
        settingsView.addSubview(settingsDone)
        settingsView.addSubview(settingsScroll)
        settingsStack.axis = .vertical
        settingsStack.spacing = 10
        settingsStack.translatesAutoresizingMaskIntoConstraints = false
        settingsScroll.addSubview(settingsStack)
        NSLayoutConstraint.activate([
            settingsStack.leadingAnchor.constraint(equalTo: settingsScroll.contentLayoutGuide.leadingAnchor, constant: 14),
            settingsStack.trailingAnchor.constraint(equalTo: settingsScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            settingsStack.topAnchor.constraint(equalTo: settingsScroll.contentLayoutGuide.topAnchor, constant: 4),
            settingsStack.bottomAnchor.constraint(equalTo: settingsScroll.contentLayoutGuide.bottomAnchor, constant: -16),
            settingsStack.widthAnchor.constraint(equalTo: settingsScroll.frameLayoutGuide.widthAnchor, constant: -28)
        ])
        colorStack.axis = .vertical
        colorStack.spacing = 8
        settingsMessage.font = .systemFont(ofSize: 13)
        settingsMessage.textColor = .systemRed
        settingsMessage.numberOfLines = 0
        setupGlow()
    }

    // MARK: Settings animation: glowing frame with sparkles, rows appear from a blur with a blue wave
    // (the same look as the «Improve» animation in Telegram).

    private let glowView = UIView()
    private let glowGradient = CAGradientLayer()
    private let glowMask = CAShapeLayer()
    private let sparkles = CAEmitterLayer()
    private var glowToken = 0

    private func setupGlow() {
        glowView.isUserInteractionEnabled = false
        glowView.alpha = 0
        glowGradient.colors = [UIColor.systemBlue.cgColor, UIColor.systemPurple.cgColor,
                               UIColor.systemTeal.cgColor, UIColor.systemBlue.cgColor]
        glowGradient.startPoint = CGPoint(x: 0, y: 0)
        glowGradient.endPoint = CGPoint(x: 1, y: 1)
        glowMask.fillColor = UIColor.clear.cgColor
        glowMask.strokeColor = UIColor.white.cgColor
        glowMask.lineWidth = 3
        glowGradient.mask = glowMask
        glowView.layer.addSublayer(glowGradient)
        glowView.layer.shadowColor = UIColor.systemBlue.cgColor
        glowView.layer.shadowRadius = 9
        glowView.layer.shadowOpacity = 0.9
        glowView.layer.shadowOffset = .zero

        let cell = CAEmitterCell()
        cell.contents = sparkleImage()
        cell.birthRate = 45
        cell.lifetime = 1.1
        cell.lifetimeRange = 0.4
        cell.velocity = 10
        cell.velocityRange = 12
        cell.emissionRange = .pi * 2
        cell.scale = 0.45
        cell.scaleRange = 0.35
        cell.alphaSpeed = -0.9
        cell.color = UIColor(red: 0.65, green: 0.82, blue: 1, alpha: 1).cgColor
        sparkles.emitterCells = [cell]
        sparkles.emitterShape = .rectangle
        sparkles.emitterMode = .outline
        sparkles.renderMode = .additive
        sparkles.birthRate = 0
        glowView.layer.addSublayer(sparkles)
        settingsView.addSubview(glowView)
    }

    private func sparkleImage() -> CGImage? {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        return r.image { ctx in
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 8, height: 8))
        }.cgImage
    }

    private func layoutGlow() {
        let bounds = settingsView.bounds
        let frame = bounds.insetBy(dx: 2, dy: 2)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glowView.frame = bounds
        glowGradient.frame = bounds
        glowMask.frame = bounds
        glowMask.path = UIBezierPath(roundedRect: frame, cornerRadius: 20).cgPath
        sparkles.frame = bounds
        sparkles.emitterPosition = CGPoint(x: frame.midX, y: frame.midY)
        sparkles.emitterSize = frame.size
        CATransaction.commit()
    }

    /// Glowing frame with sparkles for a moment, then it fades away.
    private func playGlow() {
        glowToken += 1
        let token = glowToken
        settingsView.bringSubviewToFront(glowView)
        layoutGlow()
        let blue = UIColor.systemBlue.cgColor
        let purple = UIColor.systemPurple.cgColor
        let teal = UIColor.systemTeal.cgColor
        let flow = CABasicAnimation(keyPath: "colors")
        flow.fromValue = [blue, purple, teal, blue]
        flow.toValue = [teal, blue, purple, teal]
        flow.duration = 0.7
        flow.autoreverses = true
        flow.repeatCount = .infinity
        glowGradient.add(flow, forKey: "flow")
        let turn = CABasicAnimation(keyPath: "startPoint")
        turn.fromValue = CGPoint(x: 0, y: 0)
        turn.toValue = CGPoint(x: 1, y: 0)
        turn.duration = 1.4
        turn.repeatCount = .infinity
        glowGradient.add(turn, forKey: "turn")
        sparkles.beginTime = CACurrentMediaTime()
        sparkles.birthRate = 1
        UIView.animate(withDuration: 0.25) { self.glowView.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self = self, self.glowToken == token else { return }
            self.sparkles.birthRate = 0
            UIView.animate(withDuration: 0.6, animations: {
                self.glowView.alpha = 0
            }, completion: { _ in
                if self.glowToken == token { self.glowGradient.removeAllAnimations() }
            })
        }
    }

    private func stopGlow() {
        glowToken += 1
        sparkles.birthRate = 0
        glowView.alpha = 0
        glowGradient.removeAllAnimations()
    }

    /// Labels whose colour can be animated (not the ones inside buttons or segmented controls).
    private func waveLabels(in v: UIView) -> [UILabel] {
        if let l = v as? UILabel { return [l] }
        if v is UIButton || v is UISegmentedControl || v is UISwitch || v is UISlider { return [] }
        return v.subviews.flatMap { waveLabels(in: $0) }
    }

    /// The list sharpens out of a blur and the rows appear one after another with a blue wave over the text.
    private func revealSettings() {
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: isDark ? .dark : .light))
        blur.frame = settingsScroll.frame
        blur.isUserInteractionEnabled = false
        settingsView.insertSubview(blur, aboveSubview: settingsScroll)
        UIView.animate(withDuration: 0.55, delay: 0, options: [.curveEaseOut], animations: {
            blur.effect = nil
        }, completion: { _ in
            blur.removeFromSuperview()
        })
        for (i, row) in settingsStack.arrangedSubviews.enumerated() {
            let delay = 0.035 * Double(min(i, 24))
            row.alpha = 0
            row.transform = CGAffineTransform(translationX: 0, y: 10)
            let labels = waveLabels(in: row)
            let colors = labels.map { $0.textColor }
            for l in labels { l.textColor = UIColor.systemBlue }
            UIView.animate(withDuration: 0.35, delay: delay, options: [.curveEaseOut, .allowUserInteraction], animations: {
                row.alpha = 1
                row.transform = .identity
            }, completion: nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.3) {
                for (l, c) in zip(labels, colors) {
                    UIView.transition(with: l, duration: 0.45, options: [.transitionCrossDissolve, .allowUserInteraction], animations: {
                        l.textColor = c
                    }, completion: nil)
                }
            }
        }
    }

    private func layoutSettings() {
        let W = settingsView.bounds.width
        let H = settingsView.bounds.height
        settingsTitle.frame = CGRect(x: 110, y: 8, width: max(0, W - 220), height: 36)
        settingsDone.frame = CGRect(x: W - 154, y: 8, width: 146, height: 36)
        settingsScroll.frame = CGRect(x: 0, y: 48, width: W, height: max(0, H - 48))
        layoutGlow()
    }

    private func sectionLabel(_ t: String) -> UILabel {
        let l = UILabel()
        l.text = t
        l.font = .systemFont(ofSize: 13, weight: .semibold)
        l.textColor = .secondaryLabel
        l.numberOfLines = 0
        return l
    }

    private func switchRow(_ title: String, _ on: Bool, _ action: @escaping (UISwitch) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 15)
        l.numberOfLines = 0
        // A long title wraps onto the next line instead of pushing the switch off the screen.
        l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        l.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let s = UISwitch()
        s.isOn = on
        s.setContentHuggingPriority(.required, for: .horizontal)
        s.setContentCompressionResistancePriority(.required, for: .horizontal)
        s.addAction(UIAction { [weak s] _ in
            if let s = s { action(s) }
        }, for: .valueChanged)
        row.addArrangedSubview(l)
        row.addArrangedSubview(s)
        return row
    }

    private func segRow(_ title: String, _ items: [String], _ sel: Int, _ action: @escaping (Int) -> Void) -> UIView {
        let v = UIStackView()
        v.axis = .vertical
        v.spacing = 4
        v.addArrangedSubview(sectionLabel(title))
        let seg = UISegmentedControl(items: items)
        seg.selectedSegmentIndex = sel
        seg.addAction(UIAction { [weak seg] _ in
            if let seg = seg { action(seg.selectedSegmentIndex) }
        }, for: .valueChanged)
        v.addArrangedSubview(seg)
        return v
    }

    private func swatchRow(_ selected: Int, _ action: @escaping (Int) -> Void) -> UIView {
        let sv = UIScrollView()
        sv.showsHorizontalScrollIndicator = false
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        for c in KeyPrefs.swatches {
            let b = UIButton(type: .custom)
            b.backgroundColor = rgb(c)
            b.layer.cornerRadius = 15
            b.layer.borderWidth = c == selected ? 3 : 1
            b.layer.borderColor = (c == selected ? UIColor.systemBlue : UIColor(white: 0.5, alpha: 0.5)).cgColor
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 30).isActive = true
            b.heightAnchor.constraint(equalToConstant: 30).isActive = true
            b.addAction(UIAction { _ in action(c) }, for: .touchUpInside)
            row.addArrangedSubview(b)
        }
        sv.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: sv.contentLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: sv.contentLayoutGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: sv.contentLayoutGuide.topAnchor, constant: 2),
            row.bottomAnchor.constraint(equalTo: sv.contentLayoutGuide.bottomAnchor, constant: -2),
            sv.heightAnchor.constraint(equalToConstant: 34)
        ])
        return sv
    }

    private func buttonRow(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 15)
        b.titleLabel?.numberOfLines = 0
        b.contentHorizontalAlignment = .leading
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    /// ⚙: the settings open full screen in the app; if that is not possible, inside the keyboard.
    /// The App Store build always opens them inside the keyboard: App Store rule 4.4.1 does not let
    /// a keyboard open other apps (the full-screen settings are in the Uzbek Keys app itself).
    @objc private func openSettings() {
        #if APPSTORE
        showKeyboardSettings()
        return
        #endif
        guard sharedSettings, let url = URL(string: "uzbekkeys://settings") else {
            showKeyboardSettings()
            return
        }
        clickFeedback()
        hidePopup()
        openContainingApp(url) { [weak self] ok in
            if !ok { self?.showKeyboardSettings() }
        }
    }

    private func showKeyboardSettings() {
        clickFeedback()
        hidePopup()
        settingsView.backgroundColor = .systemGroupedBackground
        settingsView.overrideUserInterfaceStyle = isDark ? .dark : .light
        settingsTitle.textColor = textColor
        settingsMessage.text = nil
        buildSettingsContent()
        settingsView.isHidden = false
        keysView.isHidden = true
        bar.isHidden = true
        emojiView.isHidden = true
        heightConstraint?.constant = keyboardHeight
        view.setNeedsLayout()
        layoutSettings()
        settingsScroll.contentOffset = .zero
        // Start the animation once the settings have their final size.
        DispatchQueue.main.async { [weak self] in
            guard let self = self, !self.settingsView.isHidden else { return }
            self.view.layoutIfNeeded()
            self.layoutSettings()
            self.revealSettings()
            self.playGlow()
        }
    }

    @objc private func closeSettings() {
        stopGlow()
        settingsView.isHidden = true
        keysView.isHidden = false
        bar.isHidden = false
        mode = .letters
        applySettings()
        updateAutoShift()
        updateSuggestions()
    }

    private func applySettings() {
        loadSettings()
        heightConstraint?.constant = keyboardHeight
        refreshAppearance(force: true)
        buildKeys()
        view.setNeedsLayout()
    }

    /// Text in the language chosen at the top of the settings.
    private func t(_ uz: String, _ ru: String, _ en: String) -> String {
        switch prefs.ui {
        case 0: return uz
        case 2: return en
        default: return ru
        }
    }

    // MARK: iPhone-style settings: grouped rounded cards, coloured icons, switches, thin separators

    private func iconView(_ symbolName: String, _ color: UIColor) -> UIView {
        let box = UIView()
        box.backgroundColor = color
        box.layer.cornerRadius = 7
        box.translatesAutoresizingMaskIntoConstraints = false
        box.widthAnchor.constraint(equalToConstant: 29).isActive = true
        box.heightAnchor.constraint(equalToConstant: 29).isActive = true
        let iv = UIImageView(image: UIImage(systemName: symbolName,
                                            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)))
        iv.tintColor = .white
        iv.contentMode = .center
        iv.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(iv)
        NSLayoutConstraint.activate([
            iv.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            iv.centerYAnchor.constraint(equalTo: box.centerYAnchor)
        ])
        return box
    }

    private func flagIcon(_ flag: String) -> UIView {
        let l = UILabel()
        l.text = flag
        l.font = .systemFont(ofSize: 24)
        l.textAlignment = .center
        l.translatesAutoresizingMaskIntoConstraints = false
        l.widthAnchor.constraint(equalToConstant: 29).isActive = true
        return l
    }

    private func footnote(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 13)
        l.textColor = .secondaryLabel
        l.numberOfLines = 0
        return l
    }

    private func padded(_ v: UIView) -> UIView {
        let s = UIStackView(arrangedSubviews: [v])
        s.isLayoutMarginsRelativeArrangement = true
        s.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        return s
    }

    /// One row: icon, title (and subtitle), and a control on the right.
    private func cellRow(_ icon: UIView?, _ title: String, _ subtitle: String? = nil, _ accessory: UIView? = nil) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 46).isActive = true
        if let icon = icon { row.addArrangedSubview(icon) }
        let texts = UIStackView()
        texts.axis = .vertical
        texts.spacing = 1
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 17)
        l.textColor = .label
        l.numberOfLines = 0
        l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        l.setContentHuggingPriority(.defaultLow, for: .horizontal)
        texts.addArrangedSubview(l)
        if let sub = subtitle {
            let s = footnote(sub)
            s.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            texts.addArrangedSubview(s)
        }
        row.addArrangedSubview(texts)
        if let a = accessory {
            a.setContentHuggingPriority(.required, for: .horizontal)
            a.setContentCompressionResistancePriority(.required, for: .horizontal)
            row.addArrangedSubview(a)
        }
        return row
    }

    private func switchCell(_ icon: UIView?, _ title: String, _ subtitle: String?, _ on: Bool,
                            _ action: @escaping (UISwitch) -> Void) -> UIView {
        let s = UISwitch()
        s.isOn = on
        s.addAction(UIAction { [weak s] _ in
            if let s = s { action(s) }
        }, for: .valueChanged)
        return cellRow(icon, title, subtitle, s)
    }

    private func sliderCell(_ icon: UIView?, _ title: String, value: Int, max: Int,
                            onEnd: (() -> Void)? = nil, _ action: @escaping (Int) -> Void) -> UIView {
        let valueLabel = UILabel()
        valueLabel.text = "\(value)%"
        valueLabel.font = .systemFont(ofSize: 17)
        valueLabel.textColor = .secondaryLabel
        let top = cellRow(icon, title, nil, valueLabel)
        let slider = UISlider()
        slider.minimumValue = 0
        slider.maximumValue = Float(max)
        slider.value = Float(value)
        slider.addAction(UIAction { [weak slider, weak valueLabel] _ in
            guard let slider = slider else { return }
            let v = Int(slider.value.rounded())
            valueLabel?.text = "\(v)%"
            action(v)
        }, for: .valueChanged)
        if let onEnd = onEnd {
            slider.addAction(UIAction { _ in onEnd() }, for: [.touchUpInside, .touchUpOutside])
        }
        let box = UIStackView(arrangedSubviews: [slider])
        box.isLayoutMarginsRelativeArrangement = true
        box.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 10, right: 16)
        let wrap = UIStackView(arrangedSubviews: [top, box])
        wrap.axis = .vertical
        return wrap
    }

    private func segCell(_ icon: UIView?, _ title: String, _ items: [String], _ sel: Int,
                         _ action: @escaping (Int) -> Void) -> UIStackView {
        let top = cellRow(icon, title)
        let seg = UISegmentedControl(items: items)
        seg.selectedSegmentIndex = sel
        seg.addAction(UIAction { [weak seg] _ in
            if let seg = seg { action(seg.selectedSegmentIndex) }
        }, for: .valueChanged)
        let box = UIStackView(arrangedSubviews: [seg])
        box.isLayoutMarginsRelativeArrangement = true
        box.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 12, right: 16)
        let wrap = UIStackView(arrangedSubviews: [top, box])
        wrap.axis = .vertical
        return wrap
    }

    /// A tappable row (like «Clear» in iPhone Settings).
    private func actionCell(_ icon: UIView?, _ title: String, color: UIColor, _ action: @escaping () -> Void) -> UIView {
        let row = cellRow(icon, title)
        if let texts = row.arrangedSubviews.first(where: { $0 is UIStackView }) as? UIStackView,
           let l = texts.arrangedSubviews.first as? UILabel {
            l.textColor = color
        }
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        row.addSubview(b)
        NSLayoutConstraint.activate([
            b.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            b.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            b.topAnchor.constraint(equalTo: row.topAnchor),
            b.bottomAnchor.constraint(equalTo: row.bottomAnchor)
        ])
        return row
    }

    private func separatorLine() -> UIView {
        let box = UIView()
        let line = UIView()
        line.backgroundColor = .separator
        line.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(line)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            line.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 57),
            line.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            line.topAnchor.constraint(equalTo: box.topAnchor),
            line.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])
        return box
    }

    /// A rounded group of rows with thin separators between them.
    private func card(_ cells: [UIView]) -> UIView {
        let v = UIStackView()
        v.axis = .vertical
        v.backgroundColor = .secondarySystemGroupedBackground
        v.layer.cornerRadius = 12
        v.layer.cornerCurve = .continuous
        v.clipsToBounds = true
        for (i, c) in cells.enumerated() {
            if i > 0 { v.addArrangedSubview(separatorLine()) }
            v.addArrangedSubview(c)
        }
        return v
    }

    private func section(_ header: String?, _ cells: [UIView], footer: UIView? = nil) -> UIView {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 7
        if let h = header {
            let l = footnote(h.uppercased())
            s.addArrangedSubview(padded(l))
        }
        s.addArrangedSubview(card(cells))
        if let f = footer { s.addArrangedSubview(f) }
        return s
    }

    private func buildSettingsContent() {
        for v in settingsStack.arrangedSubviews { v.removeFromSuperview() }
        settingsStack.spacing = 24
        let p = prefs
        settingsTitle.text = t("Sozlamalar", "Настройки", "Settings")
        settingsTitle.textAlignment = .center
        settingsDone.setTitle(t("Tayyor", "Готово", "Done"), for: .normal)
        settingsDone.contentHorizontalAlignment = .trailing
        paintLabel.text = t("Tugmalarga bosing — böyaladi", "Нажимайте на клавиши — они окрасятся", "Tap keys to paint them")
        paintDone.setTitle(t("Tayyor", "Готово", "Done"), for: .normal)

        // Language of the settings: Özb / Рус / Eng.
        let langSeg = UISegmentedControl(items: ["Özb", "Рус", "Eng"])
        langSeg.selectedSegmentIndex = p.ui
        langSeg.addAction(UIAction { [weak self, weak langSeg] _ in
            guard let self = self, let s = langSeg else { return }
            self.prefs.ui = s.selectedSegmentIndex
            self.buildSettingsContent()
            self.settingsView.layoutIfNeeded()
            self.revealSettings()
            self.playGlow()
        }, for: .valueChanged)
        settingsStack.addArrangedSubview(langSeg)

        // Keyboards
        var keyboards: [UIView] = []
        for (i, id) in KeyPrefs.langIds.enumerated() where KeyPrefs.available.contains(id) {
            keyboards.append(switchCell(flagIcon(KeyPrefs.flags[i]), KeyPrefs.names[i], KeyPrefs.descs[i],
                                        p.enabledLangs.contains(id)) { [weak self] s in
                guard let self = self else { return }
                if self.prefs.setLang(id, on: s.isOn) {
                    self.settingsMessage.text = nil
                } else {
                    s.setOn(true, animated: true)
                    self.settingsMessage.text = self.t("Hech bölmasa bitta klaviatura kerak",
                                                       "Нужна хотя бы одна клавиатура",
                                                       "At least one keyboard is needed")
                }
                self.loadSettings()
            })
        }
        settingsMessage.text = nil
        settingsStack.addArrangedSubview(section(t("Klaviaturalar", "Клавиатуры", "Keyboards"), keyboards,
                                                 footer: padded(settingsMessage)))

        // Typing
        let typing: [UIView] = [
            switchCell(iconView("character.cursor.ibeam", .systemGreen),
                       t("Harflarni almaştiriş", "Замена букв", "Replace letters"), "o' → ö, g' → ğ, sh → ş, ch → ç",
                       p.replace) { [weak self] s in self?.prefs.replace = s.isOn },
            switchCell(iconView("text.bubble.fill", .systemOrange),
                       t("Tezkor iboralar", "Быстрые фразы", "Quick phrases"), "aa, Aa, AA → Assalomu Alaykum · vv · rr",
                       p.phrases) { [weak self] s in self?.prefs.phrases = s.isOn },
            switchCell(iconView("lightbulb.fill", .systemYellow),
                       t("Söz takliflari", "Подсказки слов", "Word suggestions"), nil,
                       p.suggest) { [weak self] s in self?.prefs.suggest = s.isOn }
        ]
        settingsStack.addArrangedSubview(section(t("Yoziş", "Ввод", "Typing"), typing))

        // Sound and vibration
        let volCell = sliderCell(iconView("speaker.wave.2.fill", .systemPink),
                                 t("Ovoz balandligi", "Громкость клавиш", "Click volume"),
                                 value: p.volume, max: 100, onEnd: { [weak self] in self?.clickFeedback() }) { [weak self] v in
            self?.prefs.volume = v
            self?.volume = v
        }
        let hapticCell = switchCell(iconView("iphone.radiowaves.left.and.right", .systemPurple),
                                    t("Tebraniş", "Вибрация при нажатии", "Vibration"), nil, p.haptic) { [weak self] s in
            self?.prefs.haptic = s.isOn
            self?.hapticOn = s.isOn
        }
        let soundFooter: UIView? = hasFullAccess ? nil : padded(footnote(t(
            "Ovoz va tebraniş uçun: Sozlamalar → Klaviatura → Uzbek Keys → «Töliq ruxsat».",
            "Для звука и вибрации: Настройки → Клавиатура → Uzbek Keys → «Полный доступ».",
            "For sound and vibration: Settings → Keyboard → Uzbek Keys → «Allow Full Access».")))
        settingsStack.addArrangedSubview(section(t("Ovoz va tebraniş", "Звук и вибрация", "Sound and vibration"),
                                                 [volCell, hapticCell], footer: soundFooter))

        // Look
        let colorCell = segCell(iconView("paintpalette.fill", .systemBlue), t("Tugmalar rangi", "Цвет клавиш", "Key colour"),
                                ["Apple", t("Bir rang", "Один", "One"), t("Kamalak", "Радуга", "Rainbow"),
                                 t("Har biri", "Каждая", "Each")], p.colorMode) { [weak self] i in
            self?.prefs.colorMode = i
            self?.loadSettings()
            self?.rebuildColorStack()
        }
        colorStack.isLayoutMarginsRelativeArrangement = true
        colorStack.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 10, right: 16)
        colorCell.addArrangedSubview(colorStack)
        rebuildColorStack()
        let trCell = sliderCell(iconView("circle.lefthalf.filled", .systemGray),
                                t("Şaffoflik", "Прозрачность клавиш", "Key transparency"),
                                value: p.transparency, max: 90) { [weak self] v in
            self?.prefs.transparency = v
        }
        let brCell = sliderCell(iconView("sun.max.fill", .systemOrange),
                                t("Tugmalar yorqinligi", "Яркость клавиш", "Key brightness"),
                                value: p.brightness, max: 100) { [weak self] v in
            self?.prefs.brightness = v
        }
        let shapeCell = segCell(iconView("square.on.circle", .systemTeal), t("Tugmalar şakli", "Форма клавиш", "Key shape"),
                                ["Apple", t("Yumaloq", "Скруглённые", "Rounded"), t("Dumaloq", "Круглые", "Round")],
                                p.shape) { [weak self] i in self?.prefs.shape = i }
        let weightCell = segCell(iconView("bold", .systemBrown), t("Harflar qalinligi", "Жирность букв", "Letter weight"),
                                 [t("Ingiçka", "Тонкий", "Light"), t("Oddiy", "Обычный", "Regular"),
                                  t("Örta", "Средний", "Medium"), t("Qalin", "Жирный", "Bold")],
                                 p.weight) { [weak self] i in self?.prefs.weight = i }
        let themeCell = segCell(iconView("moon.fill", .systemIndigo), t("Mavzu", "Тема", "Theme"),
                                [t("Telefondagidek", "Как в телефоне", "Like the phone"),
                                 t("Yoruğ", "Светлая", "Light"), t("Qoronği", "Тёмная", "Dark")],
                                p.theme) { [weak self] i in self?.prefs.theme = i }
        settingsStack.addArrangedSubview(section(t("Körinişi", "Внешний вид", "Look"),
                                                 [colorCell, trCell, brCell, shapeCell, weightCell, themeCell]))

        // Word memory
        let memNote = footnote(t("Klaviatura köp yozgan sözlaringizni eslab qoladi.",
                                 "Клавиатура запоминает ваши частые слова для подсказок.",
                                 "The keyboard remembers the words you type often for suggestions."))
        let clearCell = actionCell(iconView("trash.fill", .systemRed),
                                   t("Söz xotirasini tozalaş", "Очистить память слов", "Clear word memory"),
                                   color: .systemRed) { [weak self, weak memNote] in
            guard let self = self else { return }
            self.memory.clear()
            self.clickFeedback()
            memNote?.text = self.t("Tozalandi.", "Очищено.", "Cleared.")
        }
        settingsStack.addArrangedSubview(section(nil, [clearCell], footer: padded(memNote)))

        let footer = footnote("Uzbek Keys · by işax")
        footer.textAlignment = .center
        settingsStack.addArrangedSubview(footer)
    }

    private func rebuildColorStack() {
        for v in colorStack.arrangedSubviews { v.removeFromSuperview() }
        let p = prefs
        switch p.colorMode {
        case 1:
            colorStack.addArrangedSubview(sectionLabel(t("Harflar", "Буквы", "Letters")))
            colorStack.addArrangedSubview(swatchRow(p.oneColor) { [weak self] c in
                self?.prefs.oneColor = c
                self?.rebuildColorStack()
            })
            colorStack.addArrangedSubview(sectionLabel(t("Xizmat tugmalari (⇧ ⌫ 123 ↵)", "Служебные клавиши (⇧ ⌫ 123 ↵)",
                                                         "Function keys (⇧ ⌫ 123 ↵)")))
            colorStack.addArrangedSubview(swatchRow(p.oneSpecial) { [weak self] c in
                self?.prefs.oneSpecial = c
                self?.rebuildColorStack()
            })
        case 3:
            colorStack.addArrangedSubview(sectionLabel(t("Rangni tanlang, keyin «Böyaş»", "Выберите цвет, затем «Красить»",
                                                         "Pick a colour, then «Paint»")))
            colorStack.addArrangedSubview(swatchRow(p.brush) { [weak self] c in
                self?.prefs.brush = c
                self?.rebuildColorStack()
            })
            colorStack.addArrangedSubview(buttonRow("🖌 " + t("Böyaş", "Красить клавиши", "Paint keys")) { [weak self] in
                self?.startPainting()
            })
            colorStack.addArrangedSubview(buttonRow(t("Ranglarni tiklaş", "Сбросить цвета", "Reset colours")) { [weak self] in
                guard let self = self else { return }
                self.prefs.custom = [:]
                self.settingsMessage.text = self.t("Tiklandi", "Сброшено", "Reset")
            })
        default:
            break
        }
    }

    private func startPainting() {
        closeSettings()
        painting = true
        updateBar()
    }

    @objc private func stopPainting() {
        painting = false
        updateBar()
    }

    // MARK: Building and layout

    private func currentRows() -> [[String]] {
        var rs: [[String]]
        switch mode {
        case .symbols, .symbols2:
            let ru = lang == "RU"
            let src = mode == .symbols ? (ru ? symbolsRowsRu : symbolsRows) : (ru ? symbols2RowsRu : symbols2Rows)
            rs = [src[0], src[1], [mode == .symbols ? "SYM2" : "SYM1"] + src[2] + ["DEL"]]
        default:
            let src = letterRows
            rs = [src[0].map { String($0) }, src[1].map { String($0) }, ["SHIFT"] + src[2].map { String($0) } + ["DEL"]]
        }
        var bottom = [mode == .symbols || mode == .symbols2 ? "ABC" : "SYM1"]
        if langCount > 1 || needsInputModeSwitchKey { bottom.append("LANG") }
        bottom.append("EMOJI")
        // öğ (letter replacements on/off) is in the bar at the top, on the right.
        bottom.append("SPACE")
        bottom.append("RET")
        rs.append(bottom)
        return rs
    }

    private func buildKeys() {
        let prevStage = busy(8); defer { mainStage = prevStage }
        hidePopup()
        for k in rows.joined() { k.removeFromSuperview() }
        var idx = 0
        var built: [[KeyView]] = []
        for ids in currentRows() {
            var row: [KeyView] = []
            for id in ids {
                let k = KeyView(id: id)
                k.index = idx
                idx += 1
                keysView.addSubview(k)
                row.append(k)
            }
            built.append(row)
        }
        rows = built
        keyCount = max(1, idx)
        restyleKeys()
        layoutAll()
    }

    private func layoutAll() {
        let prevStage = busy(7); defer { mainStage = prevStage }
        let W = view.bounds.width
        let H = view.bounds.height
        guard W > 0, H > 0 else { return }
        let bh = barHeight
        bar.frame = CGRect(x: 0, y: 0, width: W, height: bh)
        layoutBar()
        keysView.frame = CGRect(x: 0, y: bh - touchExtra, width: W, height: H - bh + touchExtra)
        emojiView.frame = view.bounds
        settingsView.frame = view.bounds
        if mode == .emoji { layoutEmoji() }
        if !settingsView.isHidden { layoutSettings() }
        guard rows.count >= 4 else { return }

        let KH = H - bh
        let land = isLandscape
        let side: CGFloat = land ? 5 : 6
        let g10: CGFloat = 6
        let topPad: CGFloat = land ? 6 : 8
        let bottomPad: CGFloat = land ? 4 : 6
        let rowGap: CGFloat = land ? 7 : 11
        let keyH = max(20, (KH - topPad - bottomPad - 3 * rowGap) / 4)
        let cols = max(10, max(rows[0].count, rows[1].count))
        let gap: CGFloat = cols > 10 ? 4.5 : g10
        let unit = (W - 2 * side - CGFloat(cols - 1) * gap) / CGFloat(cols)
        let unit10 = (W - 2 * side - 9 * g10) / 10
        gridTop = topPad + touchExtra
        gridKeyH = keyH
        gridGap = rowGap

        for (r, row) in rows.enumerated() {
            let y = topPad + touchExtra + CGFloat(r) * (keyH + rowGap)
            var frames: [CGRect] = []
            func add(_ x: CGFloat, _ w: CGFloat) {
                frames.append(CGRect(x: x, y: y, width: w, height: keyH))
            }
            if r < 2 {
                let n = CGFloat(row.count)
                var x = (W - (n * unit + (n - 1) * gap)) / 2
                for _ in row { add(x, unit); x += unit + gap }
            } else if r == 2 {
                let m = row.count - 2
                let mf = CGFloat(m)
                if mode == .letters || mode == .emoji {
                    var wide = unit10 * 1.3 + 2
                    var lw = unit
                    var need = mf * lw + (mf - 1) * gap + 2 * wide + 2 * g10 + 2 * side
                    if need > W {
                        wide = max(unit, wide - (need - W) / 2)
                        need = mf * lw + (mf - 1) * gap + 2 * wide + 2 * gap + 2 * side
                        if need > W { lw = (W - 2 * side - 2 * wide - (mf + 1) * gap) / mf }
                    }
                    add(side, wide)
                    var x = (W - (mf * lw + (mf - 1) * gap)) / 2
                    for _ in 0..<m { add(x, lw); x += lw + gap }
                    add(W - side - wide, wide)
                } else {
                    let wide = unit10 * 1.3 + 2
                    let inner = W - 2 * side - 2 * wide - 4 * g10
                    let w = (inner - (mf - 1) * g10) / mf
                    add(side, wide)
                    var x = side + wide + 2 * g10
                    for _ in 0..<m { add(x, w); x += w + g10 }
                    add(W - side - wide, wide)
                }
            } else {
                let fixed: [CGFloat] = row.map { k in
                    switch k.id {
                    case "SPACE": return 0
                    case "RET": return unit10 * 1.9
                    case "LANG": return unit10 * (langCount > 1 ? 1.5 : 1.1)
                    case "EMOJI", "TOGGLE": return unit10 * 1.05
                    default: return unit10 * 1.25
                    }
                }
                let used = fixed.reduce(0, +) + CGFloat(row.count - 1) * g10
                let spaceW = max(unit10, W - 2 * side - used)
                var x = side
                for (i, k) in row.enumerated() {
                    let w = k.id == "SPACE" ? spaceW : fixed[i]
                    add(x, w)
                    x += w + g10
                }
            }
            for (i, k) in row.enumerated() where i < frames.count {
                k.frame = frames[i]
            }
        }
    }

    private func key(at p: CGPoint) -> KeyView? {
        guard !rows.isEmpty else { return nil }
        var r = Int(floor((p.y - gridTop + gridGap / 2) / (gridKeyH + gridGap)))
        r = min(max(r, 0), rows.count - 1)
        var best: KeyView?
        var bestD = CGFloat.greatestFiniteMagnitude
        for k in rows[r] {
            let f = k.frame
            let d = p.x < f.minX ? f.minX - p.x : (p.x > f.maxX ? p.x - f.maxX : 0)
            if d < bestD {
                bestD = d
                best = k
            }
        }
        return best
    }

    // MARK: Styling

    private func symbol(_ name: String, size: CGFloat = 20) -> UIImage? {
        let cacheKey = "\(name)-\(size)"
        if let img = symbolCache[cacheKey] { return img }
        let img = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .regular))
        symbolCache[cacheKey] = img
        return img
    }

    private func isCharacter(_ id: String) -> Bool { id.count == 1 }

    private var fontCache: [String: UIFont] = [:]
    private func letterFont(_ size: CGFloat, _ w: UIFont.Weight) -> UIFont {
        let key = "\(size)-\(w.rawValue)-\(fontStyle)"
        if let f = fontCache[key] { return f }
        let bold = fontStyle == 1 || fontStyle == 3
        var f = UIFont.systemFont(ofSize: size, weight: bold ? .bold : w)
        if fontStyle >= 2 {
            var traits: UIFontDescriptor.SymbolicTraits = [.traitItalic]
            if bold { traits.insert(.traitBold) }
            if let d = f.fontDescriptor.withSymbolicTraits(traits) { f = UIFont(descriptor: d, size: size) }
        }
        fontCache[key] = f
        return f
    }

    private func restyleKeys() {
        dynamicState = ""
        for k in rows.joined() { style(k) }
    }

    private var dynamicState = ""

    /// Restyles only the keys that change while typing, and only when their look really changes.
    private func restyleDynamicKeys() {
        let p = textDocumentProxy
        let st = "\(toggleNotice ?? "")|\(lastOriginal ?? "")|\(lastReplacement ?? "")|\(replacementsOn)|\(lang)|"
            + "\(returnDisabled)|\(p.returnKeyType?.rawValue ?? -1)"
        if st == dynamicState { return }
        dynamicState = st
        for k in rows.joined() where k.id == "SPACE" || k.id == "RET" || k.id == "TOGGLE" {
            style(k)
        }
    }

    /// Key colours for the chosen colour mode: (normal, pressed, Apple look).
    private func colors(for k: KeyView, special: Bool) -> (UIColor, UIColor, Bool) {
        switch colorMode {
        case 1:
            let c = rgb(special ? oneSpecial : oneColor)
            return (c, darker(c), false)
        case 2:
            let h = CGFloat(k.index) / CGFloat(keyCount) * 0.92
            let c = UIColor(hue: h, saturation: isDark ? 0.55 : 0.40, brightness: isDark ? 0.62 : 1, alpha: 1)
            return (c, darker(c), false)
        case 3:
            if let v = custom[k.id] {
                let c = rgb(v)
                return (c, darker(c), false)
            }
        default:
            break
        }
        let base = special ? specialColor : keyColor
        var pressed = special ? pressedSpecialColor : specialColor
        if glassStyle && !special { pressed = pressedSpecialColor }
        return (base, pressed, true)
    }

    private func style(_ k: KeyView) {
        let id = k.id
        let special = !isCharacter(id) && id != "SPACE"
        let (b0, p0, apple) = colors(for: k, special: special)
        var base = b0
        var pressed = p0
        if brightness > 0 {
            // «Key brightness»: the keys themselves get lighter; the letters turn black when needed.
            let f = CGFloat(brightness) / 100
            base = lighter(base, f * 0.6)
            pressed = lighter(pressed, f * 0.3)
        }
        let fg = (apple && brightness == 0) ? textColor : textOn(base)
        let weight = KeyPrefs.weights[weightIdx]
        let specialWeight: UIFont.Weight = weightIdx >= 2 ? .medium : weight
        k.cornerShape = shapeIdx
        k.layer.shadowColor = shadowCG
        k.layer.shadowOpacity = shadowOpacity
        k.label.textColor = fg
        k.label.alpha = cursorTouch == nil ? 1 : 0
        k.icon.alpha = cursorTouch == nil ? 1 : 0
        k.icon.tintColor = fg
        k.label.text = nil
        k.subLabel.text = nil
        k.icon.image = nil
        k.baseColor = base
        k.pressedColor = pressed
        switch id {
        case "SHIFT":
            k.icon.image = symbol(shift == 2 ? "capslock.fill" : (shift == 1 ? "shift.fill" : "shift"))
            if shift > 0 && !glassStyle && apple {
                k.baseColor = brightness > 0 ? lighter(keyColor, CGFloat(brightness) / 100 * 0.6) : keyColor
            }
        case "DEL":
            k.icon.image = symbol("delete.left", size: 21)
        case "LANG":
            if langCount > 1 {
                let i = KeyPrefs.index(lang)
                k.label.text = KeyPrefs.flags[i] + " " + KeyPrefs.shorts[i]
                k.label.font = .systemFont(ofSize: 15, weight: specialWeight)
            } else {
                k.icon.image = symbol("globe")
            }
        case "EMOJI":
            k.icon.image = symbol("face.smiling", size: 21)
        case "TOGGLE":
            k.label.text = "öğ"
            k.label.font = .systemFont(ofSize: 19, weight: .semibold)
            k.label.textColor = replacementsOn ? (apple ? UIColor.systemGreen : fg) : fg.withAlphaComponent(0.35)
        case "SPACE":
            k.label.font = .systemFont(ofSize: 15, weight: specialWeight)
            k.label.textColor = fg.withAlphaComponent(0.6)
            if let n = toggleNotice {
                k.label.text = n
            } else if let r = lastReplacement, let o = lastOriginal {
                let from = o.trimmingCharacters(in: .whitespacesAndNewlines)
                let to = r.trimmingCharacters(in: .whitespacesAndNewlines)
                k.label.text = "\(from) → \(to)"
            } else {
                k.label.text = lang == "RU" ? "Пробел" : KeyPrefs.names[KeyPrefs.index(lang)]
            }
        case "RET":
            styleReturn(k, apple: apple, fg: fg)
        case "SYM1", "SYM2", "ABC":
            k.label.text = id == "SYM1" ? "123" : (id == "SYM2" ? "#+=" : (isCyrillic ? "АБВ" : "ABC"))
            k.label.font = .systemFont(ofSize: 17, weight: specialWeight)
        default:
            let upper = mode == .letters && shift > 0
            k.label.adjustsFontSizeToFitWidth = false
            k.label.text = upper ? id.uppercased() : id
            k.label.font = letterFont(mode == .letters ? 23.5 : 22, weight)    // same size as the Apple keyboard
        }
        if transparency > 0 {
            let a = CGFloat(100 - transparency) / 100
            k.baseColor = k.baseColor.withAlphaComponent(a)
            k.pressedColor = k.pressedColor.withAlphaComponent(min(1, a + 0.25))
            k.layer.shadowOpacity = 0
        }
    }

    private var returnDisabled: Bool {
        let p = textDocumentProxy
        guard p.enablesReturnKeyAutomatically == true else { return false }
        return (p.documentContextBeforeInput ?? "").isEmpty && (p.documentContextAfterInput ?? "").isEmpty
    }

    private func styleReturn(_ k: KeyView, apple: Bool, fg: UIColor) {
        var title: String?
        var iconName: String?
        var blue = true
        let cyr = isCyrillic
        switch textDocumentProxy.returnKeyType ?? .default {
        case .go: title = cyr ? "Перейти" : "go"
        case .google, .search, .yahoo: iconName = "magnifyingglass"
        case .join: title = cyr ? "Войти" : "join"
        case .next: title = cyr ? "Далее" : "next"; blue = false
        case .route: title = cyr ? "Маршрут" : "route"
        case .send: iconName = "arrow.up"
        case .done: title = cyr ? "Готово" : "done"
        case .emergencyCall: title = "SOS"
        case .continue: title = cyr ? "Далее" : "continue"; blue = false
        default: iconName = "return.left"; blue = false
        }
        if let t = title {
            k.label.text = t
            k.label.font = .systemFont(ofSize: 17)
        }
        if let n = iconName {
            k.icon.image = symbol(n, size: 21)
        }
        if returnDisabled {
            k.label.textColor = fg.withAlphaComponent(0.3)
            k.icon.tintColor = fg.withAlphaComponent(0.3)
        } else if blue && apple {
            k.baseColor = .systemBlue
            k.pressedColor = UIColor.systemBlue.withAlphaComponent(0.7)
            k.label.textColor = .white
            k.icon.tintColor = .white
        }
    }

    // MARK: Popups

    private func showPopup(over k: KeyView, text: String, highlighted: Bool) {
        let f = keysView.convert(k.frame, to: view)
        let w = f.width + 20
        let h = f.height + 14
        let x = min(max(f.midX - w / 2, 2), view.bounds.width - w - 2)
        let y = max(f.minY - h + 6, 0)
        popup.frame = CGRect(x: x, y: y, width: w, height: h)
        popup.backgroundColor = highlighted ? .systemBlue : (isDark ? UIColor(white: 0.5, alpha: 1) : .white)
        popup.layer.shadowPath = UIBezierPath(roundedRect: popup.bounds, cornerRadius: 10).cgPath
        popupLabel.frame = popup.bounds.insetBy(dx: 3, dy: 0)
        popupLabel.textColor = highlighted ? .white : textColor
        popupLabel.text = text
        popup.isHidden = false
        view.bringSubviewToFront(popup)
        popupKey = k
    }

    private func hidePopup() {
        popup.isHidden = true
        popupKey = nil
    }

    private func press(_ k: KeyView) {
        if isCharacter(k.id) {
            showPopup(over: k, text: k.label.text ?? k.id, highlighted: false)
        } else {
            k.isPressed = true
        }
    }

    private func unpress(_ k: KeyView) {
        k.isPressed = false
        if popupKey === k { hidePopup() }
    }

    private var lastHaptic: CFTimeInterval = 0

    private func clickFeedback() {
        guard fullAccess else { return }
        if hapticOn {
            // Vibrate right after the key has been drawn, so it never holds the key back.
            // prepare() (another call to the vibration motor) only after a pause, not after every key.
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                let now = CACurrentMediaTime()
                let prevStage = busy(6); defer { mainStage = prevStage }
                self.haptic.impactOccurred()
                if now - self.lastHaptic > 1.5 { self.haptic.prepare() }
                self.lastHaptic = now
            }
        }
        let v = volume
        guard v > 0 else { return }
        // The click sound is played off the main thread so it never delays the key.
        soundQueue.async { [weak self] in
            guard let self = self else { return }
            if self.clickSound == nil { self.clickSound = ClickSound() }
            self.clickSound?.play(volume: Float(v) / 100)
        }
    }

    // MARK: Touches

    private func scheduleHold(_ t: UITouch, _ action: @escaping () -> Void) {
        holdTimer?.invalidate()
        holdTouch = t
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            self?.holdTimer = nil
            self?.holdTouch = nil
            action()
        }
    }

    private func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        holdTouch = nil
    }

    // MARK: Speed check (shown in the app's settings, to find any freeze that is left)

    private var lagTaps = 0
    private var lagSum = 0.0
    private var lagSlow = 0
    private var lagMax = 0.0
    private var lagMaxKey = ""
    private var lagWork = 0.0
    /// Touches the gesture recognizer missed and the safety net caught (each would have been a lost letter).
    private var lagRescued = 0

    /// wait = from the finger touching the glass until the keyboard gets the touch;
    /// work = how long the keyboard itself spends on the key.
    private func noteDelay(_ t: UITouch, key: String, started: CFTimeInterval) {
        let wait = max(0, (started - t.timestamp) * 1000)
        let work = (CACurrentMediaTime() - started) * 1000
        lagTaps += 1
        lagSum += wait
        if wait > 60 { lagSlow += 1 }
        if wait > lagMax {
            lagMax = wait
            lagMaxKey = key
        }
        lagWork = max(lagWork, work)
        if lagTaps % 50 == 0 { saveLagInfo() }
    }

    private func resetLagInfo() {
        lagTaps = 0
        lagSum = 0
        lagSlow = 0
        lagMax = 0
        lagMaxKey = ""
        lagWork = 0
        lagRescued = 0
        freezeWatch.reset()
    }

    private func saveLagInfo() {
        guard lagTaps > 0 || freezeWatch.freezes > 0 else { return }
        let key = lagMaxKey.count == 1 ? lagMaxKey : lagMaxKey.lowercased()
        let info = [String(lagTaps), String(Int(lagSum / Double(lagTaps))), String(lagSlow), String(Int(lagMax)),
                    key, String(Int(lagWork.rounded(.up))), String(lagRescued),
                    String(freezeWatch.freezes), String(Int(freezeWatch.longest)),
                    String(freezeWatch.longestStage)].joined(separator: "|")
        let d = KeyPrefs.store
        DispatchQueue.global(qos: .utility).async { d.set(info, forKey: "lagInfo") }
    }

    private func touchBegan(_ t: UITouch, _ e: UIEvent?) {
        let prevStage = busy(1); defer { mainStage = prevStage }
        let started = CACurrentMediaTime()
        downTimes[t] = started
        if painting {
            if let k = key(at: t.location(in: keysView)) {
                var c = prefs.custom
                c[k.id] = prefs.brush
                prefs.custom = c
                custom = c
                clickFeedback()
                style(k)
            }
            return
        }
        if cursorTouch != nil { return }
        if let at = altTouch {
            // Another finger came while a long-press choice was shown: keep the plain letter and go on typing.
            altTouch = nil
            altText = nil
            hidePopup()
            if let ok = touchKeys[at] { unpress(ok) }
            touchKeys[at] = nil
        }
        // Fast typing: a new finger types what the other fingers are still holding, like the Apple keyboard.
        for (other, ok) in touchKeys where other !== t && armed.contains(other) {
            armed.remove(other)
            commit(ok.id)
            unpress(ok)
        }
        if mode == .emoji { return }
        cancelHold()
        guard let k = key(at: t.location(in: keysView)) else { return }
        touchKeys[t] = k
        defer {
            clickFeedback()            // show the key first, then sound/vibration
            noteDelay(t, key: k.id, started: started)
        }
        switch k.id {
        case "DEL":
            k.isPressed = true
            deleteBegan()
        case "SHIFT":
            shiftTapped()
        case "SYM1", "SYM2", "ABC":
            switchMode(k.id)
            modeTouch = t
            if let nk = key(at: t.location(in: keysView)) {
                touchKeys[t] = nk
                nk.isPressed = true
            }
        case "LANG":
            k.isPressed = true
            if langCount > 1 {
                armed.insert(t)
                if needsInputModeSwitchKey {
                    scheduleHold(t) { [weak self] in
                        self?.armed.remove(t)
                        self?.advanceToNextInputMode()
                    }
                }
            } else if let e = e {
                handleInputModeList(from: keysView, with: e)
            }
        case "SPACE":
            k.isPressed = true
            armed.insert(t)
            scheduleHold(t) { [weak self] in self?.beginCursorMode(t) }
        case "RET", "TOGGLE", "EMOJI":
            k.isPressed = true
            armed.insert(t)
        default:
            // The letter is typed the moment the finger touches the key, so the text appears with no wait.
            press(k)
            downUpper[t] = mode == .letters && shift > 0
            typedOnDown.insert(t)
            commit(k.id)
            if alternates[k.id] != nil {
                scheduleHold(t) { [weak self] in self?.showAlternate(t) }
            }
        }
    }

    private func touchMoved(_ t: UITouch, _ e: UIEvent?) {
        let prevStage = busy(1); defer { mainStage = prevStage }
        if painting { return }
        let p = t.location(in: keysView)
        if t === cursorTouch {
            moveCursor(to: p.x)
            return
        }
        guard t !== altTouch, let old = touchKeys[t] else { return }
        if typedOnDown.contains(t) { return }
        if old.id == "DEL" { return }
        if old.id == "LANG" {
            if langCount <= 1, let e = e { handleInputModeList(from: keysView, with: e) }
            return
        }
        guard let k = key(at: p), k !== old else { return }
        if holdTouch === t { cancelHold() }
        unpress(old)
        touchKeys[t] = k
        switch k.id {
        case "SHIFT", "SYM1", "SYM2", "ABC", "LANG", "DEL":
            armed.remove(t)
        case "SPACE", "RET", "TOGGLE", "EMOJI":
            k.isPressed = true
            armed.insert(t)
        default:
            press(k)
            armed.insert(t)
            if alternates[k.id] != nil {
                scheduleHold(t) { [weak self] in self?.showAlternate(t) }
            }
        }
    }

    private func touchEnded(_ t: UITouch, _ e: UIEvent?, cancelled: Bool) {
        let prevStage = busy(1); defer { mainStage = prevStage }
        if painting { return }
        if holdTouch === t { cancelHold() }
        defer {
            touchKeys[t] = nil
            armed.remove(t)
            downTimes[t] = nil
            typedOnDown.remove(t)
            downUpper[t] = nil
            if modeTouch === t { modeTouch = nil }
        }
        if t === cursorTouch {
            if let k = touchKeys[t] { unpress(k) }
            endCursorMode()
            return
        }
        if t === altTouch {
            altTouch = nil
            hidePopup()
            if !cancelled, let s = altText {
                toggleNotice = nil
                if typedOnDown.contains(t) { deleteBack() }     // the plain letter typed on touch down
                typeCommitted(s)
            }
            altText = nil
            if let k = touchKeys[t] { unpress(k) }
            return
        }
        guard let k = touchKeys[t] else { return }
        if k.id == "DEL" { deleteEnded() }
        if k.id == "LANG" && langCount <= 1, let e = e { handleInputModeList(from: keysView, with: e) }
        // Near the screen edges iOS sometimes cancels a quick tap for its own swipe gestures (the space bar
        // at the bottom): a short tap still types its key, so no space is lost.
        let quickTap = CACurrentMediaTime() - (downTimes[t] ?? 0) < 0.35
        if (!cancelled || quickTap) && armed.contains(t) {
            commit(k.id)
            if t === modeTouch && isCharacter(k.id) && (mode == .symbols || mode == .symbols2) {
                mode = .letters
                buildKeys()
                updateAutoShift()
                updateSuggestions()
            }
        }
        unpress(k)
    }

    private func showAlternate(_ t: UITouch) {
        guard let k = touchKeys[t], let alt = alternates[k.id] else { return }
        altTouch = t
        armed.remove(t)
        let up = downUpper[t] ?? (mode == .letters && shift > 0)
        let s = up ? alt.uppercased() : alt
        altText = s
        showPopup(over: k, text: s, highlighted: true)
    }

    private func beginCursorMode(_ t: UITouch) {
        guard touchKeys[t]?.id == "SPACE" else { return }
        cursorTouch = t
        armed.remove(t)
        cursorX = t.location(in: keysView).x
        UIView.animate(withDuration: 0.15) {
            for k in self.rows.joined() {
                k.label.alpha = 0
                k.subLabel.alpha = 0
                k.icon.alpha = 0
            }
        }
    }

    private func moveCursor(to x: CGFloat) {
        let step: CGFloat = 9
        let n = Int((x - cursorX) / step)
        if n != 0 {
            lastOwnEdit = CACurrentMediaTime()
            textDocumentProxy.adjustTextPosition(byCharacterOffset: n)
            beforeCache = nil
            cursorX += CGFloat(n) * step
        }
    }

    private func endCursorMode() {
        cursorTouch = nil
        UIView.animate(withDuration: 0.15) {
            for k in self.rows.joined() {
                k.label.alpha = 1
                k.subLabel.alpha = 1
                k.icon.alpha = 1
            }
        }
        lastOriginal = nil
        lastReplacement = nil
        afterEdit()
    }

    // MARK: Key actions

    private func commit(_ id: String) {
        if id != "TOGGLE" { toggleNotice = nil }
        switch id {
        case "SPACE":
            spaceTapped()
        case "RET":
            if returnDisabled { return }
            returnKey()
        case "TOGGLE":
            replacementsOn.toggle()
            prefs.replace = replacementsOn
            lastOriginal = nil
            lastReplacement = nil
            toggleNotice = replacementsOn ? "öğ ✓" : "öğ — off"
        case "LANG":
            if langCount > 1 { switchLang() }
            return
        case "EMOJI":
            openEmoji()
            return
        case "SHIFT", "DEL", "SYM1", "SYM2", "ABC":
            return
        default:
            typeCommitted((mode == .letters && shift > 0) ? id.uppercased() : id)
            // Like the Apple keyboard: an apostrophe typed from the 123 layer brings the letters back (o' / g').
            if mode == .symbols || mode == .symbols2, let ch = id.first, isApostrophe(ch) {
                mode = .letters
                buildKeys()
                updateAutoShift()
                updateSuggestions()
            }
            return
        }
        afterEdit()
    }

    private func switchLang() {
        let on = prefs.enabledLangs
        let i = on.firstIndex(of: lang) ?? 0
        lang = on[(i + 1) % on.count]
        prefs.lang = lang
        lastOriginal = nil
        lastReplacement = nil
        mode = .letters
        buildKeys()
        updateAutoShift()
        updateSuggestions()
        updateBar()
    }

    private func typeCommitted(_ s: String) {
        let prevStage = busy(2); defer { mainStage = prevStage }
        type(s)
        if mode == .letters && shift == 1 { setShift(0) }
        afterEdit()
    }

    private func afterEdit() {
        let prevStage = busy(3); defer { mainStage = prevStage }
        updateAutoShift()
        restyleDynamicKeys()
        scheduleSuggestions()
    }

    private var suggestionsScheduled = false

    /// Works out suggestions right after the key is shown, so typing never waits for them.
    private var suggestionWork: DispatchWorkItem?

    /// While the fingers are typing fast the suggestions wait for a short pause (0.1 s), so the main
    /// thread is free for the next key; they appear as soon as typing slows down.
    private func scheduleSuggestions() {
        suggestionWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            self?.suggestionWork = nil
            self?.updateSuggestions()
        }
        suggestionWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: w)
    }

    private func shiftTapped() {
        let now = Date()
        let v: Int
        if now.timeIntervalSince(lastShiftTap) < 0.35 && shift != 2 {
            v = 2
        } else if shift == 2 {
            v = 0
        } else {
            v = shift == 0 ? 1 : 0
        }
        lastShiftTap = now
        setShift(v)
    }

    private func setShift(_ v: Int) {
        guard v != shift else { return }
        shift = v
        restyleShiftKeys()
    }

    /// Shift changes only the letters and the shift key, so only they are updated (keeps typing fast).
    private func restyleShiftKeys() {
        let upper = mode == .letters && shift > 0
        for k in rows.joined() {
            if k.id == "SHIFT" {
                style(k)
            } else if isCharacter(k.id) {
                let t = upper ? k.id.uppercased() : k.id
                if k.label.text != t { k.label.text = t }
            }
        }
    }

    private func switchMode(_ id: String) {
        switch id {
        case "SYM1": mode = .symbols
        case "SYM2": mode = .symbols2
        default: mode = .letters
        }
        buildKeys()
        if mode == .letters { updateAutoShift() }
        updateSuggestions()
    }

    private func spaceTapped() {
        let now = Date()
        let before = self.before()
        if now.timeIntervalSince(lastSpaceTap) < 0.45, before.hasSuffix(" "),
           let prev = before.dropLast().last, prev.isLetter || prev.isNumber {
            deleteBack()
            insert(". ")
            lastSpaceTap = .distantPast
            lastOriginal = nil
            lastReplacement = nil
        } else {
            type(" ")
            lastSpaceTap = now
        }
        if mode == .symbols || mode == .symbols2 {
            mode = .letters
            buildKeys()
        }
    }

    private func deleteBegan() {
        toggleNotice = nil
        deleteOnce()
        afterEdit()
        deleteCount = 0
        deleteTimer?.invalidate()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            self?.startDeleteRepeat(0.1)
        }
    }

    private func startDeleteRepeat(_ interval: TimeInterval) {
        deleteTimer?.invalidate()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.deleteOnce()
            self.afterEdit()
            self.deleteCount += 1
            if self.deleteCount == 15 && interval > 0.05 {
                self.startDeleteRepeat(0.05)
            }
        }
    }

    private func deleteEnded() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    private func updateAutoShift() {
        guard shift != 2, mode == .letters else { return }
        let proxy = textDocumentProxy
        let kind = proxy.autocapitalizationType ?? .sentences
        var caps = false
        if kind != UITextAutocapitalizationType.none {
            let before = self.before()
            if kind == .allCharacters {
                caps = true
            } else if kind == .words {
                caps = before.isEmpty || (before.last?.isWhitespace ?? true)
            } else {
                let trimmed = before.trimmingCharacters(in: .whitespaces)
                caps = trimmed.isEmpty || before.hasSuffix("\n")
                    || (before.hasSuffix(" ") && (trimmed.hasSuffix(".") || trimmed.hasSuffix("!") || trimmed.hasSuffix("?")))
            }
        }
        setShift(caps ? 1 : 0)
    }

    // MARK: Text

    /// Text before the cursor. Asking the app is a round trip to another process, so it is read once
    /// and then kept up to date by our own edits; anything else (cursor moves, app changes) reads it again.
    private var beforeCache: String?
    /// Like Android: only the last 64 characters before the cursor are kept. Everything the keyboard needs
    /// (replacements, shortcuts, the current word, capital letters) is right before the cursor, and a short
    /// copy keeps every key cheap even in a long text.
    private let cacheLen = 64

    private func before() -> String {
        if let b = beforeCache { return b }
        let full = textDocumentProxy.documentContextBeforeInput ?? ""
        let b = full.utf16.count > cacheLen * 2 ? String(full.suffix(cacheLen)) : full
        beforeCache = b
        return b
    }

    private func insert(_ s: String) {
        lastOwnEdit = CACurrentMediaTime()
        textDocumentProxy.insertText(s)
        if s.contains("\n") {
            beforeCache = nil
        } else if let b = beforeCache {
            let nb = b + s
            beforeCache = nb.utf16.count > cacheLen * 2 ? String(nb.suffix(cacheLen)) : nb
        }
    }

    private func deleteBack() {
        lastOwnEdit = CACurrentMediaTime()
        textDocumentProxy.deleteBackward()
        guard var b = beforeCache else { return }
        if b.count <= 16 {
            beforeCache = nil
        } else {
            b.removeLast()
            beforeCache = b
        }
    }

    private func isApostrophe(_ c: Character) -> Bool {
        return c == "'" || c == "‘" || c == "’" || c == "ʻ" || c == "ʼ"
    }

    private func isEndChar(_ c: Character) -> Bool {
        return " \n-()[]{}':;\"/\\,.?!‘’ʻ".contains(c)
    }

    private func replacement(after p: Character, typed c: Character) -> String? {
        if isApostrophe(c) {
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

    private func hasSelection() -> Bool {
        if #available(iOS 16.0, *) {
            if let sel = textDocumentProxy.selectedText, !sel.isEmpty { return true }
        }
        return false
    }

    /// The shortcut right before the cursor (aa, Aa or AA as a whole word) and its phrase.
    private func phraseFor(_ before: String) -> (String, String)? {
        guard phrasesOn else { return nil }
        let table: [(String, String)]
        if lang == "UZ" {
            table = cyrPhrases
        } else if hasToggle {
            table = latPhrases
        } else {
            return nil
        }
        let chars = Array(before.suffix(3))
        let n = chars.count
        guard n >= 2 else { return nil }
        if n == 3 && (chars[0].isLetter || chars[0].isNumber) { return nil }
        let a = chars[n - 2]
        let b = chars[n - 1]
        let lower = a.isLowercase && b.isLowercase
        let cap = a.isUppercase
        guard lower || cap else { return nil }
        let typed = String([a, b])
        let w = typed.lowercased()
        for (abbr, phrase) in table where abbr == w {
            return (typed, phrase)
        }
        return nil
    }

    /// Expands a shortcut before the cursor. end = what was typed after the word (may be empty).
    private func tryPhrase(before: String, end: String) -> Bool {
        guard let (typed, phrase) = phraseFor(before) else { return false }
        for _ in 0..<typed.count { deleteBack() }
        insert(phrase + end)
        lastOriginal = typed + end
        lastReplacement = phrase + end
        return true
    }

    private func type(_ s: String) {
        let proxy = textDocumentProxy
        lastOriginal = nil
        lastReplacement = nil
        if s.count == 1, let c = s.first, !hasSelection() {
            let before = self.before()
            if replacementsOn, let p = before.last {
                if lang == "YA", let rep = replacement(after: p, typed: c) {
                    deleteBack()
                    insert(rep)
                    lastOriginal = String(p) + s
                    lastReplacement = rep
                    return
                }
                if lang == "OZ", isApostrophe(c), p.isLetter {
                    let a = "oOgG".contains(p) ? "ʻ" : "ʼ"
                    insert(a)
                    lastOriginal = s
                    lastReplacement = a
                    return
                }
            }
            if isEndChar(c) {
                if tryPhrase(before: before, end: s) { return }
                learnBefore(before)
            }
        }
        insert(s)
    }

    private func returnKey() {
        lastOriginal = nil
        lastReplacement = nil
        if !hasSelection() {
            let b = self.before()
            if !tryPhrase(before: b, end: "") { learnBefore(b) }
        }
        insert("\n")
    }

    @discardableResult
    private func undoReplacement() -> Bool {
        guard let rep = lastReplacement, let orig = lastOriginal else { return false }
        lastOriginal = nil
        lastReplacement = nil
        guard (self.before()).hasSuffix(rep) else { return false }
        for _ in 0..<rep.count { deleteBack() }
        insert(orig)
        return true
    }

    private func deleteOnce() {
        if undoReplacement() { return }
        lastOriginal = nil
        lastReplacement = nil
        deleteBack()
    }
}
