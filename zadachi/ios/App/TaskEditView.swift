import PhotosUI
import SwiftData
import SwiftUI

struct DraftPhoto: Identifiable {
    let id = UUID()
    let data: Data
    let thumb: UIImage?
}

struct TaskDraft {
    var title = ""
    var notes = ""
    var category: TaskCategory = .home
    var subcategory = ""
    var hasDate = false
    var date = TaskDraft.defaultDate()
    var hasTime = false
    var remind = false
    var repeatRule: RepeatRule = .none
    var isImportant = false
    var amountText = ""
    var checklist: [String] = []
    var photos: [DraftPhoto] = []

    init(category: TaskCategory, subcategory: String) {
        self.category = category
        self.subcategory = subcategory
    }

    init(task: TaskItem) {
        title = task.title
        notes = task.notes
        category = task.category
        subcategory = task.subcategory
        if let due = task.dueDate {
            hasDate = true
            date = task.hasTime ? due : (Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: due) ?? due)
        }
        hasTime = task.hasTime
        remind = task.remind
        repeatRule = task.repeatRule
        isImportant = task.isImportant
        amountText = Fmt.moneyInput(task.amount)
    }

    static func defaultDate() -> Date {
        let cal = Calendar.current
        let now = Date()
        let evening = cal.date(bySettingHour: 18, minute: 0, second: 0, of: now) ?? now
        if evening > now { return evening }
        let nextHour = cal.date(byAdding: .hour, value: 1, to: now) ?? now
        return cal.date(bySetting: .minute, value: 0, of: nextHour) ?? nextHour
    }
}

struct TaskEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Subcategory.position) private var allSubs: [Subcategory]

    private let task: TaskItem?
    @State private var draft: TaskDraft
    @State private var newItem = ""
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var showNewSub = false
    @State private var newSubName = ""
    @State private var loadingPhotos = false
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case title, notes, item, amount
    }

    init(task: TaskItem) {
        self.task = task
        _draft = State(initialValue: TaskDraft(task: task))
    }

    init(category: TaskCategory = .home, subcategory: String = "") {
        self.task = nil
        _draft = State(initialValue: TaskDraft(category: category, subcategory: subcategory))
    }

    private var isNew: Bool { task == nil }

    private var subs: [Subcategory] {
        allSubs.filter { $0.categoryRaw == draft.category.rawValue }
    }

    private var canSave: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название задачи", text: $draft.title, axis: .vertical)
                        .font(.headline)
                        .focused($focus, equals: .title)
                    TextField("Подробно: что и как сделать", text: $draft.notes, axis: .vertical)
                        .lineLimit(3...12)
                        .focused($focus, equals: .notes)
                }

                categorySection

                if draft.category == .finance {
                    Section("Сумма") {
                        HStack {
                            TextField("0", text: $draft.amountText)
                                .keyboardType(.decimalPad)
                                .focused($focus, equals: .amount)
                                .font(.system(.title3, design: .rounded).weight(.semibold))
                            Text("сум").foregroundStyle(.secondary)
                        }
                    }
                }

                dateSection

                Section {
                    Toggle(isOn: $draft.isImportant) {
                        Label("Важная", systemImage: "flag.fill")
                    }
                    .tint(.orange)
                }

                if isNew {
                    checklistSection
                    photosSection
                } else {
                    Section {
                        Text("Список и фото добавляются прямо в карточке задачи.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(isNew ? "Новая задача" : "Изменить задачу")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") { focus = nil }
                }
            }
            .onChange(of: draft.category) {
                if !subs.contains(where: { $0.name == draft.subcategory }) {
                    draft.subcategory = ""
                }
            }
            .onChange(of: pickerItems) {
                Task { await loadPicked() }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { data in
                    draft.photos.append(DraftPhoto(data: data, thumb: UIImage(data: ImageTools.thumbnail(data))))
                }
                .ignoresSafeArea()
            }
            .alert("Новая подкатегория", isPresented: $showNewSub) {
                TextField("Название", text: $newSubName)
                Button("Добавить") { addSubcategory() }
                Button("Отмена", role: .cancel) { newSubName = "" }
            } message: {
                Text("Будет добавлена в «\(draft.category.title)».")
            }
            .onAppear {
                if isNew { focus = .title }
            }
        }
    }

    // MARK: Категория

    private var categorySection: some View {
        Section("Категория") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(TaskCategory.allCases) { category in
                        let selected = draft.category == category
                        Button {
                            withAnimation { draft.category = category }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: category.icon)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(selected ? Color.white : category.color)
                                    .frame(width: 46, height: 46)
                                    .background(selected ? category.color : category.color.opacity(0.14), in: Circle())
                                Text(category.title)
                                    .font(.caption2.weight(selected ? .bold : .regular))
                                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                            }
                            .frame(minWidth: 58)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }

            Picker("Подкатегория", selection: $draft.subcategory) {
                Text("Без подкатегории").tag("")
                ForEach(subs) { sub in
                    Text(sub.name).tag(sub.name)
                }
                if !draft.subcategory.isEmpty && !subs.contains(where: { $0.name == draft.subcategory }) {
                    Text(draft.subcategory).tag(draft.subcategory)
                }
            }

            Button {
                newSubName = ""
                showNewSub = true
            } label: {
                Label("Новая подкатегория", systemImage: "plus")
            }
        }
    }

    // MARK: Срок

    private var dateSection: some View {
        Section {
            Toggle(isOn: $draft.hasDate.animation()) {
                Label("Дата", systemImage: "calendar")
            }
            if draft.hasDate {
                DatePicker("Дата", selection: $draft.date, displayedComponents: .date)
                Toggle(isOn: $draft.hasTime.animation()) {
                    Label("Время", systemImage: "clock")
                }
                if draft.hasTime {
                    DatePicker("Время", selection: $draft.date, displayedComponents: .hourAndMinute)
                }
                Toggle(isOn: $draft.remind) {
                    Label("Напомнить", systemImage: "bell.fill")
                }
                Picker(selection: $draft.repeatRule) {
                    ForEach(RepeatRule.allCases) { rule in
                        Text(rule.title).tag(rule)
                    }
                } label: {
                    Label("Повтор", systemImage: "arrow.triangle.2.circlepath")
                }
            }
        } header: {
            Text("Срок и напоминание")
        } footer: {
            if draft.hasDate && draft.remind && !draft.hasTime {
                Text("Время не выбрано — напомню в 9:00.")
            }
        }
    }

    // MARK: Список

    private var checklistSection: some View {
        Section {
            ForEach(Array(draft.checklist.enumerated()), id: \.offset) { _, text in
                HStack(spacing: 12) {
                    Image(systemName: "circle")
                        .foregroundStyle(draft.category.color)
                    Text(text)
                }
            }
            .onDelete { draft.checklist.remove(atOffsets: $0) }

            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(draft.category.color)
                TextField("Добавить пункт", text: $newItem)
                    .focused($focus, equals: .item)
                    .submitLabel(.next)
                    .onSubmit(addItem)
            }
        } header: {
            Text("Список")
        } footer: {
            Text("Например, продукты: молоко, хлеб, яйца. После каждого пункта нажмите «Далее».")
        }
    }

    private func addItem() {
        let text = newItem.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft.checklist.append(text)
        newItem = ""
        focus = .item
    }

    // MARK: Фото

    private var photosSection: some View {
        Section("Фото") {
            if !draft.photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(draft.photos) { photo in
                            ZStack(alignment: .topTrailing) {
                                Group {
                                    if let thumb = photo.thumb {
                                        Image(uiImage: thumb).resizable().scaledToFill()
                                    } else {
                                        Color.gray.opacity(0.2)
                                    }
                                }
                                .frame(width: 84, height: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                Button {
                                    draft.photos.removeAll { $0.id == photo.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(Color.white, Color.black.opacity(0.55))
                                }
                                .buttonStyle(.plain)
                                .padding(4)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            if loadingPhotos {
                HStack {
                    ProgressView()
                    Text("Загружаю фото…").foregroundStyle(.secondary)
                }
            }
            PhotosPicker(selection: $pickerItems, maxSelectionCount: 10, matching: .images) {
                Label("Добавить из галереи", systemImage: "photo.on.rectangle.angled")
            }
            if CameraPicker.isAvailable {
                Button {
                    showCamera = true
                } label: {
                    Label("Сфотографировать", systemImage: "camera")
                }
            }
        }
    }

    private func loadPicked() async {
        let items = pickerItems
        guard !items.isEmpty else { return }
        loadingPhotos = true
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let jpeg = ImageTools.normalized(data) {
                draft.photos.append(DraftPhoto(data: jpeg, thumb: UIImage(data: ImageTools.thumbnail(jpeg))))
            }
        }
        loadingPhotos = false
        pickerItems = []
    }

    // MARK: Подкатегория

    private func addSubcategory() {
        let name = newSubName.trimmingCharacters(in: .whitespacesAndNewlines)
        newSubName = ""
        guard !name.isEmpty else { return }
        if let existing = subs.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            draft.subcategory = existing.name
            return
        }
        let position = (subs.map { $0.position }.max() ?? -1) + 1
        context.insert(Subcategory(name: name, category: draft.category, position: position))
        try? context.save()
        draft.subcategory = name
    }

    // MARK: Сохранение

    private func save() {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        addItem()

        let target: TaskItem
        if let task {
            target = task
        } else {
            target = TaskItem(title: title, category: draft.category)
            context.insert(target)
        }

        target.title = title
        target.notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        target.category = draft.category
        target.subcategory = draft.subcategory
        target.isImportant = draft.isImportant

        if draft.hasDate {
            target.dueDate = draft.hasTime ? draft.date : Calendar.current.startOfDay(for: draft.date)
            target.hasTime = draft.hasTime
            target.remind = draft.remind
            target.repeatRule = draft.repeatRule
        } else {
            target.dueDate = nil
            target.hasTime = false
            target.remind = false
            target.repeatRule = .none
        }

        target.amount = draft.category == .finance ? Fmt.parseMoney(draft.amountText) : nil

        if isNew {
            for (index, text) in draft.checklist.enumerated() {
                target.checklist.append(ChecklistItem(text: text, position: index))
            }
            for photo in draft.photos {
                target.photos.append(TaskPhoto(imageData: photo.data, thumbData: ImageTools.thumbnail(photo.data)))
            }
        }

        try? context.save()

        if target.remind {
            Task {
                _ = await Reminders.requestAuthorization()
                Reminders.schedule(target)
            }
        } else {
            Reminders.cancel(target)
        }

        dismiss()
    }
}
