import SwiftUI
import UIKit

@main
struct UzbekKeysApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

private let green = Color(red: 0.16, green: 0.57, blue: 0.28)

/// A numbered instruction line.
struct Step: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(green))
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

/// The test field lives in its own view: typing in it redraws only this field, not the whole page
/// (before, every letter rebuilt all the instructions, and the text appeared late).
struct TestField: View {
    @State private var text = ""

    var body: some View {
        TextField("Bu yerda yozing / Пишите здесь", text: $text)
    }
}

/// What this build adds or fixes (whatsnew.txt, bundled by the build). Read once.
private let bundledWhatsNew: String = {
    guard let url = Bundle.main.url(forResource: "whatsnew", withExtension: "txt"),
          let s = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return s.trimmingCharacters(in: .whitespacesAndNewlines)
}()

struct ContentView: View {
    @StateObject private var model = SettingsModel()
    @State private var showSettings = false

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }

    private var whatsNew: String { bundledWhatsNew }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    VStack(spacing: 6) {
                        Text("ö ğ ş ç")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundColor(green)
                        Text("Özbek harflari uçun klaviatura")
                            .font(.headline)
                        Text("Клавиатура для узбекских букв")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text("by işax")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(green)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section {
                    Button {
                        showSettings = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "gearshape.fill")
                                .foregroundColor(.white)
                                .frame(width: 29, height: 29)
                                .background(RoundedRectangle(cornerRadius: 7).fill(green))
                            Text("Klaviatura sozlamalari / Настройки клавиатуры")
                                .foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section(header: Text("Yoqiş / Как включить")) {
                    Step(number: 1, text: "Sozlamalar → Asosiy → Klaviatura → Klaviaturalar → Yangi klaviatura → Uzbek Keys\nНастройки → Основные → Клавиатура → Клавиатуры → Новые клавиатуры → Uzbek Keys")
                    Step(number: 2, text: "Yozayotganda 🌐 ni bosib, Uzbek Keys ni tanlang.\nВо время набора нажмите 🌐 и выберите Uzbek Keys.")
                    Button("Sozlamalarni oçiş / Открыть настройки") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section(header: Text("Qanday foydalaniş")) {
                    Step(number: 1, text: "Odatdagidek yozing — harflar özi almaşadi:\no' → ö    g' → ğ    sh → ş    ch → ç")
                    Step(number: 2, text: "aa + probel → Assalomu Alaykum\nvv + probel → Va Alaykum Assalom\nrr + probel → Rahmat\n(Aa va AA ham işlaydi)")
                    Step(number: 3, text: "Almaşiş kerak bölmasa (masalan, inglizça «sh») — darhol ⌫ ni bosing.")
                    Step(number: 4, text: "Bayroqli tugma (🇺🇿 YA) — klaviaturani almaştiradi: Yangi lotin, Oʻzbekcha, Ўзбекча, Русский.")
                    Step(number: 5, text: "☺ — smayliklar. «öğ» tugmasi — almaşişni yoqadi / öçiradi.")
                    Step(number: 6, text: "Klaviatura köp yozgan sözlaringizni eslab qoladi va tepada taklif qiladi.")
                    Step(number: 7, text: "⚙ (klaviatura tepasida, çapda) yoki tepadagi «Klaviatura sozlamalari» tugmasi — sozlamalar: klaviaturalar, tugmalar rangi, şaffofligi, şakli, qalinligi, ovoz, mavzu. Tepada — sozlamalar tili: Özb / Рус / Eng.")
                    Step(number: 8, text: "o, g, s, c ni bosib turing — ö, ğ, ş, ç. Ikki marta probel — nuqta. Probelni bosib turib suring — kursor yuradi.")
                }

                Section(header: Text("Как пользоваться")) {
                    Step(number: 1, text: "Пишите как обычно — буквы меняются сами:\no' → ö    g' → ğ    sh → ş    ch → ç")
                    Step(number: 2, text: "aa + пробел → Assalomu Alaykum\nvv + пробел → Va Alaykum Assalom\nrr + пробел → Rahmat\n(работают и Aa, AA)")
                    Step(number: 3, text: "Если замена не нужна (например, английское «sh») — сразу нажмите ⌫.")
                    Step(number: 4, text: "Кнопка с флагом (🇺🇿 YA) — сменить клавиатуру: Yangi lotin, Oʻzbekcha, Ўзбекча, Русский.")
                    Step(number: 5, text: "☺ — смайлики. Кнопка «öğ» — включить / выключить замену.")
                    Step(number: 6, text: "Клавиатура запоминает ваши частые слова и подсказывает их сверху.")
                    Step(number: 7, text: "⚙ (над клавиатурой, слева) или кнопка «Настройки клавиатуры» вверху (на весь экран) — настройки: клавиатуры, цвет и прозрачность клавиш, форма, жирность, громкость, тема. Вверху — язык настроек: Özb / Рус / Eng.")
                    Step(number: 8, text: "Удерживайте o, g, s, c — ö, ğ, ş, ç. Два пробела — точка. Удерживайте пробел и ведите пальцем — курсор.")
                }

                Section(header: Text("Sinab köring / Проверка")) {
                    TestField()
                }

                if !whatsNew.isEmpty {
                    Section(header: Text("Yangiliklar / Что нового")) {
                        Text(whatsNew)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 4)
                    }
                }

                Section(footer: Text("Ovoz va tebraniş / Звук и вибрация: Sozlamalar → Asosiy → Klaviatura → Klaviaturalar → Uzbek Keys → «Töliq ruxsat» / «Полный доступ». Klaviatura internetga çiqmaydi va matnni heç qayerga yubormaydi. Клавиатура не выходит в интернет и никуда не отправляет текст.")) {
                    Link("Maxfiylik siyosati / Политика конфиденциальности",
                         destination: URL(string: "https://github.com/shaxik75-debug/uzbek-keys/blob/main/PRIVACY.md")!)
                    HStack {
                        Text("Uzbek Keys \(version)")
                        Spacer()
                        Text("by işax")
                            .fontWeight(.semibold)
                            .foregroundColor(green)
                    }
                }
            }
            .navigationTitle("Uzbek Keys")
        }
        .navigationViewStyle(.stack)
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView(m: model) { showSettings = false }
        }
        .onOpenURL { url in
            // ⚙ on the keyboard opens uzbekkeys://settings
            if url.scheme == "uzbekkeys" { showSettings = true }
        }
    }
}
