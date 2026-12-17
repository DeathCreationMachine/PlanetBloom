import Charts
import SwiftData
import SwiftUI

struct SubjectsView: View {
    @AppStorage(SettingsKey.selectedPlanet) private var planetRaw = PlanetID.verdant.rawValue
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Subject> { !$0.archived }, sort: \Subject.createdAt) private var subjects: [Subject]
    @Query(sort: \FocusSession.endedAt) private var sessions: [FocusSession]
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    @State private var showingAdd = false
    @State private var newName = ""

    private func shareCard(records: [SessionRecord], now: Date) -> WeekShareCard {
        let planet = PlanetID(stored: planetRaw)
        return WeekShareCard(planet: planet,
                             weekSeconds: StudyStats.weekSeconds(now: now, records),
                             streak: StudyStats.streak(now: now, records),
                             stars: PlanetLife.build(planet: planet, sessions: records).sessions)
    }

    var body: some View {
        NavigationStack {
            let records = sessions.map(\.record)
            let now = Date.now
            let due = cards.filter { $0.dueAt <= now }.count
            List {
                Section {
                    HStack(spacing: Theme.spaceS) {
                        StatTile(title: loc("Today"), value: Format.minutes(seconds: StudyStats.seconds(onDay: DayKey.key(for: now), records)))
                        StatTile(title: loc("This week"), value: Format.minutes(seconds: StudyStats.weekSeconds(now: now, records)))
                        StatTile(title: loc("Streak"), value: loc("%lld days", StudyStats.streak(now: now, records)))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                if !records.isEmpty, let card = shareCard(records: records, now: now).image() {
                    Section {
                        ShareLink(item: card, preview: SharePreview(loc("My study week"), image: card)) {
                            Label(loc("Share my week"), systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .foregroundStyle(Theme.accent)
                        }
                        .accessibilityIdentifier("shareWeek")
                    }
                    .listRowBackground(Theme.surface)
                }
                if due > 0 {
                    Section {
                        NavigationLink {
                            ReviewView(subjectID: nil)
                        } label: {
                            Label(loc("%lld cards to review today", due), systemImage: "rectangle.on.rectangle.angled")
                                .foregroundStyle(Theme.accent)
                                .font(.headline)
                        }
                        .accessibilityIdentifier("dueBanner")
                    }
                    .listRowBackground(Theme.surface)
                }
                Section(loc("Subjects")) {
                    if subjects.isEmpty {
                        Text(loc("Add your first subject, for example Mathematics."))
                            .foregroundStyle(Theme.textMuted)
                    }
                    ForEach(subjects) { subject in
                        NavigationLink {
                            SubjectDetailView(subject: subject)
                        } label: {
                            SubjectRow(subject: subject, records: records.filter { $0.subjectID == subject.id }, now: now)
                        }
                        .accessibilityIdentifier("subjectRow")
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle(loc("Subjects"))
            .toolbar {
                Button { showingAdd = true } label: { Label(loc("Add subject"), systemImage: "plus") }
                    .accessibilityIdentifier("addSubject")
            }
            .alert(loc("New subject"), isPresented: $showingAdd) {
                TextField(loc("Subject name"), text: $newName)
                Button(loc("Add")) { addSubject() }
                Button(loc("Cancel"), role: .cancel) { newName = "" }
            }
        }
    }

    private func addSubject() {
        let name = String(newName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        newName = ""
        guard !name.isEmpty else { return }
        let count = (try? context.fetchCount(FetchDescriptor<Subject>())) ?? 0
        context.insert(Subject(name: name, colorIndex: count))
        try? context.save()
    }
}

struct SubjectRow: View {
    let subject: Subject
    let records: [SessionRecord]
    let now: Date

    var body: some View {
        HStack(spacing: Theme.spaceM) {
            SubjectDot(colorIndex: subject.colorIndex)
            VStack(alignment: .leading, spacing: 2) {
                Text(subject.name).foregroundStyle(Theme.text).lineLimit(2)
                Text(loc("Today %@ · Week %@",
                         Format.minutes(seconds: StudyStats.seconds(onDay: DayKey.key(for: now), records)),
                         Format.minutes(seconds: StudyStats.weekSeconds(now: now, records))))
                    .font(.caption).foregroundStyle(Theme.textMuted)
            }
        }
    }
}

struct SubjectDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var subject: Subject
    @State private var addingCard = false
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmDelete = false

    var body: some View {
        let records = subject.sessions.map(\.record)
        let now = Date.now
        let days = StudyStats.lastDays(7, endingAt: now, records)
        let due = subject.cards.filter { $0.dueAt <= now }
        List {
            Section {
                HStack(spacing: Theme.spaceS) {
                    StatTile(title: loc("Today"), value: Format.minutes(seconds: StudyStats.seconds(onDay: DayKey.key(for: now), records)))
                    StatTile(title: loc("This week"), value: Format.minutes(seconds: StudyStats.weekSeconds(now: now, records)))
                }
                HStack(spacing: Theme.spaceS) {
                    StatTile(title: loc("Streak"), value: loc("%lld days", StudyStats.streak(now: now, records)))
                    StatTile(title: loc("Total"), value: Format.minutes(seconds: StudyStats.totalSeconds(records)))
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            Section(loc("Last 7 days")) {
                Chart(days) { day in
                    BarMark(x: .value(loc("Day"), day.date, unit: .day),
                            y: .value(loc("Minutes"), day.seconds / 60))
                        .foregroundStyle(Theme.accent)
                        .cornerRadius(4)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow))
                    }
                }
                .frame(height: 160)
                .accessibilityLabel(loc("Minutes per day for the last 7 days"))
            }
            .listRowBackground(Theme.surface)

            Section(loc("Review cards")) {
                if !due.isEmpty {
                    NavigationLink {
                        ReviewView(subjectID: subject.id)
                    } label: {
                        Label(loc("Review %lld due cards", due.count), systemImage: "play.fill").foregroundStyle(Theme.accent)
                    }
                }
                Button { addingCard = true } label: { Label(loc("Add card"), systemImage: "plus") }
                    .tint(Theme.accent)
                ForEach(subject.cards.sorted { $0.createdAt < $1.createdAt }) { card in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.front).foregroundStyle(Theme.text)
                        Text(loc("Next review: %@", card.dueAt.formatted(date: .abbreviated, time: .omitted)))
                            .font(.caption).foregroundStyle(Theme.textMuted)
                    }
                }
                .onDelete { offsets in
                    let sorted = subject.cards.sorted { $0.createdAt < $1.createdAt }
                    for i in offsets { context.delete(sorted[i]) }
                    try? context.save()
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                Button(loc("Rename")) {
                    newName = subject.name
                    renaming = true
                }
                Button(loc("Archive subject")) {
                    subject.archived = true
                    try? context.save()
                    dismiss()
                }
                Button(loc("Delete subject"), role: .destructive) { confirmDelete = true }
            }
            .listRowBackground(Theme.surface)
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle(subject.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $addingCard) { AddCardSheet(subject: subject) }
        .alert(loc("Rename subject"), isPresented: $renaming) {
            TextField(loc("Subject name"), text: $newName)
            Button(loc("Save")) {
                let name = String(newName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
                if !name.isEmpty { subject.name = name; try? context.save() }
            }
            Button(loc("Cancel"), role: .cancel) {}
        }
        .confirmationDialog(loc("Delete this subject?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(loc("Delete subject"), role: .destructive) {
                context.delete(subject)
                try? context.save()
                dismiss()
            }
        } message: {
            Text(loc("Its review cards are deleted. Your focus history is kept without a subject."))
        }
    }
}

struct AddCardSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let subject: Subject
    @State private var front = ""
    @State private var back = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(loc("Question")) {
                    TextField(loc("Front of the card"), text: $front, axis: .vertical).lineLimit(1...4)
                }
                Section(loc("Answer")) {
                    TextField(loc("Back of the card"), text: $back, axis: .vertical).lineLimit(1...6)
                }
            }
            .navigationTitle(loc("New card"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(loc("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(loc("Save")) {
                        context.insert(ReviewCard(subject: subject, front: front.trimmingCharacters(in: .whitespacesAndNewlines),
                                                  back: back.trimmingCharacters(in: .whitespacesAndNewlines)))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(front.trimmingCharacters(in: .whitespaces).isEmpty || back.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ReviewCard.dueAt) private var cards: [ReviewCard]
    let subjectID: UUID?
    @State private var showingAnswer = false
    @State private var reviewed = 0

    private var queue: [ReviewCard] {
        let now = Date.now
        return cards.filter { $0.dueAt <= now && (subjectID == nil || $0.subject?.id == subjectID) }
    }

    var body: some View {
        VStack(spacing: Theme.spaceL) {
            if let card = queue.first {
                Text(loc("%lld left", queue.count)).font(.subheadline).foregroundStyle(Theme.textMuted)
                Card {
                    if let s = card.subject {
                        HStack(spacing: Theme.spaceXS) {
                            SubjectDot(colorIndex: s.colorIndex)
                            Text(s.name).font(.caption).foregroundStyle(Theme.textMuted)
                        }
                    }
                    Text(card.front).font(.title2.weight(.semibold)).foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
                    if showingAnswer {
                        Divider()
                        Text(card.back).font(.title3).foregroundStyle(Theme.text)
                            .accessibilityIdentifier("cardAnswer")
                    }
                }
                Spacer()
                if showingAnswer {
                    HStack(spacing: Theme.spaceS) {
                        gradeButton(loc("Again"), .again, card)
                        gradeButton(loc("Hard"), .hard, card)
                        gradeButton(loc("Good"), .good, card)
                        gradeButton(loc("Easy"), .easy, card)
                    }
                } else {
                    Button(loc("Show answer")) { showingAnswer = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("showAnswer")
                }
            } else {
                EmptyStateView(symbol: "checkmark.seal", title: loc("All caught up"),
                               message: reviewed > 0 ? loc("You reviewed %lld cards. See you tomorrow.", reviewed) : loc("No cards are due right now."))
            }
        }
        .padding(Theme.spaceL)
        .appBackground()
        .navigationTitle(loc("Review"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func gradeButton(_ title: String, _ grade: ReviewGrade, _ card: ReviewCard) -> some View {
        Button(title) {
            card.apply(grade)
            try? context.save()
            reviewed += 1
            showingAnswer = false
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("grade-\(grade.rawValue)")
    }
}
