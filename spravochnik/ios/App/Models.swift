import Foundation

struct Contact: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var department: String
    var position: String
    var ext: String        // внутренний номер
    var city: String
    var mobile: String
    var email: String
    var note: String
    var fromPbx: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, name, department, position, city, mobile, email, note, fromPbx
        case ext = "internal"
    }

    init(id: String, name: String, department: String = "", position: String = "", ext: String = "",
         city: String = "", mobile: String = "", email: String = "", note: String = "", fromPbx: Bool = false) {
        self.id = id; self.name = name; self.department = department; self.position = position; self.ext = ext
        self.city = city; self.mobile = mobile; self.email = email; self.note = note; self.fromPbx = fromPbx
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func s(_ k: CodingKeys) -> String {
            if let v = try? c.decodeIfPresent(String.self, forKey: k) { return v.trimmingCharacters(in: .whitespacesAndNewlines) }
            if let n = try? c.decodeIfPresent(Int.self, forKey: k) { return String(n) }
            return ""
        }
        name = s(.name); department = s(.department); position = s(.position); ext = s(.ext)
        city = s(.city); mobile = s(.mobile); email = s(.email); note = s(.note)
        let i = s(.id)
        id = i.isEmpty ? UUID().uuidString : i
        fromPbx = (try? c.decodeIfPresent(Bool.self, forKey: .fromPbx)) ?? false
    }

    var departmentTitle: String { department.isEmpty ? "Без отдела" : department }

    /// Для поиска: всё в нижнем регистре, ё → е
    var searchText: String {
        [name, department, position, note, email].joined(separator: " ").lowercased().replacingOccurrences(of: "ё", with: "е")
    }
    var digits: String { [ext, city, mobile].map { $0.filter(\.isNumber) }.joined(separator: " ") }
}

private struct ContactsFile: Codable {
    var version: Int?
    var contacts: [Contact]
}

enum ContactsParser {
    /// contacts.json из компьютерного справочника ({"contacts":[...]} или просто массив) или CSV-выгрузка
    static func parse(_ raw: Data, fileName: String) throws -> [Contact] {
        var data = raw
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { data = data.dropFirst(3) }
        else if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
                let s = String(data: data, encoding: .utf16) { data = Data(s.utf8) }
        let lower = fileName.lowercased()
        if lower.hasSuffix(".csv") || lower.hasSuffix(".txt") { return try parseCSV(data) }
        let dec = JSONDecoder()
        if let f = try? dec.decode(ContactsFile.self, from: data) { return f.contacts }
        if let arr = try? dec.decode([Contact].self, from: data) { return arr }
        if let list = try? parseCSV(data), !list.isEmpty { return list }
        throw ImportError.format
    }

    static func parseCSV(_ data: Data) throws -> [Contact] {
        guard var text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) else { throw ImportError.format }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let rows = csvRows(text)
        guard rows.count > 1 else { throw ImportError.format }
        let sep = rows[0]
        func col(_ names: [String]) -> Int? {
            sep.firstIndex { h in names.contains { h.lowercased().contains($0) } }
        }
        let iName = col(["фио", "имя", "name"]) ?? 0
        let iDept = col(["отдел", "department"])
        let iPos = col(["должн", "position"])
        let iExt = col(["внутр", "internal", "ext"])
        let iCity = col(["город", "city"])
        let iMob = col(["моб", "mobile"])
        let iMail = col(["mail", "почт"])
        let iNote = col(["замет", "note", "примеч"])
        var out: [Contact] = []
        for (n, r) in rows.dropFirst().enumerated() {
            func v(_ i: Int?) -> String {
                guard let i = i, i < r.count else { return "" }
                var s = r[i].trimmingCharacters(in: .whitespaces)
                if s.hasPrefix("=\"") && s.hasSuffix("\"") { s = String(s.dropFirst(2).dropLast()) }
                return s
            }
            let name = v(iName)
            if name.isEmpty && v(iExt).isEmpty { continue }
            out.append(Contact(id: "csv-\(n)", name: name, department: v(iDept) == "—" ? "" : v(iDept), position: v(iPos), ext: v(iExt),
                               city: v(iCity), mobile: v(iMob), email: v(iMail), note: v(iNote)))
        }
        return out
    }

    static func csvRows(_ text: String) -> [[String]] {
        let firstLine = text.prefix { $0 != "\n" }
        let delim: Character = firstLine.filter { $0 == ";" }.count >= firstLine.filter { $0 == "," }.count ? ";" : ","
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var it = Array(text)
        var i = 0
        while i < it.count {
            let ch = it[i]
            if quoted {
                if ch == "\"" {
                    if i + 1 < it.count && it[i + 1] == "\"" { field.append("\""); i += 1 } else { quoted = false }
                } else { field.append(ch) }
            } else if ch == "\"" && field.isEmpty {
                quoted = true
            } else if ch == delim {
                row.append(field); field = ""
            } else if ch == "\n" || ch == "\r\n" {
                row.append(field); field = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else if ch == "\r" {
            } else { field.append(ch) }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        it.removeAll()
        return rows
    }
}

enum ImportError: LocalizedError {
    case format, empty
    var errorDescription: String? {
        switch self {
        case .format: return "Не удалось прочитать файл. Нужен contacts.json из папки справочника или выгрузка CSV."
        case .empty: return "В файле нет ни одного контакта."
        }
    }
}

/// Простая транслитерация латиницы в кириллицу, чтобы «jalilov» находил «Жалилов»
enum Translit {
    private static let pairs: [(String, String)] = [
        ("shch", "щ"), ("sh", "ш"), ("ch", "ч"), ("zh", "ж"), ("kh", "х"), ("ts", "ц"), ("ya", "я"), ("yu", "ю"), ("yo", "е"), ("ye", "е"),
        ("o'", "у"), ("g'", "г"), ("a", "а"), ("b", "б"), ("v", "в"), ("g", "г"), ("d", "д"), ("e", "е"), ("z", "з"), ("i", "и"),
        ("y", "й"), ("k", "к"), ("l", "л"), ("m", "м"), ("n", "н"), ("o", "о"), ("p", "п"), ("r", "р"), ("s", "с"), ("t", "т"),
        ("u", "у"), ("f", "ф"), ("h", "х"), ("c", "ц"), ("x", "х"), ("j", "ж"), ("q", "к"), ("w", "в")
    ]

    static func toCyr(_ s: String) -> String {
        var r = s.lowercased()
        guard r.range(of: "[a-z]", options: .regularExpression) != nil else { return r }
        for (a, b) in pairs { r = r.replacingOccurrences(of: a, with: b) }
        return r
    }
}
