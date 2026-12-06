import PhotosUI
import SwiftData
import SwiftUI

struct CarEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var car: Car
    let isNew: Bool

    @State private var addDefaults = true
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var startMileage: Int?

    var body: some View {
        Form {
            photoSection

            Section("Основное") {
                TextField("Марка (например, Chevrolet)", text: $car.brand)
                    .textInputAutocapitalization(.words)
                TextField("Модель (например, Cobalt)", text: $car.modelName)
                    .textInputAutocapitalization(.words)
                IntField(title: "Год выпуска", value: yearBinding)
                HStack {
                    Text("Госномер")
                    Spacer(minLength: 12)
                    TextField("01 A 123 BC", text: $car.plate)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                HStack {
                    Text("Цвет")
                    Spacer(minLength: 12)
                    TextField("Белый", text: $car.color)
                        .multilineTextAlignment(.trailing)
                }
            }

            Section("Пробег") {
                if isNew {
                    IntField(title: "Текущий пробег", value: $startMileage, suffix: "км")
                } else {
                    HStack {
                        Text("Текущий пробег")
                        Spacer()
                        Text(Fmt.km(car.mileage)).foregroundStyle(.secondary)
                    }
                    Text("Пробег обновляется кнопкой «Обновить» на странице машины.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Технические данные") {
                labeled("VIN", text: $car.vin, placeholder: "17 знаков", caps: true)
                labeled("Номер двигателя", text: $car.engineNumber, placeholder: "", caps: true)
                labeled("Номер кузова", text: $car.bodyNumber, placeholder: "", caps: true)
                labeled("Двигатель", text: $car.engine, placeholder: "1.5 л, 106 л.с.", caps: false)
                labeled("Кузов", text: $car.bodyType, placeholder: "Седан", caps: false)
                Picker("Топливо", selection: $car.fuel) {
                    ForEach(FuelType.allCases) { Text($0.title).tag($0) }
                }
                Picker("Коробка передач", selection: $car.transmission) {
                    ForEach(Transmission.allCases) { Text($0.title).tag($0) }
                }
            }

            Section("Покупка и владелец") {
                labeled("Владелец", text: $car.owner, placeholder: "ФИО", caps: false)
                OptionalDateRow(title: "Дата покупки", date: $car.purchaseDate)
                NumberField(title: "Цена", value: $car.purchasePrice, suffix: "сум")
                IntField(title: "Пробег при покупке", value: $car.purchaseMileage, suffix: "км")
            }

            if isNew {
                Section {
                    Toggle("Добавить график замен", isOn: $addDefaults)
                } footer: {
                    Text("Масло, фильтры, свечи, колодки, ГРМ, антифриз и другое — с обычными интервалами. Их можно поменять под свою машину.")
                }
            }

            Section("Заметки") {
                TextField("Любая информация о машине", text: $car.notes, axis: .vertical)
                    .lineLimit(2...8)
            }
        }
        .navigationTitle(isNew ? "Новая машина" : "Данные машины")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(car)
                        try? context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .bold()
                        .disabled(car.brand.trimmingCharacters(in: .whitespaces).isEmpty &&
                                  car.modelName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(isNew)
        .onDisappear {
            if !isNew { try? context.save() }
        }
        .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self) { setPhoto(data) }
                pickerItem = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in setPhoto(data) }.ignoresSafeArea()
        }
    }

    private var photoSection: some View {
        Section {
            HStack {
                Spacer()
                VStack(spacing: 10) {
                    CarPhoto(car: car, size: 120)
                    Menu {
                        if CameraPicker.isAvailable {
                            Button { showCamera = true } label: { Label("Сфотографировать", systemImage: "camera") }
                        }
                        Button { showLibrary = true } label: { Label("Выбрать из галереи", systemImage: "photo.on.rectangle") }
                        if car.photoData != nil {
                            Button(role: .destructive) {
                                car.photoData = nil
                                car.photoThumb = nil
                            } label: { Label("Удалить фото", systemImage: "trash") }
                        }
                    } label: {
                        Text(car.photoData == nil ? "Добавить фото" : "Изменить фото")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                Spacer()
            }
            .padding(.vertical, 6)
        }
        .listRowBackground(Color.clear)
    }

    private var yearBinding: Binding<Int?> {
        Binding(get: { car.year }, set: { car.year = $0 })
    }

    private func labeled(_ title: String, text: Binding<String>, placeholder: String, caps: Bool) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(caps ? .characters : .sentences)
                .autocorrectionDisabled(caps)
        }
    }

    private func setPhoto(_ data: Data) {
        guard let jpg = ImageTools.normalized(data, maxSide: 1600) else { return }
        car.photoData = jpg
        car.photoThumb = ImageTools.normalized(jpg, maxSide: 240, quality: 0.75)
    }

    private func save() {
        if addDefaults && car.maintenance.isEmpty {
            MaintenanceDefaults.add(to: car, context: context)
        }
        if let km = startMileage, km > 0 {
            CarActions.recordMileage(car, km: km, date: Date(), context: context, note: "Начальный пробег")
        }
        try? context.save()
        Reminders.refresh(context)
        dismiss()
    }
}
