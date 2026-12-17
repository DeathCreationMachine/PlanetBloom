import SwiftData
import SwiftUI

struct FocusView: View {
    @Environment(FocusController.self) private var focus
    @AppStorage(SettingsKey.haptics) private var haptics = true

    var body: some View {
        @Bindable var focus = focus
        NavigationStack {
            Group {
                if focus.isActive, let engine = focus.engine {
                    ActiveSessionView(engine: engine)
                } else {
                    SessionSetupView()
                }
            }
            .appBackground()
            .navigationTitle(loc("Focus"))
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: focus.feedback) { _, _ in haptics }
        .sheet(item: $focus.finished) { summary in
            FinishedSheet(summary: summary)
                .presentationDetents([.medium])
        }
    }
}

// MARK: Setup

struct SessionSetupView: View {
    @Environment(FocusController.self) private var focus
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Subject> { !$0.archived }, sort: \Subject.createdAt) private var subjects: [Subject]
    @AppStorage(SettingsKey.defaultFocusMinutes) private var minutes = 50
    @AppStorage(SettingsKey.defaultBreakMinutes) private var breakMinutes = 5
    @AppStorage(SettingsKey.selectedSubjectID) private var selectedSubjectID = ""
    @AppStorage(SettingsKey.sound) private var sound = FocusSound.off.rawValue
    @AppStorage(SettingsKey.soundVolume) private var volume = 0.6
    @AppStorage(SettingsKey.autoPause) private var autoPause = true
    @AppStorage(SettingsKey.cityID) private var cityID = "riyadh"
    @AppStorage(SettingsKey.locationMode) private var locationMode = "city"
    @State private var breaks: Int?

    private var breakCount: Int { breaks ?? SessionPlan.suggestedBreaks(forFocusMinutes: minutes) }
    private var plan: SessionPlan { SessionPlan(focusMinutes: minutes, breaks: breakCount, breakMinutes: breakMinutes) }
    private var selectedSubject: Subject? { subjects.first { $0.id.uuidString == selectedSubjectID } }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spaceL) {
                GrowingCard(focusMinutes: minutes)
                subjectCard
                durationCard
                breaksCard
                prayerCard
                soundCard
                Button {
                    focus.start(plan: plan, subject: selectedSubject)
                } label: {
                    Label(loc("Start session"), systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("startSession")
            }
            .padding(Theme.spaceL)
        }
    }

    private var subjectCard: some View {
        Card {
            Text(loc("Subject")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textMuted)
            Menu {
                Button(loc("No subject")) { selectedSubjectID = "" }
                ForEach(subjects) { subject in
                    Button(subject.name) { selectedSubjectID = subject.id.uuidString }
                }
            } label: {
                HStack {
                    if let s = selectedSubject { SubjectDot(colorIndex: s.colorIndex) }
                    Text(selectedSubject?.name ?? loc("No subject"))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").foregroundStyle(Theme.textMuted)
                }
                .padding(.vertical, Theme.spaceXS)
            }
            .accessibilityIdentifier("subjectPicker")
            if subjects.isEmpty {
                Text(loc("Add subjects in the Subjects tab to track time per subject."))
                    .font(.footnote).foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var durationCard: some View {
        Card {
            HStack {
                Text(loc("Focus time")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textMuted)
                Spacer()
                Text(Format.minutes(seconds: minutes * 60))
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("focusMinutes")
            }
            Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int($0); breaks = nil }),
                   in: Double(SessionPlan.focusRange.lowerBound)...Double(SessionPlan.focusRange.upperBound), step: 5)
                .tint(Theme.accent)
                .accessibilityLabel(loc("Focus time"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.spaceS) {
                    ForEach([25, 50, 90, 120, 180], id: \.self) { m in
                        Button(Format.minutes(seconds: m * 60)) {
                            minutes = m
                            breaks = nil
                        }
                        .buttonStyle(.bordered)
                        .tint(m == minutes ? Theme.accent : Theme.textMuted)
                    }
                }
            }
        }
    }

    private var breaksCard: some View {
        Card {
            Stepper(value: Binding(get: { breakCount }, set: { breaks = $0 }), in: SessionPlan.breakCountRange) {
                HStack {
                    Text(loc("Breaks"))
                    Spacer()
                    Text(breakCount.formatted()).monospacedDigit().foregroundStyle(Theme.textMuted)
                }
            }
            Stepper(value: $breakMinutes, in: SessionPlan.breakLengthRange) {
                HStack {
                    Text(loc("Break length"))
                    Spacer()
                    Text(Format.minutes(seconds: breakMinutes * 60)).monospacedDigit().foregroundStyle(Theme.textMuted)
                }
            }
            Text(planSummary).font(.footnote).foregroundStyle(Theme.textMuted)
        }
    }

    private var planSummary: String {
        let block = plan.segments.first?.seconds ?? 0
        if plan.breaks == 0 { return loc("One block of %@, no breaks.", Format.minutes(seconds: block)) }
        return loc("%lld blocks of about %@, with %lld breaks of %@.", plan.focusBlocks, Format.minutes(seconds: block), plan.breaks, Format.minutes(seconds: plan.breakMinutes * 60))
    }

    private var prayerCard: some View {
        Card {
            HStack(spacing: Theme.spaceM) {
                Image(systemName: "moon.stars.fill").foregroundStyle(Theme.accentGradient).font(.title2)
                TimelineView(.everyMinute) { ctx in
                    let next = PrayerSchedule.next(after: ctx.date, in: PrayerSettings.adhans(around: ctx.date))
                    VStack(alignment: .leading, spacing: 2) {
                        if let next {
                            Text(loc("Next adhan: %@ at %@", next.prayer.localizedName, Format.time(next.time)))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        }
                        Text(autoPause ? loc("Your session pauses at the adhan, prayer time is not counted.") : loc("Automatic prayer pause is off."))
                            .font(.footnote).foregroundStyle(Theme.textMuted)
                        Text(loc("Umm al-Qura times for %@", PrayerSettings.placeName()))
                            .font(.footnote).foregroundStyle(Theme.textMuted)
                    }
                    .id("\(cityID)-\(locationMode)")
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("prayerInfo")
        }
    }

    private var soundCard: some View {
        Card {
            Text(loc("Focus sound")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textMuted)
            SoundPicker(sound: $sound, volume: $volume)
        }
        .accessibilityIdentifier("soundCard")
    }
}

// MARK: Running

struct ActiveSessionView: View {
    @Environment(FocusController.self) private var focus
    @AppStorage(SettingsKey.selectedPlanet) private var planetRaw = PlanetID.verdant.rawValue
    let engine: FocusEngine
    @State private var confirmStop = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            ScrollView {
                VStack(spacing: Theme.spaceXL) {
                    if !focus.subjectName.isEmpty {
                        Text(focus.subjectName).font(.headline).foregroundStyle(Theme.textMuted).lineLimit(1)
                    }
                    if case let .prayer(prayer, _) = engine.phase {
                        PrayerPauseCard(prayer: prayer, resumeAt: engine.prayerResumeDate, now: ctx.date)
                    } else {
                        ring(now: ctx.date)
                    }
                    stats(now: ctx.date)
                    controls
                }
                .padding(Theme.spaceL)
            }
        }
        .confirmationDialog(loc("End this session?"), isPresented: $confirmStop, titleVisibility: .visible) {
            Button(loc("End session"), role: .destructive) { focus.stop() }
            Button(loc("Keep going"), role: .cancel) {}
        } message: {
            Text(loc("Time you already focused is saved and still grows your garden, but only finished sessions add a star to your planet."))
        }
    }

    private func ring(now: Date) -> some View {
        let total = Double(engine.currentSegment?.seconds ?? 1)
        let remaining = engine.remaining(at: now)
        let progress = total > 0 ? 1 - remaining / total : 1
        let isRest = engine.currentSegment?.kind == .rest
        let ringColors: [Color] = isRest ? [Theme.rgb(0x2EC4A0), Theme.rgb(0x8EF07A), Theme.rgb(0x2EC4A0)]
                                         : [Theme.accent, Theme.rgb(0xFF6FB5), Theme.rgb(0xFFB020), Theme.accent]
        return ZStack {
            Circle().fill(Theme.surface).shadow(color: Theme.accent.opacity(0.15), radius: 20, y: 8)
            Circle().stroke(Theme.border.opacity(0.8), lineWidth: 16)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(AngularGradient(colors: ringColors, center: .center), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            VStack(spacing: Theme.spaceXS) {
                Image(PlanetID(stored: planetRaw).imageName).resizable().scaledToFit().frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text(phaseTitle).font(.headline).foregroundStyle(Theme.textMuted)
                Text(Format.clock(remaining))
                    .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.text)
                    .accessibilityIdentifier("sessionTimer")
                if engine.phase == .paused {
                    Text(loc("Paused")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.danger)
                }
            }
        }
        .frame(width: 280, height: 280)
        .accessibilityElement(children: .combine)
    }

    private var phaseTitle: String {
        engine.currentSegment?.kind == .rest ? loc("Break") : loc("Focus %lld of %lld", engine.focusBlockNumber, engine.plan.focusBlocks)
    }

    private func stats(now: Date) -> some View {
        VStack(spacing: Theme.spaceS) {
            HStack(spacing: Theme.spaceS) {
                StatTile(title: loc("Focused so far"), value: Format.minutes(seconds: Int(engine.focused(at: now))))
                StatTile(title: loc("Planned"), value: Format.minutes(seconds: engine.plannedFocusSeconds))
            }
            if engine.autoPauseForPrayer, let next = focus.nextAdhan(after: now) {
                Label(loc("Pauses for %@ at %@", next.prayer.localizedName, Format.time(next.time)), systemImage: "moon.stars")
                    .font(.footnote).foregroundStyle(Theme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: Theme.spaceM) {
            if case .prayer = engine.phase {
                Button(loc("Done praying, continue")) { focus.donePraying() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("donePraying")
            } else {
                Button {
                    focus.togglePause()
                } label: {
                    Label(engine.phase == .paused ? loc("Resume") : loc("Pause"), systemImage: engine.phase == .paused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("pauseResume")
                if engine.currentSegment?.kind == .rest, engine.phase == .running {
                    Button(loc("Skip break")) { focus.skipBreak() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            Button(loc("End session"), role: .destructive) { confirmStop = true }
                .foregroundStyle(Theme.danger)
                .padding(.top, Theme.spaceS)
                .accessibilityIdentifier("endSession")
        }
    }
}

struct PrayerPauseCard: View {
    let prayer: PrayerName
    let resumeAt: Date?
    let now: Date

    var body: some View {
        VStack(spacing: Theme.spaceM) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.link)
                .accessibilityHidden(true)
            Text(loc("Time for %@ prayer", prayer.localizedName))
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.starlight)
                .multilineTextAlignment(.center)
            Text(loc("Your session is paused. Prayer time does not count against your breaks."))
                .font(.subheadline)
                .foregroundStyle(Theme.skyMuted)
                .multilineTextAlignment(.center)
            if let resumeAt {
                Text(loc("Resumes in %@", Format.clock(resumeAt.timeIntervalSince(now))))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(Theme.link)
            }
        }
        .padding(Theme.spaceXL)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [Theme.stageTop, Theme.stageMid], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prayerCard")
    }
}

// MARK: Finished

struct FinishedSheet: View {
    @Environment(FocusController.self) private var focus
    @Environment(\.dismiss) private var dismiss
    let summary: FinishedSummary
    @State private var note = ""

    var body: some View {
        VStack(spacing: Theme.spaceL) {
            ZStack {
                if summary.completed { CelebrationBurst() }
                Image(summary.planet.imageName).resizable().scaledToFit().frame(width: 96, height: 96)
                    .shadow(color: summary.planet.glow.1.opacity(0.5), radius: 12)
            }
            .frame(height: 110)
            .accessibilityHidden(true)
            Text(summary.completed ? loc("Session complete") : loc("Session saved"))
                .font(.title2.weight(.bold)).fontDesign(.rounded)
            Text(summary.completed ? loc("%@ of focus. A new star joins %@.", Format.minutes(seconds: summary.focusSeconds), summary.planet.name)
                                   : loc("%@ of focus saved.", Format.minutes(seconds: summary.focusSeconds)))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textMuted)
            if summary.coins > 0 {
                CoinBadge(amount: summary.coins, prefix: "+")
            }
            TextField(loc("Session note (optional)"), text: $note, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
            Button(loc("Done")) {
                if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { focus.saveNote(note, for: summary.id) }
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Theme.spaceXL)
    }
}
