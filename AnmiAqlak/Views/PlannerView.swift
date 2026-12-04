import SwiftData
import SwiftUI

struct PlannerView: View {
    @Environment(\.modelContext) private var context
    @State private var dayKey = DayKey.key(for: .now)
    @State private var newTitle = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                dayHeader
                TaskListView(dayKey: dayKey)
                    .id(dayKey)
            }
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { addBar }
            .navigationTitle(loc("Plan"))
            .toolbar { EditButton() }
        }
    }

    private var dayHeader: some View {
        HStack {
            Button { dayKey = DayKey.adding(days: -1, to: dayKey) } label: {
                Image(systemName: "chevron.backward").padding(Theme.spaceS)
            }
            .accessibilityLabel(loc("Previous day"))
            Spacer()
            VStack(spacing: 2) {
                Text(dayTitle).font(.headline).foregroundStyle(Theme.text)
                Text(DayKey.date(from: dayKey).formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(Theme.textMuted)
            }
            .onTapGesture { dayKey = DayKey.key(for: .now) }
            Spacer()
            Button { dayKey = DayKey.adding(days: 1, to: dayKey) } label: {
                Image(systemName: "chevron.forward").padding(Theme.spaceS)
            }
            .accessibilityLabel(loc("Next day"))
        }
        .padding(.horizontal, Theme.spaceL)
        .padding(.vertical, Theme.spaceS)
        .tint(Theme.accent)
    }

    private var dayTitle: String {
        let today = DayKey.key(for: .now)
        if dayKey == today { return loc("Today") }
        if dayKey == DayKey.adding(days: 1, to: today) { return loc("Tomorrow") }
        if dayKey == DayKey.adding(days: -1, to: today) { return loc("Yesterday") }
        return DayKey.date(from: dayKey).formatted(.dateTime.weekday(.wide))
    }

    private var addBar: some View {
        HStack(spacing: Theme.spaceS) {
            TextField(loc("Add a task"), text: $newTitle)
                .focused($fieldFocused)
                .submitLabel(.done)
                .onSubmit(add)
                .padding(Theme.spaceM)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).stroke(Theme.border, lineWidth: 1))
                .accessibilityIdentifier("addTaskField")
            Button(action: add) {
                Image(systemName: "plus").font(.headline).frame(width: 44, height: 44)
                    .foregroundStyle(Theme.onAccent)
                    .background(Theme.accent, in: Circle())
            }
            .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel(loc("Add task"))
            .accessibilityIdentifier("addTaskButton")
        }
        .padding(Theme.spaceM)
        .background(.bar)
    }

    private func add() {
        let title = String(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        guard !title.isEmpty else { return }
        context.insert(PlannerTask(title: title, dayKey: dayKey, order: Self.nextOrder(dayKey: dayKey, context: context)))
        try? context.save()
        newTitle = ""
        fieldFocused = true
    }

    /// Reads one row (the current last task), not the whole list.
    static func nextOrder(dayKey: Int, context: ModelContext) -> Double {
        let key = dayKey
        var descriptor = FetchDescriptor<PlannerTask>(predicate: #Predicate { $0.dayKey == key },
                                                      sortBy: [SortDescriptor(\.order, order: .reverse)])
        descriptor.fetchLimit = 1
        let last = (try? context.fetch(descriptor).first)?.order
        return Ordering.between(last, nil)
    }
}

struct TaskListView: View {
    @Environment(\.modelContext) private var context
    @Environment(FocusController.self) private var focus
    @Environment(AppRouter.self) private var router
    @Query private var tasks: [PlannerTask]
    @Query(sort: \Subject.createdAt) private var subjects: [Subject]
    @AppStorage(SettingsKey.selectedSubjectID) private var selectedSubjectID = ""
    let dayKey: Int

    init(dayKey: Int) {
        self.dayKey = dayKey
        let key = dayKey
        _tasks = Query(filter: #Predicate<PlannerTask> { $0.dayKey == key }, sort: [SortDescriptor(\PlannerTask.order)])
    }

    var body: some View {
        if tasks.isEmpty {
            EmptyStateView(symbol: "checklist", title: loc("No tasks yet"), message: loc("Add what you want to get done. Long lists are fine."))
                .frame(maxHeight: .infinity)
        } else {
            List {
                Section {
                    ForEach(tasks) { task in
                        TaskRow(task: task, subject: subjects.first { $0.id == task.subjectID })
                            .contextMenu { menu(for: task) }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { delete(task) } label: { Label(loc("Delete"), systemImage: "trash") }
                            }
                            .swipeActions(edge: .leading) {
                                Button { move(task, days: 1) } label: { Label(loc("Tomorrow"), systemImage: "arrow.uturn.forward") }
                                    .tint(Theme.accent)
                            }
                    }
                    .onMove(perform: moveTasks)
                } header: {
                    Text(loc("%lld of %lld done", tasks.filter(\.isDone).count, tasks.count))
                        .textCase(nil)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .accessibilityIdentifier("plannerList")
        }
    }

    @ViewBuilder
    private func menu(for task: PlannerTask) -> some View {
        Button { startFocus(task) } label: { Label(loc("Focus on this"), systemImage: "timer") }
        Menu {
            Button(loc("No subject")) { task.subjectID = nil; save() }
            ForEach(subjects.filter { !$0.archived }) { s in
                Button(s.name) { task.subjectID = s.id; save() }
            }
        } label: { Label(loc("Subject"), systemImage: "books.vertical") }
        Button { move(task, days: 1) } label: { Label(loc("Move to tomorrow"), systemImage: "arrow.uturn.forward") }
        Button(role: .destructive) { delete(task) } label: { Label(loc("Delete"), systemImage: "trash") }
    }

    private func startFocus(_ task: PlannerTask) {
        selectedSubjectID = task.subjectID?.uuidString ?? ""
        router.tab = .focus
    }

    private func move(_ task: PlannerTask, days: Int) {
        let target = DayKey.adding(days: days, to: task.dayKey)
        task.order = PlannerView.nextOrder(dayKey: target, context: context)
        task.dayKey = target
        save()
    }

    private func delete(_ task: PlannerTask) {
        context.delete(task)
        save()
    }

    private func moveTasks(from source: IndexSet, to destination: Int) {
        guard let first = source.first else { return }
        if source.count == 1 {
            tasks[first].order = Ordering.movedOrder(orders: tasks.map(\.order), from: first, to: destination)
        } else {
            var reordered = Array(tasks)
            reordered.move(fromOffsets: source, toOffset: destination)
            for (i, t) in reordered.enumerated() { t.order = Double(i) }
        }
        if Ordering.needsRenumber(tasks.map(\.order).sorted()) {
            for (i, t) in tasks.sorted(by: { $0.order < $1.order }).enumerated() { t.order = Double(i) }
        }
        save()
    }

    private func save() { try? context.save() }
}

struct TaskRow: View {
    @Bindable var task: PlannerTask
    let subject: Subject?

    var body: some View {
        Button {
            task.isDone.toggle()
        } label: {
            HStack(spacing: Theme.spaceM) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Theme.success : Theme.textMuted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .strikethrough(task.isDone)
                        .foregroundStyle(task.isDone ? Theme.textMuted : Theme.text)
                        .lineLimit(3)
                    if let subject {
                        HStack(spacing: Theme.spaceXS) {
                            SubjectDot(colorIndex: subject.colorIndex)
                            Text(subject.name).font(.caption).foregroundStyle(Theme.textMuted).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.surface)
        .accessibilityValue(task.isDone ? loc("Done") : loc("Not done"))
        .accessibilityIdentifier("taskRow")
    }
}
