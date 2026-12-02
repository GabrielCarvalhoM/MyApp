import CoachingPresentation
import Foundation
import Observation

/// The onboarding flow (Figma 10): which screen is shown, what may continue, the one write (`CoachingWriting.onboard`) and the screen the
/// engine's answer leads to (`planOutcome`, never decided here). The view renders `phase` / `step` and forwards the answers to `draft`.
@Observable @MainActor
final class OnboardingViewModel {
    enum Phase: Equatable {
        /// `838:3918` "Continue de onde parou": unsent answers were found on this iPhone.
        case resume
        case form
        /// 30 "Montando seu plano": the write is in flight (one at a time).
        case building
        /// 31 Plano pronto, 33 Assinar (build de teste, D18 A), then 34 Primeira semana.
        case ready
        case subscribe
        case firstWeek
        case outcome(Outcome)
    }
    /// The engine's answer, as the Figma draws it.
    enum Outcome: Equatable {
        case outsideScope(OutsideScope)   // `838:4053`, with the engine's scope (QRE P3-7)
        case heldForSafety                // `838:3689`
        case missingAnswer([String])      // `838:4011`, with the engine's missing inputs
        case notBuilt                     // `838:3972`: INVALID_INPUT and operational failures (engineering decision D27/D23, 27/11)
    }
    enum Sheet: String, Identifiable { case confirmCare, account; var id: String { rawValue } }

    private(set) var phase: Phase
    private(set) var step: OnboardingStep
    var sheet: Sheet?
    var draft = OnboardingDraft()
    /// Founder #120 items 5 and 6: a question opened from 29 or from an engine outcome returns to 29 when answered, never through the
    /// rest of the onboarding (only a question the change newly opened is asked on the way).
    private(set) var returnTo: OnboardingStep?
    /// Debug captures only (`-onboardingPhase buildingProgress`): the rows of 30 already done. Always nil in release.
    private(set) var debugBuildingShown: Int?

    private let writer: CoachingWriting
    private let store: OnboardingStoring
    private let athleteId: String
    private let now: () -> Date
    init(writer: CoachingWriting, store: OnboardingStoring, athleteId: String = "synthetic-athlete", now: @escaping () -> Date = Date.init) {
        self.writer = writer; self.store = store; self.athleteId = athleteId; self.now = now
        let saved = store.load()
        if saved?.heldForSafety == true {
            // SSCTR C4: after CLINICAL_HUMAN_REQUIRED the athlete resumes on "Retido por segurança", never on an editable form that could
            // be sent again with other answers. The readiness-declaration path (D24) is what lifts it, not a new onboarding.
            draft = saved?.draft ?? OnboardingDraft(); step = .dataUse; phase = .outcome(.heldForSafety)
        } else if let d = saved?.draft, let s = saved?.step, s != .opening {
            draft = d; step = s; phase = .resume
        } else {
            step = .opening; phase = .form
        }
    }

    // MARK: flow

    var flow: [OnboardingStep] { OnboardingStep.flow(for: draft) }

    var today: String { Fmt.deviceDay(now()) }

    /// The start the request carries: the one chosen on 11b. With a clinical sign marked and no start chosen yet, today: the engine screens
    /// the sign before any other field and builds no plan (CCP-ONB-1 §X.1, QRE #169 P1), so this day never becomes a plan's start.
    var sendStart: String? { startDay ?? (draft.eligibility.statesAClinicalFlag ? today : nil) }

    /// 04 `838:3864`: no start the athlete can choose on 11b (today to +28 days) holds the race within the longest plan.
    var raceBeyondPlan: Bool { draft.raceDay != nil && !raceTooClose && raceStart == nil }
    /// 04 `1491:8266`: even a plan starting today is too close (under 7 days for a 5 km, 10 km or half marathon; the marathon exception:
    /// preparatory plan), or the race day has passed.
    var raceTooClose: Bool {
        guard draft.raceDay != nil, let issue = draft.startIssue(today, today: today) else { return false }
        return issue == .raceTooClose
    }
    var planWeeks: Int? { raceStart.flatMap { s in draft.raceDay.flatMap { OnboardingDraft.planWeeks(start: s, race: $0) } } }
    /// #159: "N semanas até lá" (04, 08): the week that holds the race, from the start the athlete chose (before 11b, the earliest start that
    /// holds the race); only while the race fits a plan.
    var weeksToRace: Int? { raceStart.flatMap { s in draft.raceDay.flatMap { OnboardingDraft.raceWeek(start: s, race: $0) } } }

    /// The start the race is read from: the athlete's own (11b) when it holds the race, else the earliest day of 11b's window that does.
    var raceStart: String? {
        if let s = startDay, draft.startIssue(s, today: today) == nil { return s }
        return draft.startWindow(today: today).first
    }

    /// How full the current stage's segment is, 0…1 (a respiro closes it).
    var stageProgress: Double {
        let inStage = flow.filter { $0.stage == step.stage }
        guard let i = inStage.firstIndex(of: step) else { return 0 }
        return step.isRespiro ? 1 : Double(i + 1) / Double(inStage.count + 1)
    }

    var holds: [BuildHold] { draft.holds }

    var canContinue: Bool {
        switch step {
        case .raceDate: draft.answered(.raceDate) && !raceBeyondPlan && !raceTooClose
        case .startDate: startDay != nil && startIssue == nil
        // QRE P3-6: "Montar meu plano" opens only when the request can actually be built.
        case .dataUse: phase == .form && buildable
        default: draft.answered(step)
        }
    }

    /// The request is complete, no decision holds it, its race day is still one a plan can hold (QRE P3-2: a draft resumed days later can
    /// have a race that is now too close, past or beyond 16 weeks) and the chosen start is still one the engine accepts (#178). QRE #169 P1:
    /// a clinical sign marked is never held by the race day or the start: the engine screens the sign first (CCP-ONB-1 §X.1).
    var buildable: Bool {
        guard draft.eligibility.statesAClinicalFlag || (!raceDateProblem && startIssue == nil), let start = sendStart,
              case .ready = draft.build(athleteId: athleteId, today: today, startDate: start) else { return false }
        return true
    }

    /// The race day picked fails D04 or the 16-week limit from today's start (`1491:8266`, `838:3864`).
    var raceDateProblem: Bool { draft.raceDay != nil && (raceTooClose || raceBeyondPlan) }

    private var isHeldForSafety: Bool { store.load()?.heldForSafety == true }

    func next() {
        guard phase == .form, step != .dataUse, canContinue else { return }
        // 27b: a clinical sign marked is confirmed before continuing (`838:4148`).
        if step == .care, draft.care.contains(where: \.isClinical), sheet != .confirmCare { sheet = .confirmCare; return }
        advance()
    }

    /// 27b "Confirmar resposta".
    func confirmCare() { guard sheet == .confirmCare else { return }; sheet = nil; advance() }

    private func advance() {
        let f = flow
        guard let i = f.firstIndex(of: step), f.indices.contains(i + 1) else { return }
        if let target = returnTo {
            // A start the new race no longer accepts is asked again on the way (#178).
            let open = f[(i + 1)...].first { !$0.isRespiro && (!draft.answered($0) || ($0 == .startDate && startIssue != nil)) && $0 != target }
            step = open ?? target
            if open == nil { returnTo = nil }
        } else {
            step = f[i + 1]
        }
        persist()
    }

    /// #120 item 5 (`1652:2723`): the hold whose specific reason the Figma draws on 29. Only gestação ou parto has one; the node's note says
    /// another hold needs its own reason, so none is written here for D03/D05/D12 (they lift with CCP-ONB-1, #121).
    var explainedHold: BuildHold? { holds.contains(.pregnancyCode) ? .pregnancyCode : nil }

    /// Why 29 cannot build, when a reason is drawn: the race day first (QRE P3-2, with 04's own sentences), then the explained hold.
    /// `startMissing`: no start chosen yet (a draft saved before 11b existed, QRE #187 P3-3); `startDate`: the chosen day no longer fits.
    enum HeldReason: Equatable { case raceDate(tooClose: Bool), startMissing, startDate, hold(BuildHold) }
    var heldReason: HeldReason? {
        if raceDateProblem { return .raceDate(tooClose: raceTooClose) }
        if startDay == nil { return .startMissing }
        if startIssue != nil { return .startDate }
        return explainedHold.map(HeldReason.hold)
    }

    /// "Revisar resposta" on 29: the race day opens 04, a hold its question; either comes back to 29.
    func reviewHeld() {
        guard phase == .form, step == .dataUse, let r = heldReason else { return }
        switch r {
        case .raceDate: returnTo = .dataUse; step = .raceDate; persist()
        case .startDate, .startMissing: returnTo = .dataUse; step = .startDate; persist()
        case .hold(let h): reviewHold(h)
        }
    }

    /// "Revisar resposta" on 29 opens the question behind the hold (`holdStep`), then comes back to 29.
    func reviewHold(_ hold: BuildHold? = nil) {
        guard phase == .form, step == .dataUse, let h = hold ?? explainedHold, holds.contains(h) else { return }
        returnTo = .dataUse; step = Self.holdStep(for: h, in: flow); persist()
    }

    /// `838:4041`: the question the engine named, as its screen titles it (nil when no step asks it).
    func missingQuestion(_ fields: [String]) -> String? { Self.step(asking: fields, in: flow)?.question(draft) }

    func back() {
        guard phase == .form else { return }
        let f = flow
        guard let i = f.firstIndex(of: step), i > 0 else { return }
        step = f[i - 1]; persist()
    }

    /// 05 "Seguir sem meta", 19 "Pular", 20 "Agora não": the skip answers the step and continues. 23 "Não tenho resultado recente" shows
    /// its variant (`838:1143`), where Continuar follows.
    func skip() {
        switch step {
        case .goalTime: draft.goalSkipped = true; draft.goalMinutes = nil; draft.goalSeconds = nil
        case .bodySize: draft.bodySizeSkipped = true; draft.heightCm = nil; draft.weightKg = nil
        case .appleHealth: draft.appleHealthAnswered = true
        case .result:
            // "Não tenho resultado recente": no detail of a result stays behind (QRE P3-9), the local conditions included.
            draft.hasResult = false; draft.resultDistance = nil; draft.resultHours = nil; draft.resultMinutes = nil; draft.resultSeconds = nil; draft.resultDay = nil
            draft.resultMeasure = nil; draft.resultEffort = nil; draft.resultTolerated = nil; draft.resultConditions = nil
            return
        default: return
        }
        next()
    }

    /// 04 "Seguir sem prova por enquanto": back to the run aim, the race answers dropped.
    func continueWithoutRace() {
        guard step == .raceDate else { return }
        draft.raceDay = nil; draft.runAim = nil; step = .runAim; persist()
    }

    // MARK: resume and leave (`838:3918`; the leave sheet `838:4219` is unused, D21 A)

    func resumeWhereStopped() { guard phase == .resume else { return }; phase = .form }
    /// D21 A (#113): × on 02–29 and on "Falta uma resposta" goes straight to `838:3918`, the answers kept (nothing is lost, so no
    /// confirmation: the Founder's condition).
    func leaveToResume() {
        switch phase {
        case .form: persist(); sheet = nil; phase = .resume
        case .outcome(.missingAnswer): phase = .resume
        // `1651:2613` "Entendi" (visual review): no dead end; the unsent answers wait on Retomar, as after the ×.
        case .outcome(.outsideScope(.age)): phase = .resume
        default: return
        }
    }
    /// "Recomeçar": the unsent answers are erased from this iPhone.
    func restart() {
        guard phase == .resume else { return }
        store.erase(); draft = OnboardingDraft(); step = .opening; returnTo = nil; phase = .form
    }
    func persist() {
        guard phase == .form || phase == .building else { return }
        store.save(OnboardingSaved(draft: draft, step: step, profile: store.load()?.profile))
    }

    // MARK: building

    /// Sends the intake once. A second call while building or after an outcome does nothing (no double enrolment). `minimumDisplay` keeps
    /// "Montando seu plano" readable (0 in tests).
    func submit(minimumDisplay: Duration = .zero) async {
        let clinical = draft.eligibility.statesAClinicalFlag
        // QRE #187 P2-3: a chosen day that has passed by the send (or no longer fits) is asked again on 11b, never moved silently. A clinical
        // sign is not held by it (QRE #169 P1).
        if !clinical, phase == .form, step == .dataUse, !raceDateProblem, startIssue != nil { returnTo = .dataUse; step = .startDate; persist(); return }
        guard phase == .form, step == .dataUse, !isHeldForSafety, clinical || (!raceDateProblem && startIssue == nil), let start = sendStart,
              case .ready(let answers) = draft.build(athleteId: athleteId, today: today, startDate: start) else { return }
        persist()
        phase = .building
        let out = await writer.onboard(answers, consents: draft.consents)
        let next = Self.phase(for: out.answer.planOutcome)
        // Stored before the minimum display (QRE P3-5): a kill during "Montando" never brings the sent draft back as unsent.
        switch next {
        case .ready: store.save(OnboardingSaved(draft: nil, step: nil, profile: OnboardingProfile(draft)))   // the record holds the answers now
        case .outcome(.heldForSafety): store.save(OnboardingSaved(draft: draft, step: .dataUse, profile: store.load()?.profile, heldForSafety: true))
        default: break
        }
        if minimumDisplay > .zero { try? await Task.sleep(for: minimumDisplay) }
        phase = next
    }

    /// "Tentar de novo" (`838:3972`): the same answers, sent again (still once at a time).
    func retry(minimumDisplay: Duration = .zero) async {
        guard phase == .outcome(.notBuilt) else { return }
        phase = .form; step = .dataUse
        await submit(minimumDisplay: minimumDisplay)
    }

    /// "Revisar respostas" / "Revisar resposta" / the back of `838:4011`: back to the form, answers kept. Never from "Retido por
    /// segurança" (SSCTR C4): that screen has no review and the held draft is never sent again.
    func review() {
        guard case .outcome(let o) = phase, o != .heldForSafety else { return }
        phase = .form
        // INVALID_INPUT names no field the contract decodes; a race day that fails D04 or 16 weeks is the date problem, reviewed on 04.
        step = o == .notBuilt && raceDateProblem ? .raceDate : o == .notBuilt && startIssue != nil ? .startDate : Self.reviewStep(for: o, in: flow)
        // QRE P3-1: only an answer the engine named comes back to 29 (#120 item 6); "Revisar respostas" walks on from where it opens.
        returnTo = Self.returnsTo29(after: o) && step != .dataUse ? .dataUse : nil
        persist()
    }

    // MARK: after the plan (31 → 32 → 34)

    /// 31 "Salvar meu plano" → 32 (folha de conta).
    func saveThePlan() { guard phase == .ready else { return }; sheet = .account }
    /// 32 alpha local (`1491:8743`, D18 conta B): "Continuar neste iPhone" → 33 build de teste (`1491:8865`).
    func continueOnThisIPhone() { guard phase == .ready, sheet == .account else { return }; sheet = nil; phase = .subscribe }
    /// 33 build de teste: "Continuar no teste, sem cobrança" or × → 34. Nothing is bought, nothing is charged.
    func subscriptionDone() { guard phase == .subscribe else { return }; phase = .firstWeek }
}

#if DEBUG
extension OnboardingViewModel {
    /// `-onboardingPhase <phase>` (fixture composition only): opens the screen a visual capture needs.
    func debugShow(_ name: String) {
        switch name {
        case "form": phase = .form
        case "building": phase = .building
        case "buildingProgress": phase = .building; debugBuildingShown = 2
        case "ready": phase = .ready
        case "firstWeek": phase = .firstWeek
        case "account": phase = .ready; sheet = .account
        case "subscribe": phase = .subscribe
        case "confirmCare": phase = .form; step = .care; sheet = .confirmCare
        case "notBuilt": phase = .outcome(.notBuilt)
        case "missing": phase = .outcome(.missingAnswer(["schedule.runDays"]))   // the Figma's example (09)
        case "outside": phase = .outcome(.outsideScope(.age))
        case "outsideSpecial": phase = .outcome(.outsideScope(.specialPopulation))
        case "held": phase = .outcome(.heldForSafety)
        default: break
        }
    }
}
#endif
