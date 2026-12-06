import SwiftData
import SwiftUI

struct GarageView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Car.createdAt) private var cars: [Car]
    @State private var newCar: Car?
    @State private var carToDelete: Car?

    var body: some View {
        NavigationStack {
            Group {
                if cars.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("Мои машины")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { addCar() } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Добавить машину")
                }
            }
            .sheet(item: $newCar) { car in
                NavigationStack { CarEditView(car: car, isNew: true) }
            }
            .confirmationDialog("Удалить машину?",
                                isPresented: Binding(get: { carToDelete != nil }, set: { if !$0 { carToDelete = nil } }),
                                titleVisibility: .visible,
                                presenting: carToDelete) { car in
                Button("Удалить «\(car.displayName)»", role: .destructive) {
                    context.delete(car)
                    try? context.save()
                    Reminders.refresh(context)
                    carToDelete = nil
                }
                Button("Отмена", role: .cancel) { carToDelete = nil }
            } message: { _ in
                Text("Удалятся все данные машины: документы, ДТП, обслуживание, кредит и фото.")
            }
        }
        .task { Reminders.refresh(context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Reminders.refresh(context) }
        }
    }

    private var list: some View {
        List {
            ForEach(cars) { car in
                NavigationLink {
                    CarView(car: car)
                } label: {
                    CarCard(car: car)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { carToDelete = car } label: {
                        Label("Удалить", systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) { carToDelete = car } label: {
                        Label("Удалить машину", systemImage: "trash")
                    }
                }
            }

            Section {
                Button { addCar() } label: {
                    Label("Добавить машину", systemImage: "plus.circle.fill")
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "car.side.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.accent.gradient)
            Text("Добавьте свою машину")
                .font(.title2.weight(.bold))
            Text("Данные, документы, ДТП, пробег, ТО и замены, кредит — всё о машине в одном месте.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button { addCar() } label: {
                Label("Добавить машину", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .clipShape(Capsule())
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func addCar() {
        let car = Car()
        context.insert(car)
        newCar = car
    }
}

struct CarCard: View {
    let car: Car

    var body: some View {
        let alerts = CarAlerts.list(for: car)
        let worst = alerts.first?.urgency

        HStack(spacing: 14) {
            CarPhoto(car: car, size: 64)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(car.displayName)
                        .font(.headline)
                        .lineLimit(1)
                    if let year = car.year {
                        Text(String(year))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                if !car.plate.isEmpty {
                    PlateView(plate: car.plate)
                }
                HStack(spacing: 4) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                    Text(Fmt.km(car.mileage))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if let worst {
                Text("\(alerts.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 22, minHeight: 22)
                    .padding(.horizontal, 2)
                    .background(worst.color, in: Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}
