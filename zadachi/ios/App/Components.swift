import SwiftData
import SwiftUI
import UIKit

// MARK: - Кружок-галочка

struct CheckCircle: View {
    let done: Bool
    let color: Color
    var size: CGFloat = 24

    var body: some View {
        ZStack {
            if done {
                Circle().fill(color)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle().strokeBorder(color, lineWidth: 2)
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
    }
}

// MARK: - Плитка категории на главном экране

struct CategoryTile: View {
    let category: TaskCategory
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: category.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(category.color, in: Circle())
                Spacer()
                Text("\(count)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }
            Text(category.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Строка задачи в списке

struct TaskRow: View {
    @Environment(\.modelContext) private var context
    let task: TaskItem
    var showCategory: Bool = true

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                withAnimation { TaskActions.toggleDone(task, context: context) }
            } label: {
                CheckCircle(done: task.isDone, color: task.category.color)
            }
            .buttonStyle(.borderless)
            .padding(.top, 1)

            NavigationLink(value: task) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if task.isImportant {
                            Image(systemName: "flag.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                        Text(task.title.isEmpty ? "Без названия" : task.title)
                            .strikethrough(task.isDone)
                            .foregroundStyle(task.isDone ? Color.secondary : Color.primary)
                            .lineLimit(2)
                    }
                    TaskMeta(task: task, showCategory: showCategory)
                }
            }
        }
        .padding(.vertical, 2)
        .swipeActions(edge: .leading) {
            Button {
                withAnimation { TaskActions.toggleDone(task, context: context) }
            } label: {
                Label(task.isDone ? "Вернуть" : "Готово",
                      systemImage: task.isDone ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(.green)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                withAnimation { TaskActions.delete(task, context: context) }
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }
}

struct TaskMeta: View {
    let task: TaskItem
    var showCategory: Bool = true

    var body: some View {
        HStack(spacing: 10) {
            if showCategory {
                HStack(spacing: 3) {
                    Image(systemName: task.category.icon).foregroundStyle(task.category.color)
                    Text(task.subcategory.isEmpty ? task.category.title : task.subcategory)
                }
            } else if !task.subcategory.isEmpty {
                Text(task.subcategory)
            }
            if let due = task.dueDate {
                HStack(spacing: 3) {
                    Image(systemName: task.isRepeating ? "arrow.triangle.2.circlepath" : "calendar")
                    Text(Fmt.due(due, hasTime: task.hasTime))
                    if task.remind && !task.isDone {
                        Image(systemName: "bell.fill")
                    }
                }
                .foregroundStyle(task.isOverdue ? Color.red : Color.secondary)
            }
            if !task.checklist.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: "checklist")
                    Text("\(task.checklistDoneCount)/\(task.checklist.count)")
                }
            }
            if !task.photos.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: "photo")
                    Text("\(task.photos.count)")
                }
            }
            if let amount = task.amount {
                Text(Fmt.money(amount))
                    .foregroundStyle(TaskCategory.finance.color)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

// MARK: - Кнопка «+»

struct AddButton: View {
    var color: Color = .indigo
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(color.gradient, in: Circle())
                .shadow(color: color.opacity(0.35), radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 20)
        .padding(.bottom, 8)
        .accessibilityLabel("Новая задача")
    }
}

// MARK: - Фишка-фильтр

struct Chip: View {
    let title: String
    let selected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .background(selected ? color : Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Камера

struct CameraPicker: UIViewControllerRepresentable {
    var onPick: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = ImageTools.normalized(image) {
                parent.onPick(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }

    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }
}

// MARK: - Просмотр фото на весь экран

struct PhotoViewerItem: Identifiable {
    let id = UUID()
    let index: Int
}

struct PhotoViewer: View {
    let photos: [TaskPhoto]
    var onDelete: (TaskPhoto) -> Void
    @State private var index: Int
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    init(photos: [TaskPhoto], startIndex: Int, onDelete: @escaping (TaskPhoto) -> Void) {
        self.photos = photos
        self.onDelete = onDelete
        _index = State(initialValue: startIndex)
    }

    private var currentImage: UIImage? {
        guard photos.indices.contains(index) else { return nil }
        return UIImage(data: photos[index].imageData)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            TabView(selection: $index) {
                ForEach(Array(photos.enumerated()), id: \.offset) { offset, photo in
                    Group {
                        if let image = UIImage(data: photo.imageData) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                        } else {
                            Image(systemName: "photo")
                                .font(.largeTitle)
                                .foregroundStyle(.gray)
                        }
                    }
                    .tag(offset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .automatic : .never))
            .ignoresSafeArea()

            HStack(spacing: 12) {
                ViewerButton(systemImage: "xmark") { dismiss() }
                Spacer()
                if let image = currentImage {
                    ShareLink(item: Image(uiImage: image),
                              preview: SharePreview("Фото задачи", image: Image(uiImage: image))) {
                        ViewerIcon(systemImage: "square.and.arrow.up")
                    }
                }
                ViewerButton(systemImage: "trash") { confirmDelete = true }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .confirmationDialog("Удалить фото?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if photos.indices.contains(index) {
                    let photo = photos[index]
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        onDelete(photo)
                    }
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }
}

private struct ViewerIcon: View {
    let systemImage: String
    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 42, height: 42)
            .background(Color.white.opacity(0.18), in: Circle())
    }
}

private struct ViewerButton: View {
    let systemImage: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { ViewerIcon(systemImage: systemImage) }
            .buttonStyle(.plain)
    }
}

// MARK: - Пустое состояние

struct EmptyHint: View {
    let systemImage: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 34))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}
