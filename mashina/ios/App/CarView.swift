import SwiftData
import SwiftUI

struct CarView: View {
    @Environment(\.modelContext) private var context
    @Bindable var car: Car
    @State private var showMileage = false
    @State private var newLoan: Loan?

    var body: some View {
        List {
            Section {
                CarHeader(car: car)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            Section {
                HStack {
                    IconBadge(icon: "gauge.with.dots.needle.67percent", color: .teal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Пробег").font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.km(car.mileage)).font(.title3.weight(.bold))
                    }
                    Spacer()
                    Button("Обновить") { showMileage = true }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
                if let date = car.mileageDate {
                    Text("Обновлён " + Fmt.date(date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            let alerts = CarAlerts.list(for: car)
            if !alerts.isEmpty {
                Section("Требует внимания") {
                    ForEach(alerts) { alert in AlertRow(alert: alert) }
                }
            }

            Section {
                NavigationLink {
                    CarEditView(car: car, isNew: false)
                } label: {
                    MenuRow(icon: "info.circle.fill", color: .blue, title: "Данные машины",
                            detail: car.vin.isEmpty ? "" : "VIN …" + String(car.vin.suffix(6)))
                }
                NavigationLink {
                    DocumentsView(car: car)
                } label: {
                    MenuRow(icon: "doc.text.fill", color: .indigo, title: "Документы", detail: countText(car.documents.count))
                }
                NavigationLink {
                    AccidentsView(car: car)
                } label: {
                    MenuRow(icon: "exclamationmark.triangle.fill", color: .red, title: "ДТП", detail: countText(car.accidents.count))
                }
            }

            Section {
                NavigationLink {
                    MaintenanceView(car: car)
                } label: {
                    MenuRow(icon: "wrench.and.screwdriver.fill", color: .orange, title: "ТО и замены",
                            detail: maintenanceDetail.0, detailColor: maintenanceDetail.1)
                }
                NavigationLink {
                    ServiceHistoryView(car: car)
                } label: {
                    MenuRow(icon: "clock.arrow.circlepath", color: .green, title: "История обслуживания",
                            detail: countText(car.services.count))
                }
                NavigationLink {
                    MileageView(car: car)
                } label: {
                    MenuRow(icon: "road.lanes", color: .teal, title: "Журнал пробега",
                            detail: countText(car.mileageEntries.count))
                }
            }

            Section {
                if let loan = car.loan {
                    NavigationLink {
                        LoanView(loan: loan, car: car)
                    } label: {
                        MenuRow(icon: "creditcard.fill", color: .purple, title: "Кредит",
                                detail: loanDetail(loan).0, detailColor: loanDetail(loan).1)
                    }
                } else {
                    Button { addLoan() } label: {
                        HStack(spacing: 12) {
                            IconBadge(icon: "creditcard.fill", color: .purple)
                            Text("Машина в кредите? Добавить кредит").foregroundStyle(.primary)
                        }
                    }
                }
            }

            if !car.notes.isEmpty {
                Section("Заметки") {
                    Text(car.notes).font(.subheadline)
                }
            }
        }
        .navigationTitle(car.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showMileage) {
            NavigationStack { MileageEntrySheet(car: car) }
                .presentationDetents([.medium])
        }
        .sheet(item: $newLoan) { loan in
            NavigationStack { LoanEditView(loan: loan, car: car, isNew: true) }
        }
    }

    private func countText(_ n: Int) -> String { n == 0 ? "" : String(n) }

    private var maintenanceDetail: (String, Color) {
        let states = car.maintenance.map { $0.urgency(current: car.mileage) }
        let overdue = states.filter { $0 == .overdue }.count
        let soon = states.filter { $0 == .soon }.count
        if overdue > 0 { return ("просрочено: \(overdue)", .red) }
        if soon > 0 { return ("скоро: \(soon)", .orange) }
        return (car.maintenance.isEmpty ? "" : "в порядке", .secondary)
    }

    private func loanDetail(_ loan: Loan) -> (String, Color) {
        if loan.isClosed { return ("погашен", .green) }
        if !loan.overduePayments.isEmpty { return ("просрочка", .red) }
        if let next = loan.nextPayment { return (Fmt.short(next.dueDate), .secondary) }
        return ("", .secondary)
    }

    private func addLoan() {
        let loan = Loan()
        context.insert(loan)
        loan.car = car
        newLoan = loan
    }
}

struct CarHeader: View {
    let car: Car

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Group {
                    if let data = car.photoData, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        ZStack {
                            LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.6)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                            Image(systemName: "car.side.fill")
                                .font(.system(size: 70))
                                .foregroundStyle(.white.opacity(0.85))
                                .offset(y: -14)
                        }
                    }
                }
                .frame(height: 210)
                .frame(maxWidth: .infinity)
                .clipped()

                LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)

                VStack(alignment: .leading, spacing: 6) {
                    Text(car.displayName)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    HStack(spacing: 8) {
                        if !car.plate.isEmpty {
                            Text(car.plate.uppercased())
                                .font(.system(.subheadline, design: .monospaced).weight(.bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(.white, in: RoundedRectangle(cornerRadius: 5))
                        }
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                    }
                }
                .padding(16)
            }
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let y = car.year { parts.append(String(y)) }
        if !car.color.isEmpty { parts.append(car.color) }
        parts.append(car.fuel.title)
        return parts.joined(separator: " · ")
    }
}
