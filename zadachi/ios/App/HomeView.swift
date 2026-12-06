import SwiftData
import SwiftUI

enum HomeRoute: Hashable {
    case done
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt, order: .reverse) private var tasks: [TaskItem]
    @State private var path = NavigationPath()
    @State private var search = ""
    @State private var showNew = false

    private var active: [TaskItem] { tasks.filter { !$0.isDone } }

    private var overdue: [TaskItem] {
        active.filter { $0.isOverdue }.sorted(by: byDue)
    }

    private var today: [TaskItem] {
        active.filter { task in
            guard !task.isOverdue, let due = task.dueDate else { return false }
            return Calendar.current.isDateInToday(due)
        }
        .sorted(by: byDue)
    }

    private var upcoming: [TaskItem] {
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date()
        let end = cal.date(byAdding: .day, value: 8, to: cal.startOfDay(for: Date())) ?? Date()
        return active.filter { task in
            guard let due = task.dueDate else { return false }
            return due >= start && due < end
        }
        .sorted(by: byDue)
    }

    private var later: [TaskItem] {
        let cal = Calendar.current
        let end = cal.date(byAdding: .day, value: 8, to: cal.startOfDay(for: Date())) ?? Date()
        return active.filter { task in
            guard let due = task.dueDate else { return false }
            return due >= end
        }
        .sorted(by: byDue)
    }

    private var noDate: [TaskItem] {
        active.filter { $0.dueDate == nil }.sorted(by: byDue)
    }

    private var doneCount: Int { tasks.count - active.count }

    private var searchResults: [TaskItem] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return tasks.filter { task in
            task.title.localizedCaseInsensitiveContains(q)
                || task.notes.localizedCaseInsensitiveContains(q)
                || task.subcategory.localizedCaseInsensitiveContains(q)
                || task.checklist.contains { $0.text.localizedCaseInsensitiveContains(q) }
        }
        .sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            return byDue(a, b)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if search.isEmpty {
                    Section {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                                  spacing: 12) {
                            ForEach(TaskCategory.allCases) { category in
                                Button {
                                    path.append(category)
                                } label: {
                                    CategoryTile(category: category,
                                                 count: active.filter { $0.categoryRaw == category.rawValue }.count)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                    if active.isEmpty {
                        Section {
                            EmptyHint(systemImage: "checkmark.circle",
                                      title: "Все задачи выполнены",
                                      subtitle: "Нажмите «+», чтобы добавить новую")
                        }
                    }

                    taskSection("Просрочено", overdue, tint: .red)
                    taskSection("Сегодня", today)
                    taskSection("Ближайшие 7 дней", upcoming)
                    taskSection("Позже", later)
                    taskSection("Без срока", noDate)

                    if doneCount > 0 {
                        Section {
                            NavigationLink(value: HomeRoute.done) {
                                Label("Выполненные · \(doneCount)", systemImage: "checkmark.circle")
                            }
                        }
                    }
                } else {
                    if searchResults.isEmpty {
                        EmptyHint(systemImage: "magnifyingglass", title: "Ничего не найдено")
                            .listRowBackground(Color.clear)
                    } else {
                        Section("Найдено: \(searchResults.count)") {
                            ForEach(searchResults) { task in
                                TaskRow(task: task)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Мои задачи")
            .searchable(text: $search, prompt: "Поиск по задачам и спискам")
            .safeAreaInset(edge: .bottom, alignment: .trailing) {
                AddButton { showNew = true }
            }
            .navigationDestination(for: TaskCategory.self) { category in
                CategoryView(category: category)
            }
            .navigationDestination(for: TaskItem.self) { task in
                TaskDetailView(task: task)
            }
            .navigationDestination(for: HomeRoute.self) { _ in
                DoneView()
            }
            .sheet(isPresented: $showNew) {
                TaskEditView()
            }
            .onAppear {
                TaskActions.seedIfNeeded(context: context)
            }
        }
    }

    @ViewBuilder
    private func taskSection(_ title: String, _ items: [TaskItem], tint: Color? = nil) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { task in
                    TaskRow(task: task)
                }
            } header: {
                Text("\(title) · \(items.count)")
                    .foregroundStyle(tint ?? Color.secondary)
            }
        }
    }
}

// MARK: - Выполненные

struct DoneView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.isDone }, sort: \TaskItem.completedAt, order: .reverse)
    private var done: [TaskItem]
    @State private var confirmClear = false

    var body: some View {
        List {
            if done.isEmpty {
                EmptyHint(systemImage: "tray", title: "Пока пусто")
                    .listRowBackground(Color.clear)
            } else {
                ForEach(done) { task in
                    TaskRow(task: task)
                }
            }
        }
        .navigationTitle("Выполненные")
        .toolbar {
            if !done.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Очистить") { confirmClear = true }
                }
            }
        }
        .confirmationDialog("Удалить все выполненные задачи?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Удалить \(done.count)", role: .destructive) {
                withAnimation {
                    for task in done { TaskActions.delete(task, context: context) }
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }
}
