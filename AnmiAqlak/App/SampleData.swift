#if DEBUG
import Foundation
import SwiftData

/// Demo content for UI tests and App Store screenshots (debug builds only).
enum SampleData {
    @MainActor
    @discardableResult
    static func seed(into context: ModelContext, scenario: String, now: Date = .now) -> [Subject] {
        guard scenario != "empty" else { return [] }
        let ar = isArabicUI
        let names = ar ? ["رياضيات", "فيزياء", "لغة إنجليزية", "كيمياء"] : ["Mathematics", "Physics", "English", "Chemistry"]
        let subjects = names.enumerated().map { i, name in
            Subject(name: name, colorIndex: i, createdAt: now.addingTimeInterval(Double(i - 100) * 86_400))
        }
        subjects.forEach { context.insert($0) }

        // About two weeks of sessions, with a streak up to today.
        let calendar = Calendar.current
        for day in 0..<16 where day != 9 {
            let perDay = day == 0 ? 2 : 1 + (day * 7) % 3
            for n in 0..<perDay {
                let subject = subjects[(day + n) % subjects.count]
                let minutes = [25, 50, 45, 90, 30][(day + n) % 5]
                let end = calendar.date(byAdding: .day, value: -day, to: calendar.startOfDay(for: now))!
                    .addingTimeInterval(Double(9 + n * 3) * 3600 + Double(minutes * 60))
                guard end < now else { continue }
                context.insert(FocusSession(subject: subject, startedAt: end.addingTimeInterval(Double(-minutes * 60)), endedAt: end,
                                            focusSeconds: minutes * 60, plannedSeconds: minutes * 60, completed: (day + n) % 7 != 3, prayerPauses: n))
            }
        }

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
}
#endif
