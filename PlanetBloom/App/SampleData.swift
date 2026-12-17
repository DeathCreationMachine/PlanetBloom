#if DEBUG
import Foundation
import SwiftData

/// Demo content for UI tests and App Store screenshots (debug builds only).
enum SampleData {
    @MainActor
    @discardableResult
    static func seed(into context: ModelContext, scenario: String, now: Date = .now) -> [Subject] {
        guard scenario != "empty", scenario != "onboarding" else { return [] }
        let ar = isArabicUI
        let names = ar ? ["رياضيات", "فيزياء", "لغة إنجليزية", "كيمياء"] : ["Mathematics", "Physics", "English", "Chemistry"]
        let subjects = names.enumerated().map { i, name in
            Subject(name: name, colorIndex: i, createdAt: now.addingTimeInterval(Double(i - 100) * 86_400))
        }
        subjects.forEach { context.insert($0) }

        // About two weeks of sessions, with a streak up to today. Most grow Verdant, some Ocean.
        let calendar = Calendar.current
        var inserted: [FocusSession] = []
        for day in 0..<16 where day != 9 {
            let perDay = day == 0 ? 2 : 1 + (day * 7) % 3
            for n in 0..<perDay {
                let subject = subjects[(day + n) % subjects.count]
                let minutes = [25, 50, 45, 90, 30][(day + n) % 5]
                var end = calendar.date(byAdding: .day, value: -day, to: calendar.startOfDay(for: now))!
                    .addingTimeInterval(Double(9 + n * 3) * 3600 + Double(minutes * 60))
                // Early in the morning today's sessions would lie in the future: put them just before now.
                if day == 0, end >= now { end = now.addingTimeInterval(-Double(30 + n * 60) * 60) }
                guard end < now else { continue }
                let session = FocusSession(subject: subject, startedAt: end.addingTimeInterval(Double(-minutes * 60)), endedAt: end,
                                           focusSeconds: minutes * 60, plannedSeconds: minutes * 60, completed: (day + n) % 7 != 3, prayerPauses: n,
                                           planetID: day % 4 == 1 ? PlanetID.ocean.rawValue : PlanetID.verdant.rawValue)
                context.insert(session)
                inserted.append(session)
            }
        }

        seedGarden(into: context, sessions: inserted)

        let today = DayKey.key(for: now)
        let tasks = ar
            ? ["حل تمارين الفصل الثالث", "مراجعة قوانين الحركة", "قراءة النص الإنجليزي", "تلخيص درس الأحماض", "حل اختبار تجريبي", "تجهيز بطاقات المراجعة", "مراجعة الواجب", "قراءة الفصل الرابع", "حفظ المفردات الجديدة", "إعادة حل الأسئلة الخاطئة", "تنظيم الملخصات", "الاستعداد لاختبار الغد"]
            : ["Solve chapter 3 exercises", "Review the laws of motion", "Read the English passage", "Summarise the acids lesson", "Take a practice test", "Prepare review cards", "Check the homework", "Read chapter 4", "Learn the new vocabulary", "Redo the questions I missed", "Organise my notes", "Get ready for tomorrow's test"]
        for (i, title) in tasks.enumerated() {
            let task = PlannerTask(title: title, dayKey: today, order: Double(i), subjectID: subjects[i % subjects.count].id)
            task.isDone = i < 3
            context.insert(task)
        }

        let cards: [(String, String)] = ar
            ? [("مشتقة sin(x)", "cos(x)"), ("قانون نيوتن الثاني", "القوة = الكتلة × التسارع"), ("الرقم الهيدروجيني للماء النقي", "7"), ("وحدة قياس الشغل", "الجول"), ("تكامل 1/x", "ln|x| + C"), ("سرعة الضوء", "300,000 كم/ث تقريبًا")]
            : [("Derivative of sin(x)", "cos(x)"), ("Newton's second law", "Force = mass × acceleration"), ("pH of pure water", "7"), ("Unit of work", "The joule"), ("Integral of 1/x", "ln|x| + C"), ("Speed of light", "About 300,000 km/s")]
        for (i, card) in cards.enumerated() {
            let subject = subjects[[0, 1, 3, 1, 0, 1][i]]
            context.insert(ReviewCard(subject: subject, front: card.0, back: card.1, dueAt: now.addingTimeInterval(i < 4 ? -3600 : 86_400 * 3)))
        }
        try? context.save()
        return subjects
    }

    /// Plants at a mix of growth stages: each is planted just before enough recent focus to reach
    /// roughly the wanted minutes, so the garden looks the same whatever time the tests run.
    @MainActor
    private static func seedGarden(into context: ModelContext, sessions: [FocusSession]) {
        let recent = sessions.sorted { $0.endedAt > $1.endedAt }
        func plantedAt(afterFocusMinutes minutes: Int) -> Date {
            guard minutes > 0, let latest = recent.first else { return (recent.first?.endedAt ?? .now).addingTimeInterval(60) }
            var sum = 0
            for s in recent {
                sum += s.focusSeconds / 60
                if sum >= minutes { return s.endedAt.addingTimeInterval(-1) }
            }
            return latest.endedAt.addingTimeInterval(-86_400 * 30)
        }
        let verdant: [(Int, PlantKind, Int)] = [
            (0, .roseRed, 999), (1, .tomato, 999), (2, .palm, 95), (4, .strawberry, 999), (5, .sunflower, 25),
            (6, .apple, 30), (7, .tulip, 999), (9, .watermelon, 40), (11, .carrot, 0)
        ]
        for (slot, kind, minutes) in verdant {
            context.insert(GardenPlot(planet: .verdant, slot: slot, kind: kind, plantedAt: plantedAt(afterFocusMinutes: minutes)))
        }
        let ocean: [(Int, PlantKind, Int)] = [(0, .orange, 999), (1, .rosePink, 999), (4, .grapes, 40)]
        for (slot, kind, minutes) in ocean {
            context.insert(GardenPlot(planet: .ocean, slot: slot, kind: kind, plantedAt: plantedAt(afterFocusMinutes: minutes)))
        }
    }
}
#endif
