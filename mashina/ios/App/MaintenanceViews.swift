import SwiftData
import SwiftUI

// MARK: - График замен

struct MaintenanceView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var editItem: MaintenanceItem?
    @State private var newItem: MaintenanceItem?
    @State private var newService: ServiceRecord?
    @State private var showMileage = false

    private var items: [MaintenanceItem] {
        car.maintenance.sorted { a, b in
            let ua = a.urgency(current: car.mileage), ub = b.urgency(current: car.mileage)
            if ua != ub { return ua < ub }
            return a.position < b.position
        }
    }

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Текущий пробег").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.km(car.mileage)).font(.title3.weight(.bold))
                    }
                    Spacer()
                    Button("Обновить") { showMileage = true }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
            }

            if car.maintenance.isEmpty {
                Section {
                    EmptyHint(systemImage: "wrench.and.screwdriver",
                              title: "График замен пуст",
                              subtitle: "Добавьте стандартный список или свои пункты.")
                    Button("Добавить стандартный список") {
                        MaintenanceDefaults.add(to: car, context: context)
                        try? context.save()
                    }
                }
            } else {
                Section {
                    ForEach(items) { item in
                        MaintenanceRow(item: item, car: car)
                            .contentShape(Rectangle())
                            .onTapGesture { editItem = item }
                            .swipeActions(edge: .leading) {
                                Button { markDone(item) } label: {
                                    Label("Заменил", systemImage: "checkmark")
                                }
                                .tint(.green)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    context.delete(item)
                                    try? context.save()
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                    }
                } footer: {
                    Text("Нажмите на пункт, чтобы указать интервал и последнюю замену. Свайп вправо — «Заменил»: откроется запись в истории обслуживания.")
                }
            }

            Section {
                Button { addItem() } label: { Label("Добавить пункт", systemImage: "plus.circle.fill") }
                Button { addService() } label: { Label("Записать ТО / замену", systemImage: "wrench.adjustable.fill") }
            }
        }
        .navigationTitle("ТО и замены")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { addService() } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editItem) { item in
            NavigationStack { MaintenanceItemEditView(item: item, car: car, isNew: false) }
        }
        .sheet(item: $newItem) { item in
            NavigationStack { MaintenanceItemEditView(item: item, car: car, isNew: true) }
        }
        .sheet(item: $newService) { record in
            NavigationStack { ServiceRecordEditView(record: record, car: car, isNew: true) }
        }
        .sheet(isPresented: $showMileage) {
            NavigationStack { MileageEntrySheet(car: car) }
                .presentationDetents([.medium])
        }
    }

    private func addItem() {
        let pos = (car.maintenance.map(\.position).max() ?? -1) + 1
        let item = MaintenanceItem(name: "", intervalKm: nil, intervalMonths: nil, position: pos)
        context.insert(item)
        item.car = car
        newItem = item
    }

    private func addService() {
        let record = ServiceRecord(kind: .maintenance)
        record.mileage = car.mileage > 0 ? car.mileage : nil
        context.insert(record)
        record.car = car
        newService = record
    }

    private func markDone(_ item: MaintenanceItem) {
        let record = ServiceRecord(kind: .replacement)
        record.mileage = car.mileage > 0 ? car.mileage : nil
        record.doneItems = [item.name]
        context.insert(record)
        record.car = car
        newService = record
    }
}

struct MaintenanceRow: View {
    let item: MaintenanceItem
    let car: Car

    var body: some View {
        let urgency = item.urgency(current: car.mileage)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                UrgencyDot(urgency: urgency)
                Text(item.name.isEmpty ? "Без названия" : item.name).font(.body.weight(.medium))
                Spacer()
                if item.remind && item.intervalMonths != nil {
                    Image(systemName: "bell.fill").font(.caption2).foregroundStyle(.tertiary)
                }
            }
            if urgency != .unknown {
                ProgressView(value: item.progress(current: car.mileage))
                    .tint(urgency.color)
            }
            Text(item.dueText(car: car))
                .font(.caption)
                .foregroundStyle(urgency == .overdue ? Color.red : Color.secondary)
            if !item.intervalText.isEmpty {
                Text(item.intervalText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 3)
    }
}

struct MaintenanceItemEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: MaintenanceItem
    let car: Car
    let isNew: Bool

    var body: some View {
        Form {
            Section {
                TextField("Что меняем (например, Моторное масло)", text: $item.name)
            }
            Section {
                IntField(title: "Каждые", value: $item.intervalKm, suffix: "км")
                IntField(title: "или каждые", value: $item.intervalMonths, suffix: "мес.")
            } header: {
                Text("Интервал")
            } footer: {
                Text("Что наступит раньше — пробег или время.")
            }
            Section {
                IntField(title: "Пробег", value: $item.lastKm, suffix: "км")
                OptionalDateRow(title: "Дата", date: $item.lastDate)
                Button("Сегодня, текущий пробег") {
                    item.lastDate = Calendar.current.startOfDay(for: Date())
                    item.lastKm = car.mileage > 0 ? car.mileage : item.lastKm
                }
            } header: {
                Text("Последняя замена")
            }
            if let nextKm = item.nextKm {
                Section("Следующая замена") {
                    InfoRow(title: "На пробеге", value: Fmt.km(nextKm))
                    if let next = item.nextDate { InfoRow(title: "Не позже", value: Fmt.date(next)) }
                }
            } else if let next = item.nextDate {
                Section("Следующая замена") {
                    InfoRow(title: "Не позже", value: Fmt.date(next))
                }
            }
            if item.intervalMonths != nil {
                Section {
                    Toggle("Напомнить по дате", isOn: $item.remind)
                }
            }
        }
        .navigationTitle(isNew ? "Новый пункт" : item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(item)
                        try? context.save()
                        dismiss()
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(isNew ? "Сохранить" : "Готово") {
                    try? context.save()
                    Reminders.refresh(context)
                    dismiss()
                }
                .bold()
                .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .interactiveDismissDisabled(isNew)
        .onDisappear { try? context.save() }
    }
}

// MARK: - История обслуживания

struct ServiceHistoryView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var newRecord: ServiceRecord?

    private struct YearGroup: Identifiable {
        let year: Int
        let records: [ServiceRecord]
        var id: Int { year }
    }

    private var groups: [YearGroup] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: car.sortedServices) { cal.component(.year, from: $0.date) }
        return dict.keys.sorted(by: >).map { YearGroup(year: $0, records: dict[$0] ?? []) }
    }

    var body: some View {
        List {
            if car.services.isEmpty {
                Section {
                    EmptyHint(systemImage: "clock.arrow.circlepath",
                              title: "Записей пока нет",
                              subtitle: "Записывайте ТО, замены и ремонт: что поменяли, на каком пробеге, где и за сколько.")
                }
            } else {
                let total = car.services.reduce(0.0) { $0 + ($1.cost ?? 0) }
                if total > 0 {
                    Section {
                        InfoRow(title: "Потрачено на обслуживание", value: Fmt.money(total))
                    }
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.records) { record in
                            NavigationLink {
                                ServiceRecordEditView(record: record, car: car, isNew: false)
                            } label: {
                                ServiceRow(record: record)
                            }
                        }
                    } header: {
                        HStack {
                            Text(String(group.year))
                            Spacer()
                            let sum = group.records.reduce(0.0) { $0 + ($1.cost ?? 0) }
                            if sum > 0 { Text(Fmt.money(sum)) }
                        }
                    }
                }
            }
            Section {
                Button { add() } label: { Label("Новая запись", systemImage: "plus.circle.fill") }
            }
        }
        .navigationTitle("Обслуживание")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { add() } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $newRecord) { record in
            NavigationStack { ServiceRecordEditView(record: record, car: car, isNew: true) }
        }
    }

    private func add() {
        let record = ServiceRecord(kind: .maintenance)
        record.mileage = car.mileage > 0 ? car.mileage : nil
        context.insert(record)
        record.car = car
        newRecord = record
    }
}

struct ServiceRow: View {
    let record: ServiceRecord

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: record.kind.icon, color: record.kind.color, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(record.displayTitle).font(.body.weight(.medium)).lineLimit(1)
                HStack(spacing: 6) {
                    Text(Fmt.short(record.date))
                    if let km = record.mileage { Text("· " + Fmt.km(km)) }
                    if !record.files.isEmpty { Label("\(record.files.count)", systemImage: "paperclip") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if record.doneItems.count > 1 {
                    Text(record.doneItems.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 4)
            if let cost = record.cost {
                Text(Fmt.money(cost))
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(.vertical, 2)
    }
}

struct ServiceRecordEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var record: ServiceRecord
    let car: Car
    let isNew: Bool
    @State private var confirmDelete = false

    private var items: [MaintenanceItem] { car.maintenance.sorted { $0.position < $1.position } }

    var body: some View {
        Form {
            Section {
                Picker("Вид", selection: $record.kind) {
                    ForEach(ServiceKind.allCases) { Text($0.title).tag($0) }
                }
                TextField("Название (например, ТО-2)", text: $record.title)
                DatePicker("Дата", selection: $record.date, displayedComponents: .date)
                IntField(title: "Пробег", value: $record.mileage, suffix: "км")
            }

            if !items.isEmpty {
                Section {
                    ForEach(items) { item in
                        Toggle(item.name, isOn: doneBinding(item.name))
                    }
                } header: {
                    Text("Что заменили")
                } footer: {
                    Text("Отмеченные пункты обновят график замен: следующая замена посчитается от этой даты и пробега.")
                }
            }

            Section("Подробно") {
                TextField("Запчасти, работы, марка масла…", text: $record.work, axis: .vertical)
                    .lineLimit(3...10)
            }

            Section {
                HStack {
                    Text("Где")
                    Spacer(minLength: 12)
                    TextField("Сервис, мастер", text: $record.place)
                        .multilineTextAlignment(.trailing)
                }
                NumberField(title: "Стоимость", value: $record.cost, suffix: "сум")
                TextField("Заметки", text: $record.notes, axis: .vertical)
                    .lineLimit(1...6)
            }

            AttachmentsSection(title: "Чеки и фото", files: record.sortedFiles, baseName: "Чек",
                               onAdd: { file in
                                   context.insert(file)
                                   file.service = record
                               },
                               onDelete: { file in
                                   record.files.removeAll { $0.id == file.id }
                                   context.delete(file)
                               })

            if !isNew {
                Section {
                    Button("Удалить запись", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle(isNew ? "Новая запись" : record.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(record)
                        try? context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        finish()
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .interactiveDismissDisabled(isNew)
        .onDisappear {
            if !isNew { finish() }
        }
        .confirmationDialog("Удалить запись вместе с фото?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                CarActions.deleteLater(record, context: context)
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func doneBinding(_ name: String) -> Binding<Bool> {
        Binding(
            get: { record.doneItems.contains(name) },
            set: { on in
                if on {
                    if !record.doneItems.contains(name) { record.doneItems.append(name) }
                } else {
                    record.doneItems.removeAll { $0 == name }
                }
            }
        )
    }

    private func finish() {
        CarActions.apply(record, car: car, context: context)
        try? context.save()
        Reminders.refresh(context)
    }
}
