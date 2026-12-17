import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var importing = false
    @State private var confirmClear = false
    @State private var testing = false

    private func bind<T>(_ get: @escaping () -> T, _ set: @escaping (T) -> Void) -> Binding<T> {
        Binding(get: get, set: set)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image("Logo").resizable().scaledToFit().frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Телефонный справочник").font(.headline)
                            Text("Grand Pharm Trade · версия \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))")
                                .font(.caption).foregroundStyle(Theme.text2)
                        }
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    Button {
                        UserDefaults.standard.set(false, forKey: "useOld")
                    } label: {
                        Label("Открыть новый справочник Grand Pharm", systemImage: "sparkles")
                    }
                } footer: {
                    Text("Чаты, новости компании, профиль и пропуск в столовую. Работает через сервер справочника в офисной сети.")
                }
                .listRowBackground(Theme.card)

                Section {
                    LabeledContent("Контактов", value: "\(store.contacts.count)")
                    if let d = store.importedAt {
                        LabeledContent("Загружен", value: d.formatted(date: .abbreviated, time: .shortened))
                    }
                    Button {
                        importing = true
                    } label: {
                        Label("Загрузить файл справочника", systemImage: "square.and.arrow.down.fill")
                    }
                    if !store.contacts.isEmpty {
                        Button(role: .destructive) { confirmClear = true } label: {
                            Label("Удалить справочник с телефона", systemImage: "trash")
                        }
                    }
                } header: {
                    Text("Справочник")
                } footer: {
                    Text("Файл contacts.json лежит в общей папке компьютерного справочника. Отправьте его себе (Telegram, почта, iCloud Drive) и откройте: «Поделиться» → «Справочник». Подойдёт и выгрузка CSV.")
                }
                .listRowBackground(Theme.card)

                Section {
                    TextField("Адрес АТС, например 192.168.1.10", text: bind({ store.host }, { store.host = $0 }))
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Порт", value: bind({ store.port }, { store.port = $0 }), format: .number.grouping(.never))
                        .keyboardType(.numberPad)
                    TextField("Логин API", text: bind({ store.user }, { store.user = $0 }))
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Пароль API", text: bind({ store.password }, { store.password = $0 }))
                    Button {
                        testing = true
                        Task { await store.testConnection(); testing = false }
                    } label: {
                        HStack {
                            Label("Проверить подключение", systemImage: "antenna.radiowaves.left.and.right")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    .disabled(!store.pbxConfigured || testing)
                    Toggle("Показывать все номера АТС", isOn: bind({ store.showPbxOnly }, { store.showPbxOnly = $0 }))
                } header: {
                    Text("АТС — кто в сети")
                } footer: {
                    Text("Те же данные, что в компьютерном справочнике (Настройки → Подключение к АТС). Статусы видны, когда телефон в офисной сети Wi-Fi или подключён по VPN. Пароль хранится в защищённой связке ключей iPhone.")
                }
                .listRowBackground(Theme.card)

                Section {
                    TextField("Например 128", text: bind({ store.myExt }, { store.myExt = $0.filter(\.isNumber) }))
                        .keyboardType(.numberPad)
                } header: {
                    Text("Мой внутренний номер")
                } footer: {
                    Text("Для кнопки «С рабочего»: сначала зазвонит ваш рабочий телефон, снимаете трубку — АТС набирает нужный номер.")
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Настройки")
            .toolbarBackground(Theme.bg, for: .navigationBar)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .commaSeparatedText, .plainText, .data]) { result in
                if case .success(let url) = result { store.importFile(url) }
            }
            .confirmationDialog("Удалить загруженный справочник с телефона?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) { store.clearContacts() }
            }
        }
    }
}
