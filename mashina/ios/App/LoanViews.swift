import SwiftData
import SwiftUI

// MARK: - Кредит: сводка и график

struct LoanView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var loan: Loan
    let car: Car
    @State private var editPayment: LoanPayment?
    @State private var shareItem: ShareItem?
    @State private var confirmDelete = false
    @State private var showAllPaid = false

    var body: some View {
        List {
            summarySection

            if let next = loan.nextPayment {
                Section("Следующий платёж") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Fmt.money(next.amount)).font(.title3.weight(.bold))
                            Text(Fmt.date(next.dueDate) + " · " + Fmt.relative(next.dueDate))
                                .font(.caption)
                                .foregroundStyle(Fmt.days(to: next.dueDate) < 0 ? Color.red : Color.secondary)
                        }
                        Spacer()
                        Button("Оплачено") {
                            withAnimation { LoanActions.togglePaid(next) }
                            saveAndRefresh()
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(.green)
                    }
                    if loan.overduePayments.count > 1 {
                        Text("Просрочено платежей: \(loan.overduePayments.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
            } else if loan.isClosed {
                Section {
                    Label("Кредит полностью погашен", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                        .font(.headline)
                }
            }

            scheduleSection

            AttachmentsSection(title: "Документы кредита", files: loan.sortedFiles, baseName: "Кредит",
                               footer: "Кредитный договор, график платежей из банка, квитанции.",
                               onAdd: { file in
                                   context.insert(file)
                                   file.loan = loan
                               },
                               onDelete: { file in
                                   loan.files.removeAll { $0.id == file.id }
                                   context.delete(file)
                               })

            if !loan.notes.isEmpty {
                Section("Заметки") { Text(loan.notes).font(.subheadline) }
            }

            Section {
                Button("Удалить кредит", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle(loan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Изменить") {
                    LoanEditView(loan: loan, car: car, isNew: false)
                }
            }
        }
        .sheet(item: $editPayment) { payment in
            NavigationStack { PaymentEditView(payment: payment) }
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.url])
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Удалить кредит, график и документы?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                dismiss()
                CarActions.deleteLater(loan, context: context)
            }
            Button("Отмена", role: .cancel) {}
        }
        .onAppear {
            LoanActions.rebuildIfNeeded(loan, context: context)
        }
    }

    // Сводка

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ежемесячный платёж").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.money(monthly)).font(.title2.weight(.bold))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Оплачено").font(.caption).foregroundStyle(.secondary)
                        Text("\(loan.paidCount) из \(loan.payments.count)").font(.headline)
                    }
                }
                ProgressView(value: loan.payments.isEmpty ? 0 : Double(loan.paidCount) / Double(loan.payments.count))
                    .tint(.green)
            }
            .padding(.vertical, 4)

            InfoRow(title: "Сумма кредита", value: Fmt.money(loan.amount ?? 0))
            InfoRow(title: "Ставка", value: Fmt.number(loan.rate ?? 0) + "% годовых")
            InfoRow(title: "Срок", value: Fmt.monthsText(loan.termMonths ?? 0))
            InfoRow(title: "Оплачено", value: Fmt.money(loan.paidTotal), valueColor: .green)
            InfoRow(title: "Осталось заплатить", value: Fmt.money(loan.leftToPay))
            InfoRow(title: "Остаток основного долга", value: Fmt.money(loan.principalLeft))
            InfoRow(title: "Проценты за весь срок", value: Fmt.money(loan.interestTotal))
            if let last = loan.sortedPayments.last {
                InfoRow(title: "Последний платёж", value: Fmt.date(last.dueDate))
            }
            if !loan.contractNumber.isEmpty {
                InfoRow(title: "Договор", value: loan.contractNumber)
            }
        }
    }

    private var monthly: Double {
        loan.nextPayment?.amount ?? loan.sortedPayments.first?.amount ?? 0
    }

    // График

    private var visiblePayments: [LoanPayment] {
        let all = loan.sortedPayments
        if showAllPaid { return all }
        // Оплаченные сворачиваем, кроме последних двух
        let paid = all.filter(\.isPaid)
        let hidden = Set(paid.dropLast(2).map(\.id))
        return all.filter { !hidden.contains($0.id) }
    }

    private var scheduleSection: some View {
        Section {
            let hiddenCount = loan.sortedPayments.count - visiblePayments.count
            if hiddenCount > 0 {
                Button("Показать оплаченные (\(hiddenCount))") { withAnimation { showAllPaid = true } }
                    .font(.subheadline)
            }
            ForEach(visiblePayments) { payment in
                PaymentRow(payment: payment) {
                    withAnimation { LoanActions.togglePaid(payment) }
                    saveAndRefresh()
                }
                .contentShape(Rectangle())
                .onTapGesture { editPayment = payment }
                .swipeActions(edge: .leading) {
                    Button {
                        withAnimation { LoanActions.togglePaid(payment) }
                        saveAndRefresh()
                    } label: {
                        Label(payment.isPaid ? "Не оплачен" : "Оплачен",
                              systemImage: payment.isPaid ? "arrow.uturn.backward" : "checkmark")
                    }
                    .tint(payment.isPaid ? .gray : .green)
                }
            }
            if loan.payments.isEmpty {
                Text("Укажите сумму, ставку и срок — график построится сам.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            HStack {
                Text("График платежей")
                Spacer()
                if !loan.payments.isEmpty {
                    Button {
                        if let url = LoanActions.csvFile(loan, carName: car.displayName) {
                            shareItem = ShareItem(url: url)
                        }
                    } label: {
                        Label("Excel", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                    }
                    .textCase(nil)
                }
            }
        } footer: {
            if !loan.payments.isEmpty {
                Text("Кружок — отметить оплату. Нажмите на платёж, чтобы изменить сумму или дату, если в банке они другие. «Excel» — выгрузить таблицу.")
            }
        }
    }

    private func saveAndRefresh() {
        try? context.save()
        Reminders.refresh(context)
    }
}

struct PaymentRow: View {
    let payment: LoanPayment
    let onToggle: () -> Void

    private var overdue: Bool {
        !payment.isPaid && payment.dueDate < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                ZStack {
                    if payment.isPaid {
                        Circle().fill(Color.green)
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Circle().strokeBorder(overdue ? Color.red : Color.secondary.opacity(0.5), lineWidth: 2)
                    }
                }
                .frame(width: 26, height: 26)
            }
            .buttonStyle(.borderless)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("№\(payment.number)").foregroundStyle(.secondary)
                    Text(Fmt.short(payment.dueDate))
                        .foregroundStyle(overdue ? Color.red : Color.primary)
                }
                .font(.subheadline.weight(.medium))
                Text("Долг " + Fmt.number(payment.principal) + " · % " + Fmt.number(payment.interest))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 3) {
                Text(Fmt.number(payment.paidAmount ?? payment.amount))
                    .font(.subheadline.weight(.semibold))
                    .strikethrough(false)
                    .foregroundStyle(payment.isPaid ? Color.secondary : Color.primary)
                Text("ост. " + Fmt.number(payment.balance))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Изменить платёж

struct PaymentEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var payment: LoanPayment

    var body: some View {
        Form {
            Section("Платёж №\(payment.number)") {
                DatePicker("Дата", selection: $payment.dueDate, displayedComponents: .date)
                NumberField(title: "Сумма", value: required(\.amount), suffix: "сум")
                NumberField(title: "Основной долг", value: required(\.principal), suffix: "сум")
                NumberField(title: "Проценты", value: required(\.interest), suffix: "сум")
            }
            Section {
                Toggle("Оплачен", isOn: Binding(
                    get: { payment.isPaid },
                    set: { _ in LoanActions.togglePaid(payment) }
                ))
                if payment.isPaid {
                    DatePicker("Дата оплаты", selection: Binding(
                        get: { payment.paidDate ?? Date() },
                        set: { payment.paidDate = $0 }
                    ), displayedComponents: .date)
                    NumberField(title: "Сколько заплатил", value: $payment.paidAmount, suffix: "сум")
                }
            }
        }
        .navigationTitle("Платёж")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") {
                    try? context.save()
                    Reminders.refresh(context)
                    dismiss()
                }
                .bold()
            }
        }
    }

    private func required(_ path: ReferenceWritableKeyPath<LoanPayment, Double>) -> Binding<Double?> {
        Binding(
            get: { payment[keyPath: path] },
            set: { payment[keyPath: path] = $0 ?? 0 }
        )
    }
}

// MARK: - Условия кредита

struct LoanEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var loan: Loan
    let car: Car
    let isNew: Bool

    var body: some View {
        let preview = loan.preview
        Form {
            Section("Банк") {
                TextField("Название банка", text: $loan.bank)
                HStack {
                    Text("№ договора")
                    Spacer(minLength: 12)
                    TextField("", text: $loan.contractNumber)
                        .multilineTextAlignment(.trailing)
                        .autocorrectionDisabled()
                }
            }

            Section {
                NumberField(title: "Цена машины", value: $loan.carPrice, suffix: "сум")
                NumberField(title: "Первый взнос", value: $loan.downPayment, suffix: "сум")
                NumberField(title: "Сумма кредита", value: $loan.amount, suffix: "сум")
                if let price = loan.carPrice, price > 0 {
                    let calc = max(0, price - (loan.downPayment ?? 0))
                    if calc > 0 && calc != (loan.amount ?? 0) {
                        Button("Сумма кредита = цена − взнос (" + Fmt.money(calc) + ")") {
                            loan.amount = calc
                        }
                        .font(.footnote)
                    }
                }
            } header: {
                Text("Сумма")
            }

            Section {
                NumberField(title: "Ставка", value: $loan.rate, suffix: "% годовых", decimals: true)
                IntField(title: "Срок", value: $loan.termMonths, suffix: "мес.")
                DatePicker("Первый платёж", selection: $loan.firstPaymentDate, displayedComponents: .date)
                Picker("Тип платежей", selection: $loan.loanType) {
                    ForEach(LoanType.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Условия")
            } footer: {
                Text(loan.loanType.hint + " Если суммы в банке немного другие — их можно поправить в графике.")
            }

            if let first = preview.first {
                Section("Расчёт") {
                    InfoRow(title: loan.loanType == .annuity ? "Платёж в месяц" : "Первый платёж",
                            value: Fmt.money(first.amount))
                    if loan.loanType == .differentiated, let last = preview.last {
                        InfoRow(title: "Последний платёж", value: Fmt.money(last.amount))
                    }
                    InfoRow(title: "Проценты за весь срок", value: Fmt.money(preview.reduce(0) { $0 + $1.interest }))
                    InfoRow(title: "Всего заплатить", value: Fmt.money(preview.reduce(0) { $0 + $1.amount }))
                }
            }

            Section {
                Toggle("Напоминать о платежах", isOn: $loan.remind)
            } footer: {
                Text("За день до платежа и в день платежа.")
            }

            Section("Заметки") {
                TextField("Страховка, условия досрочного погашения…", text: $loan.notes, axis: .vertical)
                    .lineLimit(2...8)
            }

            if !isNew && !loan.payments.isEmpty && loan.scheduleKey != loan.currentKey {
                Section {
                    Text("Условия изменились — график будет пересчитан. Отметки об оплате сохранятся.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
        }
        .navigationTitle(isNew ? "Новый кредит" : "Условия кредита")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        context.delete(loan)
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
                    .disabled(!loan.isConfigured)
                }
            }
        }
        .interactiveDismissDisabled(isNew)
        .onDisappear {
            if !isNew { finish() }
        }
    }

    private func finish() {
        LoanActions.rebuildIfNeeded(loan, context: context)
        try? context.save()
        Reminders.refresh(context)
    }
}
