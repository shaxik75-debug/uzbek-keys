import Foundation
import SwiftData
import SwiftUI

// MARK: - Категории

enum TaskCategory: String, CaseIterable, Identifiable, Hashable {
    case home, work, friends, personal, family, finance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Дом"
        case .work: return "Работа"
        case .friends: return "Друзья"
        case .personal: return "Личное"
        case .family: return "Семья"
        case .finance: return "Финансы"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .work: return "briefcase.fill"
        case .friends: return "person.2.fill"
        case .personal: return "person.fill"
        case .family: return "figure.2.and.child.holdinghands"
        case .finance: return "banknote.fill"
        }
    }

    var color: Color {
        switch self {
        case .home: return Color(red: 0.13, green: 0.72, blue: 0.36)
        case .work: return Color(red: 0.23, green: 0.51, blue: 0.96)
        case .friends: return Color(red: 0.96, green: 0.58, blue: 0.04)
        case .personal: return Color(red: 0.92, green: 0.28, blue: 0.58)
        case .family: return Color(red: 0.55, green: 0.36, blue: 0.96)
        case .finance: return Color(red: 0.05, green: 0.62, blue: 0.58)
        }
    }

    var defaultSubcategories: [String] {
        switch self {
        case .home: return ["Покупки", "Уборка", "Ремонт", "Готовка"]
        case .work: return ["Встречи", "Проекты", "Звонки", "Отчёты"]
        case .friends: return ["Встречи", "Дни рождения", "Подарки"]
        case .personal: return ["Здоровье", "Тренировки", "Учёба", "Хобби"]
        case .family: return ["Дети", "Родители", "Праздники"]
        case .finance: return ["Платежи", "Коммунальные", "Кредиты", "Накопления"]
        }
    }
}

// MARK: - Повтор

enum RepeatRule: String, CaseIterable, Identifiable {
    case none, daily, weekly, monthly, yearly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Не повторять"
        case .daily: return "Каждый день"
        case .weekly: return "Каждую неделю"
        case .monthly: return "Каждый месяц"
        case .yearly: return "Каждый год"
        }
    }

    func next(after date: Date) -> Date? {
        let cal = Calendar.current
        switch self {
        case .none: return nil
        case .daily: return cal.date(byAdding: .day, value: 1, to: date)
        case .weekly: return cal.date(byAdding: .weekOfYear, value: 1, to: date)
        case .monthly: return cal.date(byAdding: .month, value: 1, to: date)
        case .yearly: return cal.date(byAdding: .year, value: 1, to: date)
        }
    }
}

// MARK: - Модели

@Model
final class TaskItem {
    var title: String = ""
    var notes: String = ""
    var categoryRaw: String = "home"
    var subcategory: String = ""
    var dueDate: Date?
    var hasTime: Bool = false
    var remind: Bool = false
    var repeatRaw: String = "none"
    var isImportant: Bool = false
    var isDone: Bool = false
    var amount: Double?
    var createdAt: Date = Date()
    var completedAt: Date?
    var reminderID: String = ""

    @Relationship(deleteRule: .cascade, inverse: \ChecklistItem.task)
    var checklist: [ChecklistItem] = []

    @Relationship(deleteRule: .cascade, inverse: \TaskPhoto.task)
    var photos: [TaskPhoto] = []

    init(title: String, category: TaskCategory) {
        self.title = title
        self.categoryRaw = category.rawValue
        self.createdAt = Date()
        self.reminderID = UUID().uuidString
    }

    var category: TaskCategory {
        get { TaskCategory(rawValue: categoryRaw) ?? .home }
        set { categoryRaw = newValue.rawValue }
    }

    var repeatRule: RepeatRule {
        get { RepeatRule(rawValue: repeatRaw) ?? .none }
        set { repeatRaw = newValue.rawValue }
    }

    var sortedChecklist: [ChecklistItem] {
        checklist.sorted { $0.position < $1.position }
    }

    var sortedPhotos: [TaskPhoto] {
        photos.sorted { $0.createdAt < $1.createdAt }
    }

    var checklistDoneCount: Int {
        checklist.filter { $0.isDone }.count
    }

    var isOverdue: Bool {
        guard !isDone, let due = dueDate else { return false }
        if hasTime { return due < Date() }
        return due < Calendar.current.startOfDay(for: Date())
    }

    var isRepeating: Bool {
        repeatRule != .none && dueDate != nil
    }
}

@Model
final class ChecklistItem {
    var text: String = ""
    var isDone: Bool = false
    var position: Int = 0
    var task: TaskItem?

    init(text: String, position: Int) {
        self.text = text
        self.position = position
    }
}

@Model
final class TaskPhoto {
    @Attribute(.externalStorage) var imageData: Data = Data()
    @Attribute(.externalStorage) var thumbData: Data = Data()
    var createdAt: Date = Date()
    var task: TaskItem?

    init(imageData: Data, thumbData: Data) {
        self.imageData = imageData
        self.thumbData = thumbData
        self.createdAt = Date()
    }
}

@Model
final class Subcategory {
    var name: String = ""
    var categoryRaw: String = "home"
    var position: Int = 0

    init(name: String, category: TaskCategory, position: Int) {
        self.name = name
        self.categoryRaw = category.rawValue
        self.position = position
    }
}

// MARK: - Сортировка

func byDue(_ a: TaskItem, _ b: TaskItem) -> Bool {
    switch (a.dueDate, b.dueDate) {
    case let (x?, y?):
        if x == y { return a.createdAt > b.createdAt }
        return x < y
    case (nil, nil):
        return a.createdAt > b.createdAt
    case (nil, _):
        return false
    case (_, nil):
        return true
    }
}
