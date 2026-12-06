import Foundation
import SwiftData
import SwiftUI

// MARK: - Справочники

enum FuelType: String, CaseIterable, Identifiable {
    case petrol, methane, petrolMethane, propane, diesel, hybrid, electric

    var id: String { rawValue }

    var title: String {
        switch self {
        case .petrol: return "Бензин"
        case .methane: return "Метан"
        case .petrolMethane: return "Бензин + метан"
        case .propane: return "Пропан"
        case .diesel: return "Дизель"
        case .hybrid: return "Гибрид"
        case .electric: return "Электро"
        }
    }
}

enum Transmission: String, CaseIterable, Identifiable {
    case manual, automatic, robot, cvt

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: return "Механика"
        case .automatic: return "Автомат"
        case .robot: return "Робот"
        case .cvt: return "Вариатор"
        }
    }
}

enum DocKind: String, CaseIterable, Identifiable {
    case techPassport, license, osago, kasko, inspection, tint, proxy, gasCylinder, purchase, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .techPassport: return "Техпаспорт"
        case .license: return "Водительские права"
        case .osago: return "Страховка (ОСАГО)"
        case .kasko: return "КАСКО"
        case .inspection: return "Техосмотр"
        case .tint: return "Разрешение на тонировку"
        case .proxy: return "Доверенность"
        case .gasCylinder: return "Газовый баллон"
        case .purchase: return "Договор купли-продажи"
        case .other: return "Другой документ"
        }
    }

    var icon: String {
        switch self {
        case .techPassport: return "doc.text.fill"
        case .license: return "person.text.rectangle.fill"
        case .osago, .kasko: return "shield.fill"
        case .inspection: return "checkmark.seal.fill"
        case .tint: return "sun.max.fill"
        case .proxy: return "signature"
        case .gasCylinder: return "flame.fill"
        case .purchase: return "doc.richtext.fill"
        case .other: return "doc.fill"
        }
    }

    var color: Color {
        switch self {
        case .techPassport: return .blue
        case .license: return .indigo
        case .osago: return .green
        case .kasko: return .teal
        case .inspection: return .mint
        case .tint: return .orange
        case .proxy: return .purple
        case .gasCylinder: return .red
        case .purchase: return .brown
        case .other: return .gray
        }
    }
}

enum Fault: String, CaseIterable, Identifiable {
    case unknown, me, other, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unknown: return "Не установлено"
        case .me: return "Виноват я"
        case .other: return "Виновата другая сторона"
        case .both: return "Обоюдная вина"
        }
    }
}

enum ServiceKind: String, CaseIterable, Identifiable {
    case maintenance, replacement, repair, tires, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .maintenance: return "ТО"
        case .replacement: return "Замена"
        case .repair: return "Ремонт"
        case .tires: return "Шины"
        case .other: return "Другое"
        }
    }

    var icon: String {
        switch self {
        case .maintenance: return "wrench.and.screwdriver.fill"
        case .replacement: return "arrow.triangle.2.circlepath"
        case .repair: return "hammer.fill"
        case .tires: return "circle.circle.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .maintenance: return .blue
        case .replacement: return .green
        case .repair: return .orange
        case .tires: return .gray
        case .other: return .purple
        }
    }
}

enum LoanType: String, CaseIterable, Identifiable {
    case annuity, differentiated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .annuity: return "Аннуитетный"
        case .differentiated: return "Дифференцированный"
        }
    }

    var hint: String {
        switch self {
        case .annuity: return "Платёж каждый месяц одинаковый."
        case .differentiated: return "Долг гасится равными частями, платёж уменьшается."
        }
    }
}

// MARK: - Машина

@Model
final class Car {
    var brand: String = ""
    var modelName: String = ""
    var year: Int?
    var plate: String = ""
    var vin: String = ""
    var engineNumber: String = ""
    var bodyNumber: String = ""
    var color: String = ""
    var bodyType: String = ""
    var engine: String = ""
    var fuelRaw: String = "petrol"
    var transmissionRaw: String = "manual"
    var owner: String = ""
    var purchaseDate: Date?
    var purchasePrice: Double?
    var purchaseMileage: Int?
    var mileage: Int = 0
    var mileageDate: Date?
    var notes: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    @Attribute(.externalStorage) var photoThumb: Data?
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \CarDocument.car)
    var documents: [CarDocument] = []

    @Relationship(deleteRule: .cascade, inverse: \Accident.car)
    var accidents: [Accident] = []

    @Relationship(deleteRule: .cascade, inverse: \MileageEntry.car)
    var mileageEntries: [MileageEntry] = []

    @Relationship(deleteRule: .cascade, inverse: \ServiceRecord.car)
    var services: [ServiceRecord] = []

    @Relationship(deleteRule: .cascade, inverse: \MaintenanceItem.car)
    var maintenance: [MaintenanceItem] = []

    @Relationship(deleteRule: .cascade, inverse: \Loan.car)
    var loans: [Loan] = []

    init() {
        createdAt = Date()
    }

    var fuel: FuelType {
        get { FuelType(rawValue: fuelRaw) ?? .petrol }
        set { fuelRaw = newValue.rawValue }
    }

    var transmission: Transmission {
        get { Transmission(rawValue: transmissionRaw) ?? .manual }
        set { transmissionRaw = newValue.rawValue }
    }

    var displayName: String {
        let name = [brand, modelName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return name.isEmpty ? "Новая машина" : name
    }

    var loan: Loan? { loans.sorted { $0.createdAt < $1.createdAt }.first }

    var sortedDocuments: [CarDocument] {
        documents.sorted { $0.createdAt < $1.createdAt }
    }

    var sortedAccidents: [Accident] {
        accidents.sorted { $0.date > $1.date }
    }

    var sortedServices: [ServiceRecord] {
        services.sorted { a, b in
            if a.date == b.date { return a.createdAt > b.createdAt }
            return a.date > b.date
        }
    }

    var sortedMileage: [MileageEntry] {
        mileageEntries.sorted { a, b in
            if a.date == b.date { return a.km > b.km }
            return a.date > b.date
        }
    }

    /// Средний пробег в день по журналу пробега (нужно минимум 2 недели записей).
    var kmPerDay: Double? {
        let entries = mileageEntries.sorted { $0.date < $1.date }
        guard let first = entries.first, let last = entries.last else { return nil }
        let days = last.date.timeIntervalSince(first.date) / 86_400
        guard days >= 14, last.km > first.km else { return nil }
        return Double(last.km - first.km) / days
    }
}

// MARK: - Файлы (фото, сканы, PDF)

@Model
final class Attachment {
    @Attribute(.externalStorage) var data: Data = Data()
    @Attribute(.externalStorage) var thumbData: Data = Data()
    var isPDF: Bool = false
    var fileName: String = ""
    var uid: String = ""
    var createdAt: Date = Date()

    var document: CarDocument?
    var accident: Accident?
    var service: ServiceRecord?
    var loan: Loan?

    init(data: Data, thumbData: Data, isPDF: Bool, fileName: String) {
        self.data = data
        self.thumbData = thumbData
        self.isPDF = isPDF
        self.fileName = fileName
        self.uid = UUID().uuidString
        self.createdAt = Date()
    }
}

// MARK: - Документы

@Model
final class CarDocument {
    var kindRaw: String = "other"
    var title: String = ""
    var number: String = ""
    var issueDate: Date?
    var expiryDate: Date?
    var remind: Bool = true
    var notes: String = ""
    var uid: String = ""
    var createdAt: Date = Date()
    var car: Car?

    @Relationship(deleteRule: .cascade, inverse: \Attachment.document)
    var files: [Attachment] = []

    init(kind: DocKind) {
        self.kindRaw = kind.rawValue
        self.uid = UUID().uuidString
        self.createdAt = Date()
    }

    var kind: DocKind {
        get { DocKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? kind.title : t
    }

    var sortedFiles: [Attachment] { files.sorted { $0.createdAt < $1.createdAt } }
}

// MARK: - ДТП

@Model
final class Accident {
    var date: Date = Date()
    var place: String = ""
    var details: String = ""
    var damage: String = ""
    var mileage: Int?
    var faultRaw: String = "unknown"
    var otherDriver: String = ""
    var otherPhone: String = ""
    var otherCar: String = ""
    var otherPlate: String = ""
    var otherInsurance: String = ""
    var protocolNumber: String = ""
    var repairCost: Double?
    var insurancePaid: Double?
    var isRepaired: Bool = false
    var notes: String = ""
    var createdAt: Date = Date()
    var car: Car?

    @Relationship(deleteRule: .cascade, inverse: \Attachment.accident)
    var photos: [Attachment] = []

    init() {
        self.date = Date()
        self.createdAt = Date()
    }

    var fault: Fault {
        get { Fault(rawValue: faultRaw) ?? .unknown }
        set { faultRaw = newValue.rawValue }
    }

    var sortedPhotos: [Attachment] { photos.sorted { $0.createdAt < $1.createdAt } }
}

// MARK: - Пробег

@Model
final class MileageEntry {
    var date: Date = Date()
    var km: Int = 0
    var note: String = ""
    var car: Car?

    init(km: Int, date: Date, note: String = "") {
        self.km = km
        self.date = date
        self.note = note
    }
}

// MARK: - Обслуживание (история)

@Model
final class ServiceRecord {
    var date: Date = Date()
    var mileage: Int?
    var kindRaw: String = "maintenance"
    var title: String = ""
    var work: String = ""
    var doneItems: [String] = []
    var place: String = ""
    var cost: Double?
    var notes: String = ""
    var createdAt: Date = Date()
    var car: Car?

    @Relationship(deleteRule: .cascade, inverse: \Attachment.service)
    var files: [Attachment] = []

    init(kind: ServiceKind) {
        self.kindRaw = kind.rawValue
        self.date = Calendar.current.startOfDay(for: Date())
        self.createdAt = Date()
    }

    var kind: ServiceKind {
        get { ServiceKind(rawValue: kindRaw) ?? .maintenance }
        set { kindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return t }
        if doneItems.count == 1 { return doneItems[0] }
        return kind.title
    }

    var sortedFiles: [Attachment] { files.sorted { $0.createdAt < $1.createdAt } }
}

// MARK: - График замен

@Model
final class MaintenanceItem {
    var name: String = ""
    var intervalKm: Int?
    var intervalMonths: Int?
    var lastKm: Int?
    var lastDate: Date?
    var remind: Bool = true
    var position: Int = 0
    var uid: String = ""
    var car: Car?

    init(name: String, intervalKm: Int?, intervalMonths: Int?, position: Int) {
        self.name = name
        self.intervalKm = intervalKm
        self.intervalMonths = intervalMonths
        self.position = position
        self.uid = UUID().uuidString
    }
}

// MARK: - Кредит

@Model
final class Loan {
    var bank: String = ""
    var contractNumber: String = ""
    var carPrice: Double?
    var downPayment: Double?
    var amount: Double?
    var rate: Double?
    var termMonths: Int?
    var firstPaymentDate: Date = Date()
    var typeRaw: String = "annuity"
    var remind: Bool = true
    var notes: String = ""
    var scheduleKey: String = ""
    var createdAt: Date = Date()
    var car: Car?

    @Relationship(deleteRule: .cascade, inverse: \LoanPayment.loan)
    var payments: [LoanPayment] = []

    @Relationship(deleteRule: .cascade, inverse: \Attachment.loan)
    var files: [Attachment] = []

    init() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        self.firstPaymentDate = cal.date(byAdding: .month, value: 1, to: today) ?? today
        self.createdAt = Date()
    }

    var loanType: LoanType {
        get { LoanType(rawValue: typeRaw) ?? .annuity }
        set { typeRaw = newValue.rawValue }
    }

    var sortedPayments: [LoanPayment] { payments.sorted { $0.number < $1.number } }
    var sortedFiles: [Attachment] { files.sorted { $0.createdAt < $1.createdAt } }
}

@Model
final class LoanPayment {
    var number: Int = 0
    var dueDate: Date = Date()
    var amount: Double = 0
    var principal: Double = 0
    var interest: Double = 0
    var balance: Double = 0
    var isPaid: Bool = false
    var paidDate: Date?
    var paidAmount: Double?
    var uid: String = ""
    var loan: Loan?

    init(number: Int, dueDate: Date, amount: Double, principal: Double, interest: Double, balance: Double) {
        self.number = number
        self.dueDate = dueDate
        self.amount = amount
        self.principal = principal
        self.interest = interest
        self.balance = balance
        self.uid = UUID().uuidString
    }
}
