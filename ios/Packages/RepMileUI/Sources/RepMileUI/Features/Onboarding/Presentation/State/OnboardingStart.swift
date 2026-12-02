import Foundation

/// 11b "Quando você quer começar?" (Founder #178 A, exploration `1761:187` / `1761:399`): the athlete picks the plan's first day. Nothing is
/// preselected; the choice is kept as the athlete meant it ("Hoje" is the day the plan is built, "Próxima segunda-feira" the Monday after it),
/// a picked day as that day.
enum StartChoice: String, Codable, CaseIterable, Sendable {
    case today, nextMonday, custom
}

/// Why a start day cannot be sent. The limits are the engine's (`r6-intake.mjs`: `startDate >= asOf`; a 5 km, 10 km or half marathon at least
/// 7 days after the start and inside `weeks × 7` days, weeks ≤ 16) plus the Founder's initial window (#178: today to +28 days, a UX policy, not a
/// training rule) and the race itself (never a start on or after the race day).
enum StartIssue: Equatable, Sendable {
    /// Before today (a picked day the athlete resumed after it passed).
    case past
    /// After today + `OnboardingDraft.startWindowDays`.
    case beyondWindow
    /// On or after the race, or under 7 days before a 5 km, 10 km or half marathon.
    case raceTooClose
    /// The race falls beyond the longest plan from this start.
    case raceBeyondPlan
}

extension OnboardingDraft {
    /// #178: "Escolher data" offers today to today + 28 days (initial UX policy).
    static let startWindowDays = 28

    /// The day `n` days after a plan-local day.
    static func add(_ n: Int, to day: String) -> String? {
        guard let d = Fmt.day(day), let x = Fmt.calendar.date(byAdding: .day, value: n, to: d) else { return nil }
        return Fmt.dayString(x)
    }

    /// The Monday strictly after `today` ("Próxima segunda-feira": on a Monday, the one a week later).
    static func nextMonday(after today: String) -> String? {
        guard let w = weekday(today) else { return nil }
        return add(7 - w, to: today)
    }

    /// 0 = Monday … 6 = Sunday (the app's day convention, 09 Sua semana) of a plan-local day.
    static func weekday(_ day: String) -> Int? {
        guard let d = Fmt.day(day) else { return nil }
        return (Fmt.calendar.component(.weekday, from: d) + 5) % 7
    }

    /// The engine dates a session `startDate + week × 7 + day` (`r6-program.mjs`, `onDate`): its `day` counts from the plan's first day, not
    /// from Monday. The athlete's weekdays are turned into that count so every session falls on the weekday the athlete chose, whatever the
    /// start (replay `results/i178-start-date/scratch/i178-start-date-replay.mjs`). A Monday start changes nothing.
    static func engineDay(_ weekday: Int, start: String) -> Int? {
        guard let s = Self.weekday(start) else { return nil }
        return (weekday - s + 7) % 7
    }

    /// Whether `start` can be sent with this draft's race, `today` being the device's day. nil = it can.
    func startIssue(_ start: String, today: String) -> StartIssue? {
        guard let fromToday = Self.days(from: today, to: start) else { return .past }
        if fromToday < 0 { return .past }
        if fromToday > Self.startWindowDays { return .beyondWindow }
        guard let race = raceDay else { return nil }
        guard let gap = Self.days(from: start, to: race) else { return .raceTooClose }
        // The marathon exception (D04): closer than 7 days is the preparatory plan, never an error; but never on or after the race day.
        if gap <= 0 || (gap < Self.minimumDaysToRace && runAim?.race != .marathon) { return .raceTooClose }
        if Self.planWeeks(start: start, race: race) == nil { return .raceBeyondPlan }
        return nil
    }

    /// The day the athlete's choice names, `today` being the device's day (nil until a choice, or a picked day, exists).
    func startDay(today: String) -> String? {
        switch startChoice {
        case .today: today
        case .nextMonday: Self.nextMonday(after: today)
        case .custom: startCustomDay
        case nil: nil
        }
    }

    /// The days "Escolher data" offers: today to today + 28, each one the race accepts.
    func startWindow(today: String) -> [String] {
        (0...Self.startWindowDays).compactMap { Self.add($0, to: today) }.filter { startIssue($0, today: today) == nil }
    }

    /// 11b: a choice, or a picked day. "Escolher data" keeps its day; another choice drops it.
    mutating func pickStart(_ start: StartChoice, day: String? = nil) {
        startChoice = start
        startCustomDay = start == .custom ? day : nil
    }
}
