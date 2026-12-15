import Foundation
import SwiftUI

struct Notice: Identifiable {
    let id = UUID()
    let title: String
    let text: String
}

enum PbxState: Equatable {
    case off
    case connecting
    case ok(Date)
    case error(String)
}

@MainActor
final class Store: ObservableObject {
    @Published private(set) var contacts: [Contact] = []
    @Published private(set) var all: [Contact] = []            // справочник + номера из АТС, которых в нём нет
    @Published private(set) var departments: [String] = []
    @Published private(set) var statuses: [String: String] = [:]
    @Published private(set) var pbx: PbxState = .off
    @Published var notice: Notice?
    @Published var dialing = false

    private var pbxNames: [String: String] = [:]
    private var client: UcmClient?
    private var pollTask: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    // ---- настройки ----
    var host: String { get { defaults.string(forKey: "host") ?? "" } set { defaults.set(newValue, forKey: "host"); settingsChanged() } }
    var port: Int { get { let p = defaults.integer(forKey: "port"); return p == 0 ? 8089 : p } set { defaults.set(newValue, forKey: "port"); settingsChanged() } }
    var user: String { get { defaults.string(forKey: "user") ?? "" } set { defaults.set(newValue, forKey: "user"); settingsChanged() } }
    var password: String { get { Keychain.get("pbx-password") } set { Keychain.set(newValue, for: "pbx-password"); settingsChanged() } }
    var myExt: String { get { defaults.string(forKey: "myExt") ?? "" } set { defaults.set(newValue, forKey: "myExt"); objectWillChange.send() } }
    var showPbxOnly: Bool {
        get { defaults.object(forKey: "showPbxOnly") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showPbxOnly"); rebuild() }
    }
    var importedAt: Date? { defaults.object(forKey: "importedAt") as? Date }
    var importedName: String { defaults.string(forKey: "importedName") ?? "" }

    var pbxConfigured: Bool { !host.trimmingCharacters(in: .whitespaces).isEmpty && !user.isEmpty }
    var pbxOnline: Bool { if case .ok = pbx { return true } else { return false } }

    init() {
        load()
    }

    // ---- файл справочника на телефоне ----
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("contacts.json")
    }

    private func load() {
        if let data = try? Data(contentsOf: fileURL), let list = try? ContactsParser.parse(data, fileName: "contacts.json") {
            contacts = list
        }
        rebuild()
    }

    private func save() {
        struct F: Encodable { let version = 1; let contacts: [Contact] }
        if let data = try? JSONEncoder().encode(F(contacts: contacts)) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func importFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let list = try ContactsParser.parse(data, fileName: url.lastPathComponent)
            guard !list.isEmpty else { throw ImportError.empty }
            contacts = list
            save()
            defaults.set(Date(), forKey: "importedAt")
            defaults.set(url.lastPathComponent, forKey: "importedName")
            rebuild()
            let depts = Set(list.map(\.department).filter { !$0.isEmpty }).count
            notice = Notice(title: "Справочник загружен", text: "Контактов: \(list.count), отделов: \(depts).")
        } catch {
            notice = Notice(title: "Не получилось", text: error.localizedDescription)
        }
    }

    func clearContacts() {
        contacts = []
        try? FileManager.default.removeItem(at: fileURL)
        defaults.removeObject(forKey: "importedAt")
        defaults.removeObject(forKey: "importedName")
        rebuild()
    }

    private func rebuild() {
        var list = contacts.map { c -> Contact in
            var c = c
            if c.name.isEmpty, let n = pbxNames[c.ext], !n.isEmpty { c.name = n }
            if c.name.isEmpty { c.name = c.ext.isEmpty ? "Без имени" : "Номер \(c.ext)" }
            return c
        }
        if showPbxOnly {
            let known = Set(contacts.map(\.ext).filter { !$0.isEmpty })
            for (ext, name) in pbxNames where !known.contains(ext) {
                list.append(Contact(id: "pbx-" + ext, name: name.isEmpty ? "Номер \(ext)" : name, ext: ext, fromPbx: true))
            }
        }
        list.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        all = list
        departments = Array(Set(list.map(\.department).filter { !$0.isEmpty })).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func state(of c: Contact) -> LineState {
        guard !c.ext.isEmpty, pbxOnline else { return .unknown }
        return LineState(statuses[c.ext])
    }

    // ---- АТС ----
    private func settingsChanged() {
        client = nil
        objectWillChange.send()
    }

    private func currentClient() -> UcmClient? {
        guard pbxConfigured else { return nil }
        let k = "\(host.trimmingCharacters(in: .whitespaces))|\(port)|\(user)|\(password)"
        if let c = client, c.key == k { return c }
        client = UcmClient(host: host, port: port, user: user, pass: password)
        return client
    }

    func refresh() async {
        guard let c = currentClient() else { pbx = .off; return }
        if case .ok = pbx {} else { pbx = .connecting }
        do {
            let list = try await c.listAccounts()
            var st: [String: String] = [:], nm: [String: String] = [:]
            for a in list { st[a.ext] = a.status; nm[a.ext] = a.name }
            statuses = st
            let namesChanged = nm != pbxNames
            pbxNames = nm
            pbx = .ok(Date())
            if namesChanged { rebuild() }
        } catch {
            if Task.isCancelled { return }
            pbx = .error(UcmClient.describe(error))
        }
    }

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    func testConnection() async {
        client = nil
        pbx = .connecting
        await refresh()
        switch pbx {
        case .ok: notice = Notice(title: "АТС подключена", text: "Номеров на АТС: \(statuses.count). Статусы обновляются каждые 10 секунд.")
        case .error(let e): notice = Notice(title: "Нет подключения", text: e)
        default: break
        }
    }

    /// Позвонить с рабочего телефона через АТС
    func dialFromDesk(_ number: String) async {
        guard !myExt.isEmpty else {
            notice = Notice(title: "Укажите свой номер", text: "Настройки → «Мой внутренний номер».")
            return
        }
        guard let c = currentClient() else {
            notice = Notice(title: "АТС не настроена", text: "Настройки → «Подключение к АТС».")
            return
        }
        dialing = true
        defer { dialing = false }
        do {
            try await c.dial(from: myExt, to: number)
            notice = Notice(title: "Звоним", text: "Сейчас зазвонит ваш рабочий телефон \(myExt). Снимите трубку — АТС наберёт \(number).")
        } catch {
            notice = Notice(title: "Не получилось позвонить", text: UcmClient.describe(error))
        }
    }
}
