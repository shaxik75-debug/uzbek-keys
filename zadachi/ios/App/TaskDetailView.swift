import PhotosUI
import SwiftData
import SwiftUI

struct TaskDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var task: TaskItem

    @State private var newItem = ""
    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var viewer: PhotoViewerItem?
    @State private var loadingPhotos = false
    @FocusState private var itemFocused: Bool

    private var color: Color { task.category.color }

    var body: some View {
        List {
            headerSection

            if !task.notes.isEmpty {
                Section("Подробности") {
                    Text(task.notes)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            checklistSection
            photosSection

            Section {
                Button {
                    withAnimation { TaskActions.toggleDone(task, context: context) }
                } label: {
                    Label(doneButtonTitle, systemImage: task.isDone ? "arrow.uturn.backward.circle" : "checkmark.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .tint(task.isDone ? Color.indigo : color)

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Удалить задачу", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(task.category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Изменить") { showEdit = true }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") { itemFocused = false }
            }
        }
        .sheet(isPresented: $showEdit) {
            TaskEditView(task: task)
        }
        .fullScreenCover(item: $viewer) { item in
            PhotoViewer(photos: task.sortedPhotos, startIndex: item.index) { photo in
                context.delete(photo)
                try? context.save()
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                addPhoto(data)
            }
            .ignoresSafeArea()
        }
        .confirmationDialog("Удалить задачу?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                let target = task
                let ctx = context
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    TaskActions.delete(target, context: ctx)
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Вместе с задачей удалятся её список и фото.")
        }
        .onChange(of: pickerItems) {
            Task { await loadPicked() }
        }
    }

    private var doneButtonTitle: String {
        if task.isDone { return "Вернуть в работу" }
        if task.isRepeating { return "Выполнено (перенести на следующий раз)" }
        return "Отметить выполненной"
    }

    // MARK: Шапка

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Label(task.category.title, systemImage: task.category.icon)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(.white)
                        .background(color, in: Capsule())
                    if !task.subcategory.isEmpty {
                        Text(task.subcategory)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .foregroundStyle(color)
                            .background(color.opacity(0.14), in: Capsule())
                    }
                    Spacer()
                    if task.isImportant {
                        Image(systemName: "flag.fill").foregroundStyle(.orange)
                    }
                }

                Text(task.title)
                    .font(.title2.weight(.bold))
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? Color.secondary : Color.primary)

                if let amount = task.amount {
                    Text(Fmt.money(amount))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(TaskCategory.finance.color)
                }

                VStack(alignment: .leading, spacing: 6) {
                    if let due = task.dueDate {
                        Label(Fmt.due(due, hasTime: task.hasTime), systemImage: "calendar")
                            .foregroundStyle(task.isOverdue ? Color.red : Color.secondary)
                    } else {
                        Label("Без срока", systemImage: "calendar")
                            .foregroundStyle(.secondary)
                    }
                    if task.remind && task.dueDate != nil {
                        Label(task.hasTime ? "Напоминание включено" : "Напоминание в 9:00", systemImage: "bell.fill")
                            .foregroundStyle(.secondary)
                    }
                    if task.isRepeating {
                        Label(task.repeatRule.title, systemImage: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.secondary)
                    }
                    if task.isDone, let at = task.completedAt {
                        Label("Выполнено: " + Fmt.due(at, hasTime: true), systemImage: "checkmark.circle")
                            .foregroundStyle(.green)
                    }
                }
                .font(.subheadline)
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: Список

    private var checklistSection: some View {
        Section {
            if !task.checklist.isEmpty {
                ProgressView(value: Double(task.checklistDoneCount), total: Double(max(task.checklist.count, 1)))
                    .tint(color)
                    .padding(.vertical, 4)
            }
            ForEach(task.sortedChecklist) { item in
                ChecklistRow(item: item, color: color)
            }
            .onDelete { offsets in
                let items = task.sortedChecklist
                for index in offsets { context.delete(items[index]) }
                try? context.save()
            }
            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(color)
                TextField("Добавить пункт", text: $newItem)
                    .focused($itemFocused)
                    .submitLabel(.next)
                    .onSubmit(addItem)
            }
        } header: {
            HStack {
                Text("Список")
                Spacer()
                if !task.checklist.isEmpty {
                    Text("\(task.checklistDoneCount) из \(task.checklist.count)")
                }
            }
        } footer: {
            if task.checklist.isEmpty {
                Text("Например, список продуктов. Купленное отмечайте галочкой.")
            }
        }
    }

    private func addItem() {
        let text = newItem.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let position = (task.checklist.map { $0.position }.max() ?? -1) + 1
        task.checklist.append(ChecklistItem(text: text, position: position))
        try? context.save()
        newItem = ""
        itemFocused = true
    }

    // MARK: Фото

    private var photosSection: some View {
        Section {
            if !task.photos.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(Array(task.sortedPhotos.enumerated()), id: \.element.id) { index, photo in
                        Button {
                            viewer = PhotoViewerItem(index: index)
                        } label: {
                            PhotoThumb(data: photo.thumbData)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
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
        } header: {
            HStack {
                Text("Фото")
                Spacer()
                if !task.photos.isEmpty { Text("\(task.photos.count)") }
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
                addPhoto(jpeg)
            }
        }
        loadingPhotos = false
        pickerItems = []
    }

    private func addPhoto(_ jpeg: Data) {
        task.photos.append(TaskPhoto(imageData: jpeg, thumbData: ImageTools.thumbnail(jpeg)))
        try? context.save()
    }
}

// MARK: - Пункт списка

struct ChecklistRow: View {
    @Bindable var item: ChecklistItem
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation { item.isDone.toggle() }
            } label: {
                CheckCircle(done: item.isDone, color: color, size: 22)
            }
            .buttonStyle(.borderless)

            TextField("Пункт", text: $item.text, axis: .vertical)
                .strikethrough(item.isDone)
                .foregroundStyle(item.isDone ? Color.secondary : Color.primary)
        }
    }
}

// MARK: - Миниатюра

struct PhotoThumb: View {
    let data: Data

    var body: some View {
        Color(uiColor: .tertiarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
