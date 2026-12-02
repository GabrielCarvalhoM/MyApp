import Foundation

/// 11b "Quando você quer começar?" (#178 A): the three choices, the days "Escolher data" offers and the day the plan starts. The limits are
/// the engine's and the Founder's window (`OnboardingDraft.startIssue`); nothing is decided here that the engine would decide.
extension OnboardingViewModel {
    /// One row of 11b: the choice, its day (nil for "Escolher data" before a day is picked) and why it cannot be chosen, if it cannot.
    struct StartOption: Equatable, Identifiable {
        let choice: StartChoice
        let day: String?
        let issue: StartIssue?
        var id: String { choice.rawValue }
        var available: Bool { issue == nil }
    }

    /// The plan's first day, as the athlete chose it on 11b; nil until then.
    var startDay: String? { draft.startDay(today: today) }

    /// Why the chosen start cannot be sent (nil when it can, or when nothing is chosen yet).
    var startIssue: StartIssue? { startDay.flatMap { draft.startIssue($0, today: today) } }

    /// The days "Escolher data" offers (today to +28, each one the race accepts).
    var startWindow: [String] { draft.startWindow(today: today) }

    /// "Hoje", "Próxima segunda-feira", "Escolher data". "Escolher data" is unavailable only when no day of the window holds the race.
    var startOptions: [StartOption] {
        let t = today, monday = OnboardingDraft.nextMonday(after: t)
        let custom = draft.startChoice == .custom ? draft.startCustomDay : nil
        return [
            StartOption(choice: .today, day: t, issue: draft.startIssue(t, today: t)),
            StartOption(choice: .nextMonday, day: monday, issue: monday.map { draft.startIssue($0, today: t) } ?? .past),
            StartOption(choice: .custom, day: custom, issue: startWindow.isEmpty ? .raceTooClose : nil),
        ]
    }

    /// A tap on a row of 11b. An unavailable row does nothing; "Escolher data" opens the calendar with the day already picked, if any.
    func chooseStart(_ choice: StartChoice) {
        guard phase == .form, step == .startDate, let option = startOptions.first(where: { $0.choice == choice }), option.available else { return }
        draft.pickStart(choice, day: choice == .custom ? draft.startCustomDay.flatMap { startWindow.contains($0) ? $0 : nil } : nil)
        persist()
    }

    /// A day tapped on the calendar of "Escolher data": only a day of the window.
    func pickStartDay(_ day: String) {
        guard phase == .form, step == .startDate, startWindow.contains(day) else { return }
        draft.pickStart(.custom, day: day)
        persist()
    }
}
