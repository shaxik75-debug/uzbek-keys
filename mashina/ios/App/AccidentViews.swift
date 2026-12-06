import SwiftData
import SwiftUI

struct AccidentsView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var newAccident: Accident?

    var body: some View {
        List {
            if car.accidents.isEmpty {
                Section {
                    EmptyHint(systemImage: "car.2",
                              title: "ДТП не было",
                              subtitle: "Если случится — запишите здесь: фото, место, данные второго водителя, протокол, ремонт.")
                }
            } else {
                Section {
                    ForEach(car.sortedAccidents) { acc in
                        NavigationLink {
                            AccidentEditView(accident: acc, car: car, isNew: false)
                        } label: {
                            AccidentRow(accident: acc)
                        }
                    }
                }
                let total = car.accidents.reduce(0.0) { $0 + ($1.repairCost ?? 0) }
                if total > 0 {
                    Section {
                        InfoRow(title: "Ремонт после ДТП, всего", value: Fmt.money(total))
                    }
                }
            }
            Section {
                Button { add() } label: { Label("Записать ДТП", systemImage: "plus.circle.fill") }
            }
        }
        .navigationTitle("ДТП")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { add() } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $newAccident) { acc in
            NavigationStack { AccidentEditView(accident: acc, car: car, isNew: true) }
        }
    }

    private func add() {
        let acc = Accident()
        acc.mileage = car.mileage > 0 ? car.mileage : nil
        context.insert(acc)
        acc.car = car
        newAccident = acc
    }
}

struct AccidentRow: View {
    let accident: Accident

    var body: some View {
        HStack(spacing: 12) {
            if let first = accident.sortedPhotos.first, let image = UIImage(data: first.thumbData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                IconBadge(icon: "exclamationmark.triangle.fill", color: .red, size: 52)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(Fmt.date(accident.date)).font(.body.weight(.medium))
                if !accident.place.isEmpty {
                    Text(accident.place).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                HStack(spacing: 8) {
                    Text(accident.fault.title)
                    if !accident.photos.isEmpty {
                        Label("\(accident.photos.count)", systemImage: "photo")
                    }
                    Text(accident.isRepaired ? "отремонтировано" : "не отремонтировано")
                        .foregroundStyle(accident.isRepaired ? Color.green : Color.orange)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

struct AccidentEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var accident: Accident
    let car: Car
    let isNew: Bool
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section("Когда и где") {
                DatePicker("Дата и время", selection: $accident.date)
                TextField("Место (адрес, перекрёсток)", text: $accident.place, axis: .vertical)
                IntField(title: "Пробег", value: $accident.mileage, suffix: "км")
            }

            AttachmentsSection(title: "Фото ДТП", files: accident.sortedPhotos, baseName: "ДТП",
                               footer: "Снимите машины целиком, повреждения крупно, номера, место и схему. Сюда же — фото протокола.",
                               onAdd: { file in
                                   context.insert(file)
                                   file.accident = accident
                               },
                               onDelete: { file in
                                   accident.photos.removeAll { $0.id == file.id }
                                   context.delete(file)
                               })

            Section("Что случилось") {
                TextField("Как произошло ДТП", text: $accident.details, axis: .vertical)
                    .lineLimit(3...10)
                TextField("Повреждения", text: $accident.damage, axis: .vertical)
                    .lineLimit(2...8)
                Picker("Виновник", selection: $accident.fault) {
                    ForEach(Fault.allCases) { Text($0.title).tag($0) }
                }
                field("Номер протокола", $accident.protocolNumber, caps: true)
            }

            Section("Второй участник") {
                field("Водитель", $accident.otherDriver, caps: false)
                HStack {
                    Text("Телефон")
                    Spacer(minLength: 12)
                    TextField("+998", text: $accident.otherPhone)
                        .keyboardType(.phonePad)
                        .multilineTextAlignment(.trailing)
                }
                field("Машина", $accident.otherCar, caps: false)
                field("Госномер", $accident.otherPlate, caps: true)
                field("Страховая", $accident.otherInsurance, caps: false)
            }

            Section("Ремонт и выплаты") {
                Toggle("Отремонтировано", isOn: $accident.isRepaired)
                NumberField(title: "Стоимость ремонта", value: $accident.repairCost, suffix: "сум")
                NumberField(title: "Выплата страховой", value: $accident.insurancePaid, suffix: "сум")
            }

            Section("Заметки") {
                TextField("Свидетели, ГАИ, контакты…", text: $accident.notes, axis: .vertical)
                    .lineLimit(2...8)
            }

            if !isNew {
                Section {
                    Button("Удалить запись о ДТП", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle(isNew ? "Новое ДТП" : "ДТП " + Fmt.short(accident.date))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(accident)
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
        .confirmationDialog("Удалить запись о ДТП вместе с фото?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                CarActions.deleteLater(accident, context: context)
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func finish() {
        CarActions.recordMileage(car, km: accident.mileage, date: accident.date, context: context, note: "ДТП")
        try? context.save()
    }

    private func field(_ title: String, _ text: Binding<String>, caps: Bool) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField("", text: text)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(caps ? .characters : .words)
                .autocorrectionDisabled(caps)
        }
    }
}
