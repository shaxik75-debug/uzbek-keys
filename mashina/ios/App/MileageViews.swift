import SwiftData
import SwiftUI

struct MileageView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var showAdd = false

    var body: some View {
        let entries = car.sortedMileage
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Текущий пробег").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.km(car.mileage)).font(.system(size: 34, weight: .bold, design: .rounded))
                    if let perDay = car.kmPerDay {
                        Text("В среднем " + Fmt.km(Int((perDay * 30.4).rounded())) + " в месяц, " +
                             Fmt.km(Int((perDay * 365).rounded())) + " в год")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                Button { showAdd = true } label: {
                    Label("Записать пробег", systemImage: "plus.circle.fill")
                }
            }

            if entries.isEmpty {
                Section {
                    EmptyHint(systemImage: "road.lanes", title: "Записей пока нет",
                              subtitle: "Записывайте пробег хотя бы раз в месяц — приложение посчитает, когда подойдёт следующая замена.")
                }
            } else {
                Section("История") {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Fmt.km(entry.km)).font(.body.weight(.medium))
                                Text(Fmt.date(entry.date) + (entry.note.isEmpty ? "" : " · " + entry.note))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if index + 1 < entries.count {
                                let diff = entry.km - entries[index + 1].km
                                if diff > 0 {
                                    Text("+" + Fmt.km(diff))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { delete(entry) } label: {
                                Label("Удалить", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Пробег")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack { MileageEntrySheet(car: car) }
                .presentationDetents([.medium])
        }
    }

    private func delete(_ entry: MileageEntry) {
        car.mileageEntries.removeAll { $0.id == entry.id }
        context.delete(entry)
        CarActions.recalcMileage(car)
        try? context.save()
    }
}

struct MileageEntrySheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let car: Car
    @State private var km: Int?
    @State private var date = Date()

    var body: some View {
        Form {
            Section {
                IntField(title: "Пробег", value: $km, suffix: "км")
                DatePicker("Дата", selection: $date, in: ...Date(), displayedComponents: .date)
            } footer: {
                if let km, km < car.mileage {
                    Text("Меньше текущего (" + Fmt.km(car.mileage) + "). Запись попадёт в историю, текущий пробег не изменится.")
                        .foregroundStyle(.orange)
                } else {
                    Text("Сейчас: " + Fmt.km(car.mileage))
                }
            }
        }
        .navigationTitle("Пробег")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") {
                    CarActions.recordMileage(car, km: km, date: date, context: context)
                    try? context.save()
                    dismiss()
                }
                .bold()
                .disabled((km ?? 0) <= 0)
            }
        }
    }
}
