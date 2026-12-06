import Foundation
import SwiftData
import UIKit
import UserNotifications

// MARK: - Напоминания (локальные уведомления)

@MainActor
enum Reminders {
    static func requestAuthorization() async -> Bool {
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

    static func cancel(_ task: TaskItem) {
        guard !task.reminderID.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [task.reminderID])
    }

    static func schedule(_ task: TaskItem) {
        cancel(task)
        guard task.remind, !task.isDone, let due = task.dueDate else { return }
        if task.reminderID.isEmpty { task.reminderID = UUID().uuidString }

        let cal = Calendar.current
        var fire = due
        if !task.hasTime {
            fire = cal.date(bySettingHour: 9, minute: 0, second: 0, of: due) ?? due
        }

        let content = UNMutableNotificationContent()
        content.title = task.title
        var body = task.category.title
        if !task.subcategory.isEmpty { body += " · " + task.subcategory }
        if let amount = task.amount { body += " · " + Fmt.money(amount) }
        if !task.checklist.isEmpty { body += " · пунктов: \(task.checklist.count)" }
        content.body = body
        content.sound = .default

        let components: Set<Calendar.Component>
        let repeats: Bool
        switch task.repeatRule {
        case .none:
            guard fire > Date() else { return }
            components = [.year, .month, .day, .hour, .minute]
            repeats = false
        case .daily:
            components = [.hour, .minute]
            repeats = true
        case .weekly:
            components = [.weekday, .hour, .minute]
            repeats = true
        case .monthly:
            components = [.day, .hour, .minute]
            repeats = true
        case .yearly:
            components = [.month, .day, .hour, .minute]
            repeats = true
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: cal.dateComponents(components, from: fire), repeats: repeats)
        let request = UNNotificationRequest(identifier: task.reminderID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }
}

// MARK: - Действия с задачами

@MainActor
enum TaskActions {
    static func toggleDone(_ task: TaskItem, context: ModelContext) {
        if task.isDone {
            task.isDone = false
            task.completedAt = nil
            Reminders.schedule(task)
            return
        }

        if task.isRepeating, let due = task.dueDate {
            // Запись в историю, а сама задача переходит на следующий срок
            let record = TaskItem(title: task.title, category: task.category)
            record.notes = task.notes
            record.subcategory = task.subcategory
            record.dueDate = due
            record.hasTime = task.hasTime
            record.amount = task.amount
            record.isImportant = task.isImportant
            record.isDone = true
            record.completedAt = Date()
            context.insert(record)

            let limit = task.hasTime ? Date() : Calendar.current.startOfDay(for: Date())
            var next = task.repeatRule.next(after: due) ?? due
            var steps = 0
            while next < limit && steps < 2000 {
                next = task.repeatRule.next(after: next) ?? next
                steps += 1
            }
            task.dueDate = next
            for item in task.checklist { item.isDone = false }
            Reminders.schedule(task)
        } else {
            task.isDone = true
            task.completedAt = Date()
            Reminders.cancel(task)
        }
        try? context.save()
    }

    static func delete(_ task: TaskItem, context: ModelContext) {
        Reminders.cancel(task)
        context.delete(task)
        try? context.save()
    }

    static func seedIfNeeded(context: ModelContext) {
        let key = "seeded.v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }

        for category in TaskCategory.allCases {
            for (index, name) in category.defaultSubcategories.enumerated() {
                context.insert(Subcategory(name: name, category: category, position: index))
            }
        }

        let sample = TaskItem(title: "Купить продукты", category: .home)
        sample.subcategory = "Покупки"
        sample.notes = "Зайти в магазин по дороге домой. Отмечайте купленное галочкой."
        sample.dueDate = Calendar.current.startOfDay(for: Date())
        context.insert(sample)
        for (index, text) in ["Молоко", "Хлеб", "Яйца", "Фрукты", "Курица"].enumerated() {
            sample.checklist.append(ChecklistItem(text: text, position: index))
        }

        let workout = TaskItem(title: "Тренировка", category: .personal)
        workout.subcategory = "Тренировки"
        workout.notes = "Разминка 10 минут, отжимания 3×15, приседания 3×20, планка 1 минута."
        workout.dueDate = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
        workout.repeatRule = .weekly
        context.insert(workout)

        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }
}

// MARK: - Форматирование

enum Fmt {
    static let ru = Locale(identifier: "ru_RU")

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.setLocalizedDateFormatFromTemplate("d MMMM")
        return f
    }()

    private static let dayYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.setLocalizedDateFormatFromTemplate("d MMMM yyyy")
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.dateFormat = "EEEE"
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = ru
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let moneyFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.decimalSeparator = ","
        f.maximumFractionDigits = 2
        return f
    }()

    static func due(_ date: Date, hasTime: Bool) -> String {
        let cal = Calendar.current
        var text: String
        if cal.isDateInToday(date) {
            text = "Сегодня"
        } else if cal.isDateInTomorrow(date) {
            text = "Завтра"
        } else if cal.isDateInYesterday(date) {
            text = "Вчера"
        } else if let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day,
                  days > 1, days < 7 {
            text = weekdayFormatter.string(from: date).capitalized(with: ru)
        } else if cal.isDate(date, equalTo: Date(), toGranularity: .year) {
            text = dayFormatter.string(from: date)
        } else {
            text = dayYearFormatter.string(from: date)
        }
        if hasTime { text += ", " + timeFormatter.string(from: date) }
        return text
    }

    static func money(_ value: Double) -> String {
        (moneyFormatter.string(from: NSNumber(value: value)) ?? String(value)) + " сум"
    }

    static func moneyInput(_ value: Double?) -> String {
        guard let value else { return "" }
        if value == value.rounded() { return String(Int64(value)) }
        return String(value)
    }

    static func parseMoney(_ text: String) -> Double? {
        let cleaned = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}

// MARK: - Фото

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
