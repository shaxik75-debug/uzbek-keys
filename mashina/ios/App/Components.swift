import PhotosUI
import QuickLook
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import VisionKit

// MARK: - Значок раздела

struct IconBadge: View {
    let icon: String
    let color: Color
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
    }
}

struct MenuRow: View {
    let icon: String
    let color: Color
    let title: String
    var detail: String = ""
    var detailColor: Color = .secondary

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: icon, color: color)
            Text(title)
            Spacer(minLength: 8)
            if !detail.isEmpty {
                Text(detail)
                    .foregroundStyle(detailColor)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Госномер

struct PlateView: View {
    let plate: String
    var body: some View {
        Text(plate.uppercased())
            .font(.system(.subheadline, design: .monospaced).weight(.bold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.7), lineWidth: 1.2))
            .foregroundStyle(.primary)
    }
}

// MARK: - Фото машины

struct CarPhoto: View {
    let car: Car
    var size: CGFloat = 60

    var body: some View {
        Group {
            if let data = car.photoThumb ?? car.photoData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.65)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "car.fill")
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }
}

// MARK: - Строки «название — значение»

struct InfoRow: View {
    let title: String
    let value: String
    var valueColor: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value)
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

// MARK: - Поля ввода чисел

/// Число с пробелами между разрядами (сумы, километры) или с запятой (ставка).
struct NumberField: View {
    let title: String
    @Binding var value: Double?
    var suffix: String = ""
    var decimals: Bool = false
    var placeholder: String = "0"

    @State private var text = ""
    @State private var loaded = false

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField(placeholder, text: $text)
                .keyboardType(decimals ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .onChange(of: text) { _, newText in
                    let v = Fmt.parseNumber(newText)
                    value = v
                    if !decimals, let v {
                        let formatted = Fmt.number(v.rounded())
                        if formatted != newText { text = formatted }
                    }
                }
            if !suffix.isEmpty {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if !loaded {
                text = Fmt.inputText(value, grouped: !decimals)
                loaded = true
            }
        }
        .onChange(of: value) { _, newValue in
            // Значение поменяли снаружи (например, кнопкой «цена − взнос»)
            if Fmt.parseNumber(text) != newValue {
                text = Fmt.inputText(newValue, grouped: !decimals)
            }
        }
    }
}

struct IntField: View {
    let title: String
    @Binding var value: Int?
    var suffix: String = ""

    var body: some View {
        NumberField(title: title, value: Binding(
            get: { value.map { Double($0) } },
            set: { v in
                if let v, v.isFinite, abs(v) < 1e12 { value = Int(v.rounded()) } else { value = nil }
            }
        ), suffix: suffix)
    }
}

// MARK: - Необязательная дата

struct OptionalDateRow: View {
    let title: String
    @Binding var date: Date?

    var body: some View {
        if let current = date {
            HStack {
                DatePicker(title, selection: Binding(get: { current }, set: { date = $0 }), displayedComponents: .date)
                Button {
                    date = nil
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
            }
        } else {
            Button {
                date = Calendar.current.startOfDay(for: Date())
            } label: {
                HStack {
                    Text(title).foregroundStyle(.primary)
                    Spacer()
                    Text("Указать").foregroundStyle(Theme.accent)
                }
            }
        }
    }
}

// MARK: - Индикатор срочности

struct UrgencyDot: View {
    let urgency: Urgency
    var body: some View {
        Circle().fill(urgency.color).frame(width: 9, height: 9)
    }
}

struct AlertRow: View {
    let alert: CarAlert
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(icon: alert.icon, color: alert.urgency.color, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title).font(.subheadline.weight(.semibold))
                Text(alert.detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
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

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
}

// MARK: - Сканер документов

struct DocumentScanner: UIViewControllerRepresentable {
    var onScan: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScanner
        init(_ parent: DocumentScanner) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            var images: [UIImage] = []
            for i in 0..<scan.pageCount { images.append(scan.imageOfPage(at: i)) }
            if let pdf = PDFTools.make(from: images) { parent.onScan(pdf) }
            parent.dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            parent.dismiss()
        }
    }

    static var isAvailable: Bool { VNDocumentCameraViewController.isSupported }
}

// MARK: - «Поделиться»

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

// MARK: - Миниатюра файла

struct AttachmentThumb: View {
    let file: Attachment

    var body: some View {
        Color(uiColor: .tertiarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = UIImage(data: file.thumbData) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: file.isPDF ? "doc.fill" : "photo")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if file.isPDF {
                    Text("PDF")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.red, in: RoundedRectangle(cornerRadius: 4))
                        .padding(5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Раздел «Фото и файлы»

struct AttachmentsSection: View {
    let title: String
    let files: [Attachment]
    var baseName: String = "Фото"
    var footer: String? = nil
    let onAdd: (Attachment) -> Void
    let onDelete: (Attachment) -> Void

    @State private var showCamera = false
    @State private var showScanner = false
    @State private var showLibrary = false
    @State private var showImporter = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var previewURL: URL?
    @State private var previewURLs: [URL] = []
    @State private var toDelete: Attachment?
    @State private var loading = false

    var body: some View {
        Section {
            if !files.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 8)], spacing: 8) {
                    ForEach(files) { file in
                        AttachmentThumb(file: file)
                            .onTapGesture { open(file) }
                            .contextMenu {
                                Button { open(file) } label: { Label("Открыть", systemImage: "eye") }
                                Button(role: .destructive) { toDelete = file } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.vertical, 6)
            }
            addMenu
        } header: {
            Text(title)
        } footer: {
            if let footer {
                Text(footer)
            } else if !files.isEmpty {
                Text("Нажмите, чтобы открыть, отправить или распечатать. Удерживайте, чтобы удалить.")
            }
        }
    }

    private var addMenu: some View {
        Menu {
            if CameraPicker.isAvailable {
                Button { showCamera = true } label: { Label("Сфотографировать", systemImage: "camera") }
            }
            if DocumentScanner.isAvailable {
                Button { showScanner = true } label: { Label("Сканировать документ", systemImage: "doc.viewfinder") }
            }
            Button { showLibrary = true } label: { Label("Выбрать из галереи", systemImage: "photo.on.rectangle") }
            Button { showImporter = true } label: { Label("Файл (PDF или фото)", systemImage: "folder") }
        } label: {
            HStack {
                Label("Добавить фото или файл", systemImage: "plus.circle.fill")
                if loading {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .photosPicker(isPresented: $showLibrary, selection: $pickerItems, maxSelectionCount: 20, matching: .images)
        .onChange(of: pickerItems) { _, items in loadPhotos(items) }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf, .image],
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                for url in urls { importFile(url) }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in addImage(data) }
                .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showScanner) {
            DocumentScanner { pdf in onAdd(.pdf(pdf, name: autoName())) }
                .ignoresSafeArea()
        }
        .quickLookPreview($previewURL, in: previewURLs)
        .confirmationDialog("Удалить файл?",
                            isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let f = toDelete { onDelete(f) }
                toDelete = nil
            }
            Button("Отмена", role: .cancel) { toDelete = nil }
        }
    }

    private func autoName() -> String {
        baseName + " " + Fmt.short(Date()) + " " + String(UUID().uuidString.prefix(4))
    }

    private func addImage(_ data: Data, name: String? = nil) {
        onAdd(.image(data, name: name ?? autoName()))
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        loading = true
        Task { @MainActor in
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let jpg = ImageTools.normalized(data) {
                    addImage(jpg)
                }
            }
            pickerItems = []
            loading = false
        }
    }

    private func importFile(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        let name = url.deletingPathExtension().lastPathComponent
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true {
            onAdd(.pdf(data, name: name))
        } else if let jpg = ImageTools.normalized(data) {
            addImage(jpg, name: name)
        }
    }

    private func open(_ file: Attachment) {
        previewURLs = files.compactMap { $0.previewURL() }
        previewURL = file.previewURL()
    }
}
