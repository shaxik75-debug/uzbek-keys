import Foundation
import PDFKit
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

enum Theme {
    static let accent = Color(red: 0.0, green: 0.45, blue: 0.86)
}

// MARK: - Форматирование

enum Fmt {
    static let ru = Locale(identifier: "ru_RU")

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.setLocalizedDateFormatFromTemplate("d MMMM yyyy")
        return f
    }()

    private static let shortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.dateFormat = "dd.MM.yyyy"
        return f
    }()

    private static let groupedFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.groupingSeparator = " "
        f.decimalSeparator = ","
        f.maximumFractionDigits = 2
        return f
    }()

    static func date(_ d: Date) -> String { dateFormatter.string(from: d) }
    static func short(_ d: Date) -> String { shortFormatter.string(from: d) }

    static func number(_ v: Double) -> String {
        groupedFormatter.string(from: NSNumber(value: v)) ?? String(v)
    }

    static func money(_ v: Double) -> String { number(v.rounded()) + " сум" }
    static func km(_ v: Int) -> String { number(Double(v)) + " км" }

    static func parseNumber(_ text: String) -> Double? {
        let cleaned = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let v = Double(cleaned), v.isFinite else { return nil }
        return v
    }

    static func inputText(_ v: Double?, grouped: Bool) -> String {
        guard let v else { return "" }
        if grouped { return number(v) }
        if v == v.rounded() { return String(Int64(v)) }
        return String(v).replacingOccurrences(of: ".", with: ",")
    }

    /// Сколько дней от сегодня до даты (отрицательно — уже прошла).
    static func days(to d: Date) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
    }

    static func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let n10 = abs(n) % 10, n100 = abs(n) % 100
        if n10 == 1 && n100 != 11 { return one }
        if (2...4).contains(n10) && !(12...14).contains(n100) { return few }
        return many
    }

    static func daysText(_ n: Int) -> String {
        if n >= 60 {
            let m = Int((Double(n) / 30.4).rounded())
            return "\(m) " + plural(m, "месяц", "месяца", "месяцев")
        }
        return "\(n) " + plural(n, "день", "дня", "дней")
    }

    static func monthsText(_ n: Int) -> String {
        "\(n) " + plural(n, "месяц", "месяца", "месяцев")
    }

    /// «через 5 дней», «сегодня», «3 дня назад»
    static func relative(_ d: Date) -> String {
        let n = days(to: d)
        if n == 0 { return "сегодня" }
        if n == 1 { return "завтра" }
        if n == -1 { return "вчера" }
        if n > 0 { return "через " + daysText(n) }
        return daysText(-n) + " назад"
    }
}

// MARK: - Фото и PDF

enum ImageTools {
    static func normalized(_ data: Data, maxSide: CGFloat = 2048, quality: CGFloat = 0.8) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        return normalized(image, maxSide: maxSide, quality: quality)
    }

    static func normalized(_ image: UIImage, maxSide: CGFloat = 2048, quality: CGFloat = 0.8) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let output = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return output.jpegData(compressionQuality: quality)
    }

    static func thumbnail(_ data: Data) -> Data {
        normalized(data, maxSide: 360, quality: 0.7) ?? data
    }
}

enum PDFTools {
    static func thumbnail(_ data: Data) -> Data? {
        guard let doc = PDFDocument(data: data), let page = doc.page(at: 0) else { return nil }
        let image = page.thumbnail(of: CGSize(width: 360, height: 360), for: .mediaBox)
        return image.jpegData(compressionQuality: 0.7)
    }

    /// Несколько страниц скана → один PDF.
    static func make(from images: [UIImage]) -> Data? {
        guard !images.isEmpty else { return nil }
        let pageWidth: CGFloat = 595
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, .zero, nil)
        for image in images {
            guard let jpg = ImageTools.normalized(image, maxSide: 1800, quality: 0.75),
                  let small = UIImage(data: jpg), small.size.width > 0 else { continue }
            let height = pageWidth * small.size.height / small.size.width
            let rect = CGRect(x: 0, y: 0, width: pageWidth, height: height)
            UIGraphicsBeginPDFPageWithInfo(rect, nil)
            small.draw(in: rect)
        }
        UIGraphicsEndPDFContext()
        return data.length > 0 ? data as Data : nil
    }
}

extension Attachment {
    static func image(_ data: Data, name: String) -> Attachment {
        Attachment(data: data, thumbData: ImageTools.thumbnail(data), isPDF: false, fileName: name)
    }

    static func pdf(_ data: Data, name: String) -> Attachment {
        Attachment(data: data, thumbData: PDFTools.thumbnail(data) ?? Data(), isPDF: true, fileName: name)
    }

    /// Временная копия файла для просмотра и отправки.
    func previewURL() -> URL? {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("files", isDirectory: true)
            .appendingPathComponent(uid.isEmpty ? UUID().uuidString : uid, isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        var base = fileName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = isPDF ? "Документ" : "Фото" }
        let url = dir.appendingPathComponent(base).appendingPathExtension(isPDF ? "pdf" : "jpg")
        if !fm.fileExists(atPath: url.path) {
            do { try data.write(to: url) } catch { return nil }
        }
        return url
    }
}

// MARK: - Срочность

enum Urgency: Int, Comparable {
    case overdue = 0, soon = 1, ok = 2, unknown = 3

    static func < (a: Urgency, b: Urgency) -> Bool { a.rawValue < b.rawValue }

    var color: Color {
        switch self {
        case .overdue: return .red
        case .soon: return .orange
        case .ok: return .green
        case .unknown: return .gray
        }
    }
}

// MARK: - График замен

extension MaintenanceItem {
    var hasInterval: Bool { (intervalKm ?? 0) > 0 || (intervalMonths ?? 0) > 0 }

    var nextKm: Int? {
        guard let i = intervalKm, i > 0, let l = lastKm else { return nil }
        return l + i
    }

    var nextDate: Date? {
        guard let m = intervalMonths, m > 0, let d = lastDate else { return nil }
        return Calendar.current.date(byAdding: .month, value: m, to: d)
    }

    func kmLeft(current: Int) -> Int? { nextKm.map { $0 - current } }

    func urgency(current: Int) -> Urgency {
        let km = kmLeft(current: current)
        let next = nextDate
        if km == nil && next == nil { return .unknown }
        if let km, km <= 0 { return .overdue }
        if let next, Fmt.days(to: next) < 0 { return .overdue }
        let kmSoon = max(500, (intervalKm ?? 0) / 10)
        if let km, km <= kmSoon { return .soon }
        if let next, Fmt.days(to: next) <= 21 { return .soon }
        return .ok
    }

    /// Какая часть интервала уже пройдена (0…1).
    func progress(current: Int) -> Double {
        var fractions: [Double] = []
        if let i = intervalKm, i > 0, let l = lastKm {
            fractions.append(Double(current - l) / Double(i))
        }
        if let m = intervalMonths, m > 0, let d = lastDate, let next = nextDate {
            let total = next.timeIntervalSince(d)
            if total > 0 { fractions.append(Date().timeIntervalSince(d) / total) }
        }
        return min(1, max(0, fractions.max() ?? 0))
    }

    func dueText(car: Car) -> String {
        guard hasInterval else { return "Интервал не задан" }
        var parts: [String] = []
        if let km = kmLeft(current: car.mileage) {
            if km <= 0 {
                parts.append("просрочено на " + Fmt.km(-km))
            } else {
                var s = "через " + Fmt.km(km)
                if let perDay = car.kmPerDay, perDay > 0 {
                    s += " (≈ " + Fmt.daysText(Int((Double(km) / perDay).rounded())) + ")"
                }
                parts.append(s)
            }
        }
        if let next = nextDate {
            parts.append(Fmt.days(to: next) < 0 ? "срок прошёл " + Fmt.date(next) : "до " + Fmt.date(next))
        }
        if parts.isEmpty { return "Укажите, когда меняли последний раз" }
        return parts.joined(separator: " · ")
    }

    var intervalText: String {
        var parts: [String] = []
        if let i = intervalKm, i > 0 { parts.append("Каждые " + Fmt.km(i)) }
        if let m = intervalMonths, m > 0 { parts.append((parts.isEmpty ? "Каждые " : "или ") + Fmt.monthsText(m)) }
        return parts.joined(separator: " ")
    }
}

enum MaintenanceDefaults {
    static let list: [(String, Int?, Int?)] = [
        ("Моторное масло", 10_000, 12),
        ("Масляный фильтр", 10_000, 12),
        ("Воздушный фильтр", 20_000, 24),
        ("Салонный фильтр", 15_000, 12),
        ("Свечи зажигания", 30_000, 36),
        ("Тормозные колодки", 30_000, nil),
        ("Тормозная жидкость", nil, 24),
        ("Антифриз", 60_000, 48),
        ("Ремень ГРМ", 60_000, 60),
        ("Масло в коробке передач", 60_000, 60),
        ("Топливный фильтр", 40_000, 48),
        ("Аккумулятор", nil, 48),
    ]

    @MainActor
    static func add(to car: Car, context: ModelContext) {
        let start = (car.maintenance.map(\.position).max() ?? -1) + 1
        for (i, entry) in list.enumerated() {
            let item = MaintenanceItem(name: entry.0, intervalKm: entry.1, intervalMonths: entry.2, position: start + i)
            context.insert(item)
            item.car = car
        }
    }
}

// MARK: - Пробег и обслуживание

@MainActor
enum CarActions {
    /// Записывает пробег: обновляет текущий и добавляет запись в журнал.
    static func recordMileage(_ car: Car, km: Int?, date: Date, context: ModelContext, note: String = "") {
        guard let km, km > 0 else { return }
        if km >= car.mileage {
            car.mileage = km
            car.mileageDate = date
        }
        let exists = car.mileageEntries.contains { $0.km == km }
        if !exists {
            let entry = MileageEntry(km: km, date: date, note: note)
            context.insert(entry)
            entry.car = car
        }
    }

    static func recalcMileage(_ car: Car) {
        if let top = car.mileageEntries.max(by: { $0.km < $1.km }) {
            car.mileage = top.km
            car.mileageDate = top.date
        }
    }

    /// Отмеченные в записи пункты обновляют график замен.
    static func apply(_ record: ServiceRecord, car: Car, context: ModelContext) {
        for name in record.doneItems {
            guard let item = car.maintenance.first(where: { $0.name == name }) else { continue }
            if record.date >= (item.lastDate ?? .distantPast) {
                item.lastDate = record.date
                if let km = record.mileage { item.lastKm = km }
            }
        }
        recordMileage(car, km: record.mileage, date: record.date, context: context, note: record.displayTitle)
    }

    static func deleteLater(_ model: any PersistentModel, context: ModelContext) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            context.delete(model)
            try? context.save()
            Reminders.refresh(context)
        }
    }
}

// MARK: - Кредит

enum LoanMath {
    struct Row {
        let number: Int
        let date: Date
        let amount: Double
        let principal: Double
        let interest: Double
        let balance: Double
    }

    static func schedule(amount: Double, ratePercent: Double, months: Int, first: Date, type: LoanType) -> [Row] {
        guard amount > 0, months > 0, months <= 600 else { return [] }
        let r = max(0, ratePercent) / 12 / 100
        let annuity: Double = r > 0 ? amount * r / (1 - pow(1 + r, Double(-months))) : amount / Double(months)
        let cal = Calendar.current
        var balance = amount
        var rows: [Row] = []
        for i in 0..<months {
            let date = cal.date(byAdding: .month, value: i, to: first) ?? first
            let interest = (balance * r).rounded()
            var principal: Double
            switch type {
            case .annuity: principal = annuity.rounded() - interest
            case .differentiated: principal = (amount / Double(months)).rounded()
            }
            if i == months - 1 || principal > balance { principal = balance }
            principal = max(0, principal)
            balance = max(0, balance - principal)
            rows.append(Row(number: i + 1, date: date, amount: principal + interest,
                            principal: principal, interest: interest, balance: balance))
        }
        return rows
    }
}

extension Loan {
    var isConfigured: Bool { (amount ?? 0) > 0 && (termMonths ?? 0) > 0 }

    var currentKey: String {
        let parts: [String] = [
            String(amount ?? 0), String(rate ?? 0), String(termMonths ?? 0),
            String(Int(firstPaymentDate.timeIntervalSince1970 / 86_400)), typeRaw,
        ]
        return parts.joined(separator: "|")
    }

    var preview: [LoanMath.Row] {
        LoanMath.schedule(amount: amount ?? 0, ratePercent: rate ?? 0, months: termMonths ?? 0,
                          first: firstPaymentDate, type: loanType)
    }

    var paidCount: Int { payments.filter(\.isPaid).count }
    var totalToPay: Double { payments.reduce(0) { $0 + $1.amount } }
    var interestTotal: Double { payments.reduce(0) { $0 + $1.interest } }
    var paidTotal: Double { payments.filter(\.isPaid).reduce(0) { $0 + ($1.paidAmount ?? $1.amount) } }
    var leftToPay: Double { payments.filter { !$0.isPaid }.reduce(0) { $0 + $1.amount } }

    var principalLeft: Double {
        let paidPrincipal = payments.filter(\.isPaid).reduce(0) { $0 + $1.principal }
        return max(0, (amount ?? 0) - paidPrincipal)
    }

    var nextPayment: LoanPayment? { sortedPayments.first { !$0.isPaid } }

    var overduePayments: [LoanPayment] {
        let today = Calendar.current.startOfDay(for: Date())
        return sortedPayments.filter { !$0.isPaid && $0.dueDate < today }
    }

    var isClosed: Bool { !payments.isEmpty && payments.allSatisfy(\.isPaid) }

    var title: String {
        let b = bank.trimmingCharacters(in: .whitespacesAndNewlines)
        return b.isEmpty ? "Кредит" : b
    }
}

@MainActor
enum LoanActions {
    /// Пересоздаёт график. Отметки «оплачено» сохраняются по номеру платежа.
    static func rebuild(_ loan: Loan, context: ModelContext) {
        var paid: [Int: (Date?, Double?)] = [:]
        for p in loan.payments where p.isPaid { paid[p.number] = (p.paidDate, p.paidAmount) }
        let old = loan.payments
        loan.payments.removeAll()
        for p in old { context.delete(p) }
        for row in loan.preview {
            let p = LoanPayment(number: row.number, dueDate: row.date, amount: row.amount,
                                principal: row.principal, interest: row.interest, balance: row.balance)
            if let mark = paid[row.number] {
                p.isPaid = true
                p.paidDate = mark.0
                p.paidAmount = mark.1
            }
            context.insert(p)
            p.loan = loan
        }
        loan.scheduleKey = loan.currentKey
    }

    static func rebuildIfNeeded(_ loan: Loan, context: ModelContext) {
        guard loan.isConfigured else { return }
        if loan.scheduleKey != loan.currentKey || loan.payments.isEmpty { rebuild(loan, context: context) }
    }

    static func togglePaid(_ p: LoanPayment) {
        if p.isPaid {
            p.isPaid = false
            p.paidDate = nil
            p.paidAmount = nil
        } else {
            p.isPaid = true
            p.paidDate = Calendar.current.startOfDay(for: Date())
            p.paidAmount = p.amount
        }
    }

    /// Таблица для Excel (CSV, разделитель «;»).
    static func csvFile(_ loan: Loan, carName: String) -> URL? {
        var lines = ["№;Дата платежа;Платёж;Основной долг;Проценты;Остаток долга;Статус;Дата оплаты;Оплачено"]
        for p in loan.sortedPayments {
            let cols: [String] = [
                String(p.number), Fmt.short(p.dueDate),
                String(Int64(p.amount.rounded())), String(Int64(p.principal.rounded())),
                String(Int64(p.interest.rounded())), String(Int64(p.balance.rounded())),
                p.isPaid ? "Оплачен" : "Не оплачен",
                p.paidDate.map(Fmt.short) ?? "",
                p.paidAmount.map { String(Int64($0.rounded())) } ?? "",
            ]
            lines.append(cols.joined(separator: ";"))
        }
        let text = "\u{FEFF}" + lines.joined(separator: "\r\n")
        let safe = (loan.title + " " + carName)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("График платежей - \(safe).csv")
        do {
            try text.data(using: .utf8)?.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}

// MARK: - Что требует внимания

struct CarAlert: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
    let urgency: Urgency
}

enum CarAlerts {
    static func list(for car: Car) -> [CarAlert] {
        var out: [CarAlert] = []

        for item in car.maintenance {
            let u = item.urgency(current: car.mileage)
            if u == .overdue || u == .soon {
                out.append(CarAlert(icon: "wrench.and.screwdriver.fill", title: item.name,
                                    detail: item.dueText(car: car), urgency: u))
            }
        }

        for doc in car.documents {
            guard let exp = doc.expiryDate else { continue }
            let days = Fmt.days(to: exp)
            if days < 0 {
                out.append(CarAlert(icon: doc.kind.icon, title: doc.displayTitle,
                                    detail: "Срок истёк " + Fmt.date(exp), urgency: .overdue))
            } else if days <= 30 {
                out.append(CarAlert(icon: doc.kind.icon, title: doc.displayTitle,
                                    detail: "Действует до " + Fmt.date(exp) + " (" + Fmt.relative(exp) + ")", urgency: .soon))
            }
        }

        if let loan = car.loan {
            let overdue = loan.overduePayments
            if !overdue.isEmpty {
                let sum = overdue.reduce(0) { $0 + $1.amount }
                out.append(CarAlert(icon: "creditcard.fill", title: "Просрочен платёж по кредиту",
                                    detail: "\(overdue.count) шт. на " + Fmt.money(sum), urgency: .overdue))
            } else if let next = loan.nextPayment, Fmt.days(to: next.dueDate) <= 7 {
                out.append(CarAlert(icon: "creditcard.fill", title: "Платёж по кредиту " + Fmt.relative(next.dueDate),
                                    detail: Fmt.money(next.amount) + " · " + Fmt.date(next.dueDate), urgency: .soon))
            }
        }

        return out.sorted { $0.urgency < $1.urgency }
    }
}

// MARK: - Напоминания

@MainActor
enum Reminders {
    private struct Item {
        let id: String
        let date: Date
        let title: String
        let body: String
    }

    /// Пересчитывает все уведомления по всем машинам.
    static func refresh(_ context: ModelContext) {
        let cars = (try? context.fetch(FetchDescriptor<Car>())) ?? []
        let cal = Calendar.current
        func at(_ day: Date, _ hour: Int) -> Date {
            cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
        }

        var items: [Item] = []
        for car in cars {
            let name = car.displayName + (car.plate.isEmpty ? "" : " · " + car.plate)

            for doc in car.documents where doc.remind {
                guard let exp = doc.expiryDate else { continue }
                let before = cal.date(byAdding: .day, value: -14, to: exp) ?? exp
                items.append(Item(id: "doc-\(doc.uid)-14", date: at(before, 10),
                                  title: doc.displayTitle + ": осталось 14 дней",
                                  body: name + " · действует до " + Fmt.date(exp)))
                items.append(Item(id: "doc-\(doc.uid)-0", date: at(exp, 10),
                                  title: doc.displayTitle + ": сегодня последний день", body: name))
            }

            for item in car.maintenance where item.remind {
                guard let next = item.nextDate else { continue }
                items.append(Item(id: "mnt-\(item.uid)", date: at(next, 10),
                                  title: "Пора менять: " + item.name, body: name))
            }

            if let loan = car.loan, loan.remind {
                for p in loan.sortedPayments where !p.isPaid {
                    let dayBefore = cal.date(byAdding: .day, value: -1, to: p.dueDate) ?? p.dueDate
                    let body = Fmt.money(p.amount) + " · " + loan.title + " · " + car.displayName
                    items.append(Item(id: "loan-\(p.uid)-1", date: at(dayBefore, 10),
                                      title: "Завтра платёж по кредиту", body: body))
                    items.append(Item(id: "loan-\(p.uid)-0", date: at(p.dueDate, 9),
                                      title: "Сегодня платёж по кредиту", body: body))
                }
            }
        }

        let now = Date()
        let upcoming = Array(items.filter { $0.date > now }.sorted { $0.date < $1.date }.prefix(60))
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard !upcoming.isEmpty else { return }

        Task { @MainActor in
            guard await authorized() else { return }
            for it in upcoming {
                let content = UNMutableNotificationContent()
                content.title = it.title
                content.body = it.body
                content.sound = .default
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: it.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: it.id, content: content, trigger: trigger))
            }
        }
    }

    private static func authorized() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }
}
