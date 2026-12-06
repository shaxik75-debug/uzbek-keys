import SwiftData
import SwiftUI

struct DocumentsView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var newDoc: CarDocument?

    var body: some View {
        List {
            if car.documents.isEmpty {
                Section {
                    EmptyHint(systemImage: "doc.text",
                              title: "Документов пока нет",
                              subtitle: "Добавьте техпаспорт, страховку, техосмотр, права — с фото или сканом и сроком действия.")
                }
            } else {
                Section {
                    ForEach(car.sortedDocuments) { doc in
                        NavigationLink {
                            DocumentEditView(doc: doc, isNew: false)
                        } label: {
                            DocumentRow(doc: doc)
                        }
                    }
                }
            }

            Section {
                addMenu
            }
        }
        .navigationTitle("Документы")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
        .sheet(item: $newDoc) { doc in
            NavigationStack { DocumentEditView(doc: doc, isNew: true) }
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(DocKind.allCases) { kind in
                Button { add(kind) } label: { Label(kind.title, systemImage: kind.icon) }
            }
        } label: {
            Label("Добавить документ", systemImage: "plus")
        }
    }

    private func add(_ kind: DocKind) {
        let doc = CarDocument(kind: kind)
        context.insert(doc)
        doc.car = car
        newDoc = doc
    }
}

struct DocumentRow: View {
    let doc: CarDocument

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: doc.kind.icon, color: doc.kind.color, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(doc.displayTitle).font(.body.weight(.medium))
                HStack(spacing: 8) {
                    if !doc.number.isEmpty {
                        Text(doc.number)
                    }
                    if !doc.files.isEmpty {
                        Label("\(doc.files.count)", systemImage: "paperclip")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let exp = doc.expiryDate {
                    let days = Fmt.days(to: exp)
                    Text(days < 0 ? "Истёк " + Fmt.date(exp) : "До " + Fmt.date(exp))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(days < 0 ? Color.red : (days <= 30 ? Color.orange : Color.green))
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct DocumentEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var doc: CarDocument
    let isNew: Bool
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section {
                Picker("Вид", selection: $doc.kind) {
                    ForEach(DocKind.allCases) { Label($0.title, systemImage: $0.icon).tag($0) }
                }
                TextField("Название: " + doc.kind.title, text: $doc.title)
                HStack {
                    Text("Номер / серия")
                    Spacer(minLength: 12)
                    TextField("AAF 1234567", text: $doc.number)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
            }

            AttachmentsSection(title: "Фото и сканы", files: doc.sortedFiles, baseName: doc.displayTitle,
                               footer: "Сканер сам обрежет документ и сохранит его в PDF. Обе стороны можно сканировать за один раз.",
                               onAdd: { file in
                                   context.insert(file)
                                   file.document = doc
                               },
                               onDelete: { file in
                                   doc.files.removeAll { $0.id == file.id }
                                   context.delete(file)
                               })

            Section {
                OptionalDateRow(title: "Дата выдачи", date: $doc.issueDate)
                OptionalDateRow(title: "Действует до", date: $doc.expiryDate)
                if doc.expiryDate != nil {
                    Toggle("Напомнить об окончании", isOn: $doc.remind)
                }
            } header: {
                Text("Срок действия")
            } footer: {
                if doc.expiryDate != nil && doc.remind {
                    Text("Напомним за 14 дней и в последний день.")
                }
            }

            Section("Заметки") {
                TextField("Кем выдан, условия и т. п.", text: $doc.notes, axis: .vertical)
                    .lineLimit(2...8)
            }

            if !isNew {
                Section {
                    Button("Удалить документ", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle(isNew ? "Новый документ" : doc.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(doc)
                        try? context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        try? context.save()
                        Reminders.refresh(context)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .interactiveDismissDisabled(isNew)
        .onDisappear {
            if !isNew {
                try? context.save()
                Reminders.refresh(context)
            }
        }
        .confirmationDialog("Удалить документ вместе с фото?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                CarActions.deleteLater(doc, context: context)
            }
            Button("Отмена", role: .cancel) {}
        }
    }
}
