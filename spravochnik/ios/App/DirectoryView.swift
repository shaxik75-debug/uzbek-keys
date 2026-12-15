import SwiftUI

enum DirFilter: Hashable {
    case all, online, talking
    case dept(String)
}

struct DirectoryView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    @State private var filter: DirFilter = .all
    @State private var path = NavigationPath()

    private struct Group: Identifiable {
        let id: String
        let title: String
        let items: [Contact]
    }

    private var filtered: [Contact] {
        var list = store.all
        switch filter {
        case .all: break
        case .online: list = list.filter { let s = store.state(of: $0); return s == .online || s == .talking || s == .ringing || s == .busy }
        case .talking: list = list.filter { store.state(of: $0) == .talking }
        case .dept(let d): list = list.filter { $0.department == d }
        }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: "ё", with: "е")
        guard !q.isEmpty else { return list }
        let qDigits = q.filter(\.isNumber)
        let onlyDigits = !qDigits.isEmpty && q.allSatisfy { $0.isNumber || " +-()".contains($0) }
        let cyr = Translit.toCyr(q)
        let words = cyr.split(separator: " ").map(String.init)
        return list.filter { c in
            if onlyDigits { return c.digits.contains(qDigits) }
            let t = c.searchText
            return t.contains(q) || words.allSatisfy { t.contains($0) }
        }
    }

    private var groups: [Group] {
        let list = filtered
        if !query.isEmpty { return [Group(id: "found", title: "Найдено", items: list)] }
        if case .dept(let d) = filter { return [Group(id: d, title: d, items: list)] }
        let dict = Dictionary(grouping: list, by: \.department)
        let keys = dict.keys.sorted { a, b in
            if a.isEmpty != b.isEmpty { return !a.isEmpty }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }
        return keys.map { Group(id: $0, title: $0.isEmpty ? "Без отдела" : $0, items: dict[$0] ?? []) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10, pinnedViews: [.sectionHeaders]) {
                    HeaderCard()
                    chips
                    if store.all.isEmpty {
                        EmptyDirectory()
                    } else if groups.allSatisfy({ $0.items.isEmpty }) {
                        Text("Никого не нашли")
                            .foregroundStyle(Theme.text2)
                            .frame(maxWidth: .infinity).padding(.top, 40)
                    }
                    ForEach(groups) { g in
                        if !g.items.isEmpty {
                            Section {
                                ForEach(g.items) { c in
                                    NavigationLink(value: c) { ContactRow(contact: c) }
                                        .buttonStyle(.plain)
                                }
                            } header: {
                                SectionTitle(title: g.title, count: g.items.count, color: Theme.color(for: g.id == "found" ? "" : g.id))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(Theme.background)
            .navigationTitle("Справочник")
            .toolbarBackground(Theme.bg, for: .navigationBar)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Имя, отдел или номер")
            .navigationDestination(for: Contact.self) { c in ContactDetailView(contact: c) }
            .refreshable { await store.refresh() }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Chip(title: "Все", count: store.all.count, selected: filter == .all) { filter = .all }
                if store.pbxOnline {
                    let on = store.all.filter { let s = store.state(of: $0); return s != .offline && s != .unknown }.count
                    let talk = store.all.filter { store.state(of: $0) == .talking }.count
                    Chip(title: "В сети", count: on, color: Theme.green, selected: filter == .online) { filter = .online }
                    if talk > 0 {
                        Chip(title: "Разговаривают", count: talk, color: Theme.orange, selected: filter == .talking) { filter = .talking }
                    }
                }
                ForEach(store.departments, id: \.self) { d in
                    Chip(title: d, color: Theme.color(for: d), selected: filter == .dept(d)) {
                        filter = filter == .dept(d) ? .all : .dept(d)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .animation(.snappy, value: filter)
    }
}

struct SectionTitle: View {
    let title: String
    let count: Int
    let color: Color
    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4, height: 16)
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.text2)
                .lineLimit(1)
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Theme.text3)
            Spacer()
        }
        .padding(.vertical, 8)
        .background(Theme.bg.opacity(0.96))
    }
}

struct HeaderCard: View {
    @EnvironmentObject var store: Store
    @State private var spin = false

    var body: some View {
        HStack(spacing: 12) {
            Image("Logo")
                .resizable().scaledToFit()
                .frame(width: 44, height: 44)
                .shadow(color: Theme.accent.opacity(0.7), radius: spin ? 12 : 4)
                .rotationEffect(.degrees(spin ? 4 : -4))
                .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: spin)
                .onAppear { spin = true }
            VStack(alignment: .leading, spacing: 3) {
                Text("Grand Pharm Trade").font(.headline).foregroundStyle(.white)
                HStack(spacing: 6) {
                    Circle().fill(dot).frame(width: 8, height: 8)
                    Text(status).font(.caption).foregroundStyle(Theme.text2).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Theme.card2, Theme.card], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(LinearGradient(colors: [Theme.accent.opacity(0.5), Theme.accent2.opacity(0.3)], startPoint: .leading, endPoint: .trailing), lineWidth: 1))
        .padding(.top, 4)
    }

    private var dot: Color {
        switch store.pbx {
        case .ok: return Theme.green
        case .connecting: return Theme.yellow
        case .error: return Theme.red
        case .off: return Theme.gray
        }
    }

    private var status: String {
        switch store.pbx {
        case .ok(let d): return "АТС в сети · обновлено " + d.formatted(date: .omitted, time: .shortened)
        case .connecting: return "Подключаюсь к АТС…"
        case .error(let e): return e
        case .off: return "Статусы не подключены — Настройки → АТС"
        }
    }
}

struct ContactRow: View {
    @EnvironmentObject var store: Store
    let contact: Contact

    var body: some View {
        let st = store.state(of: contact)
        HStack(spacing: 12) {
            Avatar(name: contact.name, colorKey: contact.department, size: 46, state: st)
            VStack(alignment: .leading, spacing: 3) {
                Text(contact.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                let sub = [contact.position, contact.department].filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty {
                    Text(sub).font(.caption).foregroundStyle(Theme.text2).lineLimit(1)
                } else if contact.fromPbx {
                    Text("из АТС").font(.caption).foregroundStyle(Theme.text3)
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 4) {
                if !contact.ext.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "phone.fill").font(.caption2)
                        Text(contact.ext).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(LinearGradient(colors: [Theme.accent, Theme.accent2], startPoint: .leading, endPoint: .trailing)))
                } else if !contact.city.isEmpty || !contact.mobile.isEmpty {
                    Text(contact.city.isEmpty ? contact.mobile : contact.city)
                        .font(.caption.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Theme.text2)
                }
                if st != .unknown {
                    Text(st.title).font(.caption2.weight(.semibold)).foregroundStyle(st.color)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.border, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

struct EmptyDirectory: View {
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Label("Справочник пока пуст", systemImage: "tray").font(.headline).foregroundStyle(.white)
                Text("Загрузите файл contacts.json из общей папки компьютерного справочника: отправьте его себе в Telegram или на почту, откройте и нажмите «Поделиться» → «Справочник». Или: Настройки → «Загрузить файл».")
                    .font(.subheadline).foregroundStyle(Theme.text2)
                Text("Если подключить АТС (в офисной сети), здесь появятся все внутренние номера и кто сейчас в сети.")
                    .font(.subheadline).foregroundStyle(Theme.text2)
            }
        }
        .padding(.top, 8)
    }
}
