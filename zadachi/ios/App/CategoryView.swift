import SwiftData
import SwiftUI

struct CategoryView: View {
    let category: TaskCategory

    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt, order: .reverse) private var allTasks: [TaskItem]
    @Query(sort: \Subcategory.position) private var allSubs: [Subcategory]

    @State private var selectedSub: String? = nil
    @State private var showDone = false
    @State private var showNew = false
    @State private var showManage = false

    private var subs: [Subcategory] {
        allSubs.filter { $0.categoryRaw == category.rawValue }
    }

    private var categoryTasks: [TaskItem] {
        allTasks.filter { $0.categoryRaw == category.rawValue }
    }

    private var filtered: [TaskItem] {
        guard let selectedSub else { return categoryTasks }
        return categoryTasks.filter { $0.subcategory == selectedSub }
    }

    private var active: [TaskItem] {
        filtered.filter { !$0.isDone }.sorted(by: byDue)
    }

    private var done: [TaskItem] {
        filtered.filter { $0.isDone }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    private func count(for sub: String?) -> Int {
        categoryTasks.filter { !$0.isDone && (sub == nil || $0.subcategory == sub) }.count
    }

    var body: some View {
        List {
            if category == .finance {
                Section {
                    FinanceSummary(tasks: categoryTasks)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(title: "Все · \(count(for: nil))", selected: selectedSub == nil, color: category.color) {
                            withAnimation { selectedSub = nil }
                        }
                        ForEach(subs) { sub in
                            let n = count(for: sub.name)
                            Chip(title: n > 0 ? "\(sub.name) · \(n)" : sub.name,
                                 selected: selectedSub == sub.name,
                                 color: category.color) {
                                withAnimation { selectedSub = sub.name }
                            }
                        }
                        Button {
                            showManage = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 36, height: 36)
                                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(category.color)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            Section {
                if active.isEmpty {
                    EmptyHint(systemImage: category.icon,
                              title: "Нет активных задач",
                              subtitle: "Нажмите «+», чтобы добавить")
                } else {
                    ForEach(active) { task in
                        TaskRow(task: task, showCategory: false)
                    }
                }
            } header: {
                Text("Активные · \(active.count)")
            }

            if !done.isEmpty {
                Section {
                    if showDone {
                        ForEach(done) { task in
                            TaskRow(task: task, showCategory: false)
                        }
                    }
                } header: {
                    Button {
                        withAnimation { showDone.toggle() }
                    } label: {
                        HStack {
                            Text("Выполненные · \(done.count)")
                            Spacer()
                            Image(systemName: showDone ? "chevron.up" : "chevron.down")
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(category.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showManage = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Подкатегории")
            }
        }
        .safeAreaInset(edge: .bottom, alignment: .trailing) {
            AddButton(color: category.color) { showNew = true }
        }
        .sheet(isPresented: $showNew) {
            TaskEditView(category: category, subcategory: selectedSub ?? "")
        }
        .sheet(isPresented: $showManage) {
            SubcategoryManager(category: category)
        }
    }
}

// MARK: - Финансы: итоги

struct FinanceSummary: View {
    let tasks: [TaskItem]

    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let open = tasks.filter { !$0.isDone }
        let toPay = open.compactMap { $0.amount }.reduce(0, +)
        let overdue = open.filter { $0.isOverdue }.compactMap { $0.amount }.reduce(0, +)
        let thisMonthOpen = open.filter { task in
            guard let due = task.dueDate else { return false }
            return due < (cal.date(byAdding: .month, value: 1, to: cal.startOfMonth(now)) ?? now)
        }
        .compactMap { $0.amount }.reduce(0, +)
        let paid = tasks.filter { task in
            guard task.isDone, let at = task.completedAt else { return false }
            return cal.isDate(at, equalTo: now, toGranularity: .month)
        }
        .compactMap { $0.amount }.reduce(0, +)

        VStack(spacing: 10) {
            HStack(spacing: 10) {
                SummaryCard(title: "Оплатить в этом месяце", value: thisMonthOpen,
                            color: TaskCategory.finance.color, icon: "calendar")
                SummaryCard(title: "Оплачено в этом месяце", value: paid,
                            color: .green, icon: "checkmark.circle.fill")
            }
            HStack(spacing: 10) {
                SummaryCard(title: "Всего к оплате", value: toPay,
                            color: .indigo, icon: "banknote")
                SummaryCard(title: "Просрочено", value: overdue,
                            color: overdue > 0 ? .red : .gray, icon: "exclamationmark.triangle.fill")
            }
        }
        .padding(.vertical, 4)
    }
}

private struct SummaryCard: View {
    let title: String
    let value: Double
    let color: Color
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(color)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(Fmt.money(value))
                .font(.system(.headline, design: .rounded).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? startOfDay(for: date)
    }
}

// MARK: - Управление подкатегориями

struct SubcategoryManager: View {
    let category: TaskCategory

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Subcategory.position) private var allSubs: [Subcategory]
    @State private var newName = ""
    @FocusState private var focused: Bool

    private var subs: [Subcategory] {
        allSubs.filter { $0.categoryRaw == category.rawValue }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Новая подкатегория", text: $newName)
                            .focused($focused)
                            .submitLabel(.done)
                            .onSubmit(add)
                        Button("Добавить", action: add)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } footer: {
                    Text("Например, для «\(category.title)»: \(category.defaultSubcategories.prefix(3).joined(separator: ", ")).")
                }

                Section("Подкатегории") {
                    if subs.isEmpty {
                        Text("Пока нет").foregroundStyle(.secondary)
                    }
                    ForEach(subs) { sub in
                        Text(sub.name)
                    }
                    .onDelete { offsets in
                        let current = subs
                        for index in offsets { context.delete(current[index]) }
                        try? context.save()
                    }
                    .onMove { from, to in
                        var current = subs
                        current.move(fromOffsets: from, toOffset: to)
                        for (index, sub) in current.enumerated() { sub.position = index }
                        try? context.save()
                    }
                }
            }
            .navigationTitle(category.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if !subs.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            let position = (subs.map { $0.position }.max() ?? -1) + 1
            context.insert(Subcategory(name: name, category: category, position: position))
            try? context.save()
        }
        newName = ""
        focused = true
    }
}
