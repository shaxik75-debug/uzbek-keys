import SwiftUI

/// Keyboard settings, shown full screen in the app (opened by ⚙ on the keyboard or the button in the app).
/// They are written to the shared App Group store that the keyboard reads. by işax
final class SettingsModel: ObservableObject {
    static let available = ["YA", "OZ", "UZ", "RU"]
    static let flags = ["YA": "🇺🇿", "OZ": "🇺🇿", "UZ": "🇺🇿", "RU": "🇷🇺"]
    static let names = ["YA": "Yangi lotin", "OZ": "Oʻzbekcha", "UZ": "Ўзбекча", "RU": "Русский"]
    static let descs = ["YA": "ö ğ ş ç", "OZ": "oʻ gʻ", "UZ": "кириллица", "RU": "ЙЦУКЕН"]
    static let swatches: [Int] = [0xFFFFFF, 0xD1D3D9, 0x8E8E93, 0x3A3A3C, 0x000000, 0xFF6B6B, 0xFF9F43,
                                  0xFFD93D, 0x6BCB77, 0x4ECDC4, 0x4D96FF, 0x9B5DE5, 0xF15BB5, 0xA47148]

    /// True when the settings reach the keyboard (the installation has an App Group).
    let shared: Bool
    private let d: UserDefaults

    init() {
        shared = SharedStore.shared != nil
        d = SharedStore.shared ?? .standard
    }

    private func int(_ k: String, _ def: Int, _ lo: Int, _ hi: Int) -> Int {
        min(max(d.object(forKey: k) as? Int ?? def, lo), hi)
    }
    private func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) as? Bool ?? def }
    private func put(_ v: Any, _ k: String) {
        objectWillChange.send()
        d.set(v, forKey: k)
    }

    func t(_ uz: String, _ ru: String, _ en: String) -> String { [uz, ru, en][ui] }

    var ui: Int { get { int("ui", 1, 0, 2) } set { put(newValue, "ui") } }

    var langs: [String] {
        let s = d.string(forKey: "langs") ?? "YA,RU,EN"
        let set = Set(s.split(separator: ",").map { String($0) })
        let out = SettingsModel.available.filter { set.contains($0) }
        return out.isEmpty ? ["YA"] : out
    }

    /// Returns false when this would switch off the last keyboard.
    func setLang(_ id: String, _ on: Bool) -> Bool {
        var list = langs
        if on {
            if !list.contains(id) { list.append(id) }
        } else {
            if list.contains(id) && list.count <= 1 { return false }
            list.removeAll { $0 == id }
        }
        put(SettingsModel.available.filter { list.contains($0) }.joined(separator: ","), "langs")
        return true
    }

    var replace: Bool { get { bool("enabled", true) } set { put(newValue, "enabled") } }
    var phrases: Bool { get { bool("phrases", true) } set { put(newValue, "phrases") } }
    var suggest: Bool { get { bool("suggest", true) } set { put(newValue, "suggest") } }
    var haptic: Bool { get { bool("haptic", true) } set { put(newValue, "haptic") } }
    var volume: Int { get { int("volume", 40, 0, 100) } set { put(newValue, "volume") } }
    var transparency: Int { get { int("transp", 0, 0, 90) } set { put(newValue, "transp") } }
    var brightness: Int { get { int("bright", 0, 0, 100) } set { put(newValue, "bright") } }
    var colorMode: Int { get { int("cmode", 0, 0, 3) } set { put(newValue, "cmode") } }
    var shape: Int { get { int("shape", 0, 0, 2) } set { put(newValue, "shape") } }
    var weight: Int { get { int("weight", 1, 0, 3) } set { put(newValue, "weight") } }
    var theme: Int { get { int("theme", 0, 0, 2) } set { put(newValue, "theme") } }
    var oneColor: Int { get { d.object(forKey: "one") as? Int ?? 0x4D96FF } set { put(newValue, "one") } }
    var oneSpecial: Int { get { d.object(forKey: "oneSp") as? Int ?? 0x3A3A3C } set { put(newValue, "oneSp") } }
    var brush: Int { get { d.object(forKey: "brush") as? Int ?? 0xFF6B6B } set { put(newValue, "brush") } }

    /// The keyboard writes this each time it opens with access to the shared settings.
    var keyboardConnected: Bool { d.double(forKey: "kbSeen") > 0 }

    /// Speed check from the last time the keyboard was open:
    /// taps, average delay, delays over 60 ms, longest delay, its key, longest keyboard work (ms).
    var speed: [String]? {
        guard let s = d.string(forKey: "lagInfo") else { return nil }
        let p = s.components(separatedBy: "|")
        return p.count >= 6 ? p : nil
    }

    /// Requests carried out by the keyboard the next time it opens.
    func clearWordMemory() { put(Date().timeIntervalSince1970, "memClear") }
    func paintNext() { put(true, "paintNext") }
    func resetColours() { put([String: Int](), "custom") }
}

extension Color {
    init(hex: Int) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255)
    }
}

/// A row of colour circles to pick from.
struct SwatchGrid: View {
    let selected: Int
    let pick: (Int) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 10) {
            ForEach(SettingsModel.swatches, id: \.self) { c in
                Circle()
                    .fill(Color(hex: c))
                    .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1))
                    .overlay(Circle().stroke(Color.accentColor, lineWidth: c == selected ? 3 : 0).padding(-4))
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
                    .onTapGesture { pick(c) }
            }
        }
        .padding(.vertical, 6)
    }
}

struct SettingsView: View {
    @ObservedObject var m: SettingsModel
    let onDone: () -> Void
    @State private var keyboardsNote: String?
    @State private var colourNote: String?
    @State private var memoryNote: String?

    private func t(_ uz: String, _ ru: String, _ en: String) -> String { m.t(uz, ru, en) }

    /// Settings-app style row label: coloured icon, title and an optional grey line below.
    private func label(_ icon: String, _ color: Color, _ title: String, _ sub: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 29, height: 29)
                .background(RoundedRectangle(cornerRadius: 7).fill(color))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let s = sub {
                    Text(s).font(.footnote).foregroundColor(.secondary)
                }
            }
        }
    }

    private func segments(_ items: [String], _ value: Binding<Int>) -> some View {
        Picker("", selection: value) {
            ForEach(items.indices, id: \.self) { i in Text(items[i]).tag(i) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    @ViewBuilder private var languageSection: some View {
        Section {
            segments(["Özb", "Рус", "Eng"], $m.ui)
        }
    }

    @ViewBuilder private var statusSection: some View {
        if !m.shared {
            Section {
                Text(t("Bu örnatişda ilova sozlamalari klaviaturaga yetib bormaydi. Klaviaturadagi ⚙ dan foydalaning yoki UzbekKeys.ipa ni pullik Apple ID bilan örnating.",
                       "В этой установке настройки приложения не доходят до клавиатуры. Пользуйтесь ⚙ на клавиатуре или установите UzbekKeys.ipa с платным Apple ID.",
                       "In this installation the app's settings don't reach the keyboard. Use ⚙ on the keyboard, or install UzbekKeys.ipa with a paid Apple ID."))
                    .font(.footnote)
                    .foregroundColor(.orange)
            }
        } else if !m.keyboardConnected {
            Section {
                Text(t("Sozlamalar klaviaturaga ötişi uçun: Sozlamalar → Asosiy → Klaviatura → Klaviaturalar → Uzbek Keys → «Töliq ruxsat».",
                       "Чтобы настройки дошли до клавиатуры: Настройки → Основные → Клавиатура → Клавиатуры → Uzbek Keys → «Полный доступ».",
                       "For the settings to reach the keyboard: Settings → General → Keyboard → Keyboards → Uzbek Keys → «Allow Full Access»."))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder private var keyboardsSection: some View {
        Section(header: Text(t("Klaviaturalar", "Клавиатуры", "Keyboards")),
                footer: Text(keyboardsNote ?? "")) {
            ForEach(SettingsModel.available, id: \.self) { id in
                Toggle(isOn: Binding(get: { m.langs.contains(id) }, set: { on in
                    keyboardsNote = m.setLang(id, on) ? nil
                        : t("Hech bölmasa bitta klaviatura kerak", "Нужна хотя бы одна клавиатура",
                            "At least one keyboard is needed")
                })) {
                    HStack(spacing: 12) {
                        Text(SettingsModel.flags[id] ?? "").font(.system(size: 24)).frame(width: 29)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SettingsModel.names[id] ?? id)
                            Text(SettingsModel.descs[id] ?? "").font(.footnote).foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var typingSection: some View {
        Section(header: Text(t("Yoziş", "Ввод", "Typing"))) {
            Toggle(isOn: $m.replace) {
                label("character.cursor.ibeam", .green, t("Harflarni almaştiriş", "Замена букв", "Replace letters"),
                      "o' → ö, g' → ğ, sh → ş, ch → ç")
            }
            Toggle(isOn: $m.phrases) {
                label("text.bubble.fill", .orange, t("Tezkor iboralar", "Быстрые фразы", "Quick phrases"),
                      "aa, Aa, AA → Assalomu Alaykum · vv · rr")
            }
            Toggle(isOn: $m.suggest) {
                label("lightbulb.fill", .yellow, t("Söz takliflari", "Подсказки слов", "Word suggestions"))
            }
        }
    }

    @ViewBuilder private var soundSection: some View {
        Section(header: Text(t("Ovoz va tebraniş", "Звук и вибрация", "Sound and vibration"))) {
            VStack(alignment: .leading, spacing: 8) {
                label("speaker.wave.2.fill", .pink, t("Ovoz balandligi", "Громкость клавиш", "Click volume"))
                Slider(value: Binding(get: { Double(m.volume) }, set: { m.volume = Int($0.rounded()) }),
                       in: 0...100, step: 1)
            }
            .padding(.vertical, 4)
            Toggle(isOn: $m.haptic) {
                label("iphone.radiowaves.left.and.right", .purple,
                      t("Tebraniş", "Вибрация при нажатии", "Vibration"))
            }
        }
    }

    private var colourCell: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("paintpalette.fill", .blue, t("Tugmalar rangi", "Цвет клавиш", "Key colour"))
            segments(["Apple", t("Bir rang", "Один", "One"), t("Kamalak", "Радуга", "Rainbow"),
                      t("Har biri", "Каждая", "Each")], $m.colorMode)
            if m.colorMode == 1 {
                Text(t("Harflar", "Буквы", "Letters")).font(.footnote).foregroundColor(.secondary)
                SwatchGrid(selected: m.oneColor) { m.oneColor = $0 }
                Text(t("Xizmat tugmalari (⇧ ⌫ 123 ↵)", "Служебные клавиши (⇧ ⌫ 123 ↵)", "Function keys (⇧ ⌫ 123 ↵)"))
                    .font(.footnote).foregroundColor(.secondary)
                SwatchGrid(selected: m.oneSpecial) { m.oneSpecial = $0 }
            } else if m.colorMode == 3 {
                Text(t("Rangni tanlang, keyin «Böyaş»", "Выберите цвет, затем «Красить клавиши»",
                       "Pick a colour, then «Paint keys»"))
                    .font(.footnote).foregroundColor(.secondary)
                SwatchGrid(selected: m.brush) { m.brush = $0 }
                HStack {
                    Button("🖌 " + t("Böyaş", "Красить клавиши", "Paint keys")) {
                        m.paintNext()
                        colourNote = t("Endi klaviaturani oçing va tugmalarga bosing — ular böyaladi.",
                                       "Теперь откройте клавиатуру и нажимайте на клавиши — они окрасятся.",
                                       "Now open the keyboard and tap the keys to paint them.")
                    }
                    Spacer()
                    Button(t("Ranglarni tiklaş", "Сбросить цвета", "Reset colours")) {
                        m.resetColours()
                        colourNote = t("Tiklandi", "Сброшено", "Reset")
                    }
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var lookSection: some View {
        Section(header: Text(t("Körinişi", "Внешний вид", "Look")), footer: Text(colourNote ?? "")) {
            colourCell

            VStack(alignment: .leading, spacing: 8) {
                label("circle.lefthalf.filled", .gray,
                      t("Şaffoflik", "Прозрачность клавиш", "Key transparency") + " · \(m.transparency)%")
                Slider(value: Binding(get: { Double(m.transparency) }, set: { m.transparency = Int($0.rounded()) }),
                       in: 0...90, step: 1)
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 8) {
                label("sun.max.fill", .orange,
                      t("Tugmalar yorqinligi", "Яркость клавиш", "Key brightness") + " · \(m.brightness)%")
                Slider(value: Binding(get: { Double(m.brightness) }, set: { m.brightness = Int($0.rounded()) }),
                       in: 0...100, step: 1)
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 10) {
                label("square.on.circle", .teal, t("Tugmalar şakli", "Форма клавиш", "Key shape"))
                segments(["Apple", t("Yumaloq", "Скруглённые", "Rounded"), t("Dumaloq", "Круглые", "Round")], $m.shape)
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 10) {
                label("bold", .brown, t("Harflar qalinligi", "Жирность букв", "Letter weight"))
                segments([t("Ingiçka", "Тонкий", "Light"), t("Oddiy", "Обычный", "Regular"),
                          t("Örta", "Средний", "Medium"), t("Qalin", "Жирный", "Bold")], $m.weight)
            }
            .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 10) {
                label("moon.fill", .indigo, t("Mavzu", "Тема", "Theme"))
                segments([t("Telefondagidek", "Как в телефоне", "Like the phone"),
                          t("Yoruğ", "Светлая", "Light"), t("Qoronği", "Тёмная", "Dark")], $m.theme)
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder private var memorySection: some View {
        Section(footer: Text(memoryNote ?? t("Klaviatura köp yozgan sözlaringizni eslab qoladi.",
                                             "Клавиатура запоминает ваши частые слова для подсказок.",
                                             "The keyboard remembers the words you type often for suggestions."))) {
            Button(role: .destructive) {
                m.clearWordMemory()
                memoryNote = t("Klaviatura keyingi oçilganda tozalanadi.",
                               "Память очистится, когда клавиатура откроется в следующий раз.",
                               "The memory is cleared the next time the keyboard opens.")
            } label: {
                label("trash.fill", .red, t("Söz xotirasini tozalaş", "Очистить память слов", "Clear word memory"))
            }
        }
    }

    private func valueRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundColor(.secondary)
        }
    }

    /// What the keyboard was doing during its longest freeze (codes from FreezeWatch in the keyboard).
    private func stageName(_ code: Int) -> String {
        switch code {
        case 1: return t("bosiş", "касание", "touch")
        case 2: return t("matn yoziş", "ввод текста", "typing text")
        case 3: return t("yozgandan keyin", "после ввода", "after typing")
        case 4: return t("takliflar", "подсказки", "suggestions")
        case 5: return t("ilova bilan tekşiriş", "сверка с приложением", "sync with app")
        case 6: return t("tebraniş", "вибрация", "vibration")
        case 7: return t("joylaşuv", "раскладка экрана", "layout")
        case 8: return t("tugmalarni yaratiş", "создание клавиш", "building keys")
        case 9: return t("ilovadan xabar", "сообщение от приложения", "message from app")
        default: return t("iOS özi", "сам iOS", "iOS itself")
        }
    }

    @ViewBuilder private var speedSection: some View {
        if let p = m.speed {
            Section(header: Text(t("Tezlik tekşiruvi", "Проверка скорости", "Speed check")),
                    footer: Text(t("Klaviatura oxirgi marta oçilganda ölçandi. Keçikiş — barmoq tegishidan klaviatura uni olgunça. Qutqarilgan bosişlar — avval yöqolib ketadigan tez bosişlar (harf yozilmasdi), endi ular uşlanadi.",
                                   "Измерено, когда клавиатура была открыта в последний раз. Задержка — от касания пальцем до того, как клавиатура его получила. Спасённые нажатия — быстрые касания, которые раньше терялись (буква не печаталась), а теперь подхвачены.",
                                   "Measured the last time the keyboard was open. Delay — from the finger touching the screen until the keyboard gets it. Rescued taps — fast taps that used to get lost (no letter typed) and are now caught."))) {
                valueRow(t("Bosişlar", "Нажатий", "Taps"), p[0])
                valueRow(t("Örtaça keçikiş", "Средняя задержка", "Average delay"), p[1] + " ms")
                valueRow(t("60 ms dan ortiq", "Задержек больше 60 мс", "Delays over 60 ms"), p[2])
                valueRow(t("Eng katta keçikiş", "Самая большая задержка", "Longest delay"), p[3] + " ms (" + p[4] + ")")
                valueRow(t("Klaviatura işi (eng köp)", "Работа клавиатуры (макс.)", "Keyboard work (max)"), p[5] + " ms")
                if p.count >= 7 {
                    valueRow(t("Qutqarilgan bosişlar", "Спасённые нажатия", "Rescued taps"), p[6])
                }
                if p.count >= 10 {
                    valueRow(t("Qotişlar (100 ms dan ortiq)", "Зависаний (больше 100 мс)", "Freezes (over 100 ms)"), p[7])
                    if (Int(p[7]) ?? 0) > 0 {
                        valueRow(t("Eng uzun qotiş", "Самое долгое зависание", "Longest freeze"),
                                 p[8] + " ms (" + stageName(Int(p[9]) ?? 0) + ")")
                    }
                }
            }
        }
    }

    @ViewBuilder private var footerSection: some View {
        Section {
            HStack {
                Spacer()
                Text("Uzbek Keys · by işax").font(.footnote).foregroundColor(.secondary)
                Spacer()
            }
        }
        .listRowBackground(Color.clear)
    }

    var body: some View {
        NavigationView {
            Form {
                languageSection
                statusSection
                keyboardsSection
                typingSection
                soundSection
                lookSection
                memorySection
                speedSection
                footerSection
            }
            .navigationTitle(t("Sozlamalar", "Настройки", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("Tayyor", "Готово", "Done")) { onDone() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
