import CoachingPresentation
import Foundation

/// A synthetic scenario of the parallel phase: which committed capture answers each read port, and the host-side state that is not the
/// engine's (Startability, pending reports, Apple Health status). Combines fixture files; never edits one (handoff C §4).
public struct Scenario: Sendable, Identifiable, Hashable {
    public enum Read: Sendable, Hashable {
        /// A capture with `{ok:true, <key>}`.
        case file(String)
        /// A capture with `{ok:false, error}` replayed as the port's failure.
        case failure(String)
        /// A host failure the engine never captures (A's own codes, e.g. INTEGRITY_FAILURE, HOST_UNAVAILABLE): a Swift port fixture.
        case hostFailure(String)
    }
    /// What front A answers for a session that the plan view does prescribe (the view's `executable` stays necessary: see `startability`).
    public enum HostGate: Sendable, Hashable {
        case none
        case notStartable(NotStartableReason)
        /// One sport's sessions only (QRE #188 P2-1: a double day where one session cannot start).
        case notStartableSport(String, NotStartableReason)
    }

    public let id: String
    public let title: String
    public let plan: Read
    public let allWeeks: Read
    public let presentation: Read
    public let history: Read
    public let logged: Read
    public let weekPlan: Read
    public let hostGate: HostGate
    public let pendingReports: Int
    public let healthQueued: Int

    public static func == (a: Scenario, b: Scenario) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }

    /// The host's answer, as front A will compute it: the engine's `executable` first, then the native gate of this scenario.
    public func startability(of session: PlannedSession?) -> Startability {
        guard let session else { return .notStartable(reason: .notExecutable) }
        if session.projected { return .notStartable(reason: .projected) }
        guard session.executable, session.prescription != nil else { return .notStartable(reason: .notExecutable) }
        switch hostGate {
        case .none: return .startable
        case .notStartable(let r): return .notStartable(reason: r)
        case .notStartableSport(let sport, let r): return session.sport.raw == sport ? .notStartable(reason: r) : .startable
        }
    }
}

public extension Scenario {
    private static let base = (allWeeks: Read.file("03-sessions"), history: Read.file("20-history"), weekPlan: Read.file("P-week-plan"))

    /// Week 0, Sunday: the long run is today and not yet logged (the record holds only Tuesday's run, `P-logged-two-voices`).
    static let today = Scenario(id: "today", title: "Plano válido · domingo do longão", plan: .file("13-plan-w1"), allWeeks: base.allWeeks,
                                presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-two-voices"),
                                weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// The same Sunday after the week was logged (`P-logged-after-w0`): the day is done, one session reported as not done.
    static let weekDone = Scenario(id: "week-done", title: "Semana registrada · dia concluído", plan: .file("13-plan-w1"), allWeeks: base.allWeeks,
                                   presentation: .file("12-presentation-after-w0"), history: .file("26-history-final"), logged: .file("P-logged-after-w0"),
                                   weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// History variants: unplanned runs merged by the engine (FND-ABC-01), a contested measured distance, an unplanned strength row.
    static let historyUnplanned = Scenario(id: "history-unplanned", title: "Histórico · avulsas e distância corrigida", plan: .file("13-plan-w1"), allWeeks: base.allWeeks,
                                           presentation: .file("unplanned-8-presentation"), history: .file("unplanned-7-history"), logged: .file("P-logged-unplanned"),
                                           weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// A symptom stop against a completed device run: one row, both voices (QRE-ABC-01).
    static let historyConflict = Scenario(id: "history-conflict", title: "Histórico · vozes em conflito", plan: .file("13-plan-w1"), allWeeks: base.allWeeks,
                                          presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-conflict"),
                                          weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// The eve of the first week (plan created, nothing logged yet).
    /// #101: Lucas (`837:1144`) right after the onboarding, read from the real engine's record (`Captures/lucas-*`): 8 weeks to the 10 km of
    /// Sunday 20 Dec, calibrated by the 5 km in 21:48, 3 strength days. Screens 31–34 in the fixture composition.
    static let lucasOnboarded = Scenario(id: "lucas-onboarded", title: "Cadastro · Lucas, 8 semanas até os 10 km", plan: .file("lucas-plan"), allWeeks: .file("lucas-sessions"),
                                         presentation: .file("lucas-presentation"), history: base.history, logged: .file("lucas-logged"),
                                         weekPlan: .file("lucas-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// SSCTR N1: Lucas with 10 strength minutes; the engine leaves every strength slot REST_BY_DESIGN (`Captures/lucas10-*`).
    static let lucas10Onboarded = Scenario(id: "lucas10-onboarded", title: "Cadastro · Lucas, 10 min de força (sem força prescrita)", plan: .file("lucas10-plan"),
                                           allWeeks: .file("lucas10-sessions"), presentation: .file("lucas10-presentation"), history: base.history,
                                           logged: .file("lucas10-logged"), weekPlan: .file("lucas10-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// #159: Lucas with a 10 km 29 days after the start (`Captures/race29-*`): the engine's 8-week horizon, the race in week 5 (31 "5 semanas").
    static let race29Onboarded = Scenario(id: "race29-onboarded", title: "Cadastro · prova 29 dias depois do início", plan: .file("race29-plan"),
                                          allWeeks: .file("race29-sessions"), presentation: .file("race29-presentation"), history: base.history,
                                          logged: .file("race29-logged"), weekPlan: .file("race29-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// #147 B: Lucas on his double day (Thu 29 Oct, run and strength) as the engine plans him without a shift (`Captures/double-day-*`), before
    /// anything is done and after the strength was reported at 07:00 (`Captures/double-day-strength-done-*`): no shift, no order on Hoje/Plano.
    static let doubleDay = Scenario(id: "double-day", title: "Dia duplo · corrida e força, sem turno", plan: .file("double-day-plan"),
                                    allWeeks: .file("double-day-sessions"), presentation: .file("double-day-presentation"), history: base.history,
                                    logged: .file("double-day-logged"), weekPlan: .file("double-day-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// QRE #188 P2-1: the double day under a host gate that starts nothing (clinical human required), and with the strength not startable.
    static let doubleDayHeld = Scenario(id: "double-day-held", title: "Dia duplo · retido", plan: .file("double-day-plan"),
                                        allWeeks: .file("double-day-sessions"), presentation: .file("double-day-presentation"), history: base.history,
                                        logged: .file("double-day-logged"), weekPlan: .file("double-day-week-plan"),
                                        hostGate: .notStartable(.clinicalHumanRequired), pendingReports: 0, healthQueued: 0)
    static let doubleDayUnavailable = Scenario(id: "double-day-unavailable", title: "Dia duplo · força indisponível", plan: .file("double-day-plan"),
                                               allWeeks: .file("double-day-sessions"), presentation: .file("double-day-presentation"), history: base.history,
                                               logged: .file("double-day-logged"), weekPlan: .file("double-day-week-plan"),
                                               hostGate: .notStartableSport("STRENGTH", .notExecutable), pendingReports: 0, healthQueued: 0)
    static let doubleDayStrengthDone = Scenario(id: "double-day-strength-done", title: "Dia duplo · força feita às 7h00", plan: .file("double-day-strength-done-plan"),
                                                allWeeks: .file("double-day-strength-done-sessions"), presentation: .file("double-day-strength-done-presentation"),
                                                history: base.history, logged: .file("double-day-strength-done-logged"),
                                                weekPlan: .file("double-day-strength-done-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// #178: Lucas starting on the day picked on 11b (`Captures/i178-*`, real engine, schedule counted from the start): "Hoje" on Tuesday
    /// 1 Dec (week 1 from today) and Thursday 3 Dec picked on that Tuesday (before week 1, #175 A).
    static let startToday = Scenario(id: "i178-today-onboarded", title: "Cadastro · plano começa hoje", plan: .file("i178-today-plan"),
                                     allWeeks: .file("i178-today-sessions"), presentation: .file("i178-today-presentation"), history: base.history,
                                     logged: .file("i178-today-logged"), weekPlan: .file("i178-today-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let startThursday = Scenario(id: "i178-thu-onboarded", title: "Cadastro · plano começa quinta", plan: .file("i178-thu-plan"),
                                        allWeeks: .file("i178-thu-sessions"), presentation: .file("i178-thu-presentation"), history: base.history,
                                        logged: .file("i178-thu-logged"), weekPlan: .file("i178-thu-week-plan"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// Week 1 under way (Tuesday 17, the real engine's plan after a kept "Não estou 100%"): its sessions can start, unlike the eve of week 1.
    static let weekOneUnderWay = Scenario(id: "week1-under-way", title: "Semana 1 em curso · terça", plan: .file("actions-D2-plan-after-nf"),
                                          allWeeks: base.allWeeks, presentation: .file("04-presentation-after-onboard"), history: base.history,
                                          logged: .file("P-logged-two-voices"), weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let firstWeek = Scenario(id: "first-week", title: "Plano criado · véspera da semana 1", plan: .file("02-plan-w0"), allWeeks: base.allWeeks,
                                    presentation: .file("04-presentation-after-onboard"), history: base.history, logged: .file("P-logged-two-voices"),
                                    weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// A warning sign raised a clinical hold: no prescription, no steps, only the readiness declaration.
    static let blocked = Scenario(id: "blocked", title: "Bloqueado · sinal de alerta", plan: .file("17-plan-blocked"), allWeeks: .file("17c-sessions-blocked"),
                                  presentation: .file("17b-presentation-blocked"), history: base.history, logged: .file("P-logged-after-w0"),
                                  weekPlan: base.weekPlan, hostGate: .notStartable(.blocked), pendingReports: 0, healthQueued: 0)
    /// #73: the hold an urgent sign raised (`Captures/plan-blocked-urgent`: hold.guidance URGENT_CARE_ADVISED, the real engine).
    static let blockedUrgent = Scenario(id: "blocked-urgent", title: "Bloqueado · sinal de alerta urgente", plan: .file("plan-blocked-urgent"),
                                        allWeeks: .file("17c-sessions-blocked"), presentation: .file("17b-presentation-blocked"), history: base.history,
                                        logged: .file("P-logged-after-w0"), weekPlan: base.weekPlan, hostGate: .notStartable(.blocked), pendingReports: 0, healthQueued: 0)
    /// An erasure of health facts is never readiness: still BLOCKED.
    static let blockedAfterErase = Scenario(id: "blocked-erase", title: "Bloqueado · depois de apagar dados", plan: .file("actions-F3-plan-after-erase"),
                                            allWeeks: .file("17c-sessions-blocked"), presentation: .file("17b-presentation-blocked"), history: base.history,
                                            logged: .file("P-logged-after-w0"), weekPlan: base.weekPlan, hostGate: .notStartable(.blocked), pendingReports: 0, healthQueued: 0)
    static let returning = Scenario(id: "returning", title: "Retorno · depois da prontidão", plan: .file("19-plan-after-readiness"), allWeeks: base.allWeeks,
                                    presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-after-w0"),
                                    weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let pending = Scenario(id: "pending", title: "Mudança aguardando você", plan: .file("actions-A2b-plan-after-substitution"), allWeeks: base.allWeeks,
                                  presentation: .file("actions-B1b-presentation-pending"), history: base.history, logged: .file("P-logged-two-voices"),
                                  weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// #102 (Figma 31 `645:1407`): the engine asked a question (`14-setPreferences`: NEEDS_INPUT, eligibility missing); today's long run is
    /// a projection, shown "provisória" and never startable.
    static let needsInput = Scenario(id: "needs-input", title: "O treinador precisa de uma resposta", plan: .file("14-setPreferences"), allWeeks: base.allWeeks,
                                     presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-two-voices"),
                                     weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    /// A planned run stopped for a symptom: the plan is valid but A holds every start until the screen is answered.
    static let screenRequired = Scenario(id: "screen-required", title: "Triagem pendente depois de parar", plan: .file("actions-C2-plan-after-symptom-stop"),
                                         allWeeks: base.allWeeks, presentation: .file("04-presentation-after-onboard"), history: base.history,
                                         logged: .file("P-logged-conflict"), weekPlan: base.weekPlan, hostGate: .notStartable(.screenRequired), pendingReports: 0, healthQueued: 0)
    /// FND-ABC-04: a restart declared pregnancy/postpartum; the earlier plan stays in the record but nothing starts (screen `1103:2299`).
    static let restartOutsideScope = Scenario(id: "restart-outside-scope", title: "Recadastro fora do escopo da V1", plan: .file("13-plan-w1"),
                                              allWeeks: base.allWeeks, presentation: .file("12-presentation-after-w0"), history: base.history,
                                              logged: .file("P-logged-two-voices"), weekPlan: base.weekPlan, hostGate: .notStartable(.outsideV1Scope), pendingReports: 0, healthQueued: 0)
    static let clockUntrusted = Scenario(id: "clock", title: "Relógio do aparelho não confiável", plan: .file("13-plan-w1"), allWeeks: base.allWeeks,
                                         presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-two-voices"),
                                         weekPlan: base.weekPlan, hostGate: .notStartable(.clockUntrusted), pendingReports: 2, healthQueued: 1)
    static let notEnrolled = Scenario(id: "no-data", title: "Sem plano (novo atleta)", plan: .failure("23-error-not-enrolled"), allWeeks: .failure("23-error-not-enrolled"),
                                      presentation: .failure("23-error-not-enrolled"), history: .failure("23-error-not-enrolled"), logged: .failure("23-error-not-enrolled"),
                                      weekPlan: .failure("23-error-not-enrolled"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let accountErased = Scenario(id: "gone", title: "Conta apagada", plan: .failure("actions-F5-plan-after-account-erase"), allWeeks: .failure("actions-F5-plan-after-account-erase"),
                                        presentation: .failure("actions-F5-plan-after-account-erase"), history: .failure("actions-F5-plan-after-account-erase"),
                                        logged: .failure("actions-F5-plan-after-account-erase"), weekPlan: .failure("actions-F5-plan-after-account-erase"),
                                        hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let staleVersion = Scenario(id: "stale", title: "Erro operacional · versão desatualizada", plan: .failure("22-error-stale-version"), allWeeks: base.allWeeks,
                                       presentation: .file("12-presentation-after-w0"), history: base.history, logged: .file("P-logged-after-w0"),
                                       weekPlan: base.weekPlan, hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let integrityFailure = Scenario(id: "integrity", title: "Falha de integridade do registro", plan: .hostFailure("INTEGRITY_FAILURE"), allWeeks: .hostFailure("INTEGRITY_FAILURE"),
                                           presentation: .hostFailure("INTEGRITY_FAILURE"), history: .hostFailure("INTEGRITY_FAILURE"), logged: .hostFailure("INTEGRITY_FAILURE"),
                                           weekPlan: .hostFailure("INTEGRITY_FAILURE"), hostGate: .none, pendingReports: 0, healthQueued: 0)
    static let recordLost = Scenario(id: "record-lost", title: "Registro perdido", plan: .hostFailure("RECORD_LOST"), allWeeks: .hostFailure("RECORD_LOST"),
                                     presentation: .hostFailure("RECORD_LOST"), history: .hostFailure("RECORD_LOST"), logged: .hostFailure("RECORD_LOST"),
                                     weekPlan: .hostFailure("RECORD_LOST"), hostGate: .none, pendingReports: 0, healthQueued: 0)

    /// Heart-rate zone variants (Figma 71): the plan of `today` with the presentation captured for each five-zone reading.
    static func zones(_ name: String) -> Scenario {
        Scenario(id: "zones-" + name, title: "Zonas de FC · " + name, plan: .file(name == "hold" ? "17-plan-blocked" : "13-plan-w1"), allWeeks: base.allWeeks,
                 presentation: .file("hr5r-\(name)-presentation"), history: base.history, logged: .file("P-logged-two-voices"), weekPlan: base.weekPlan,
                 hostGate: name == "hold" ? .notStartable(.blocked) : .none, pendingReports: 0, healthQueued: 0)
    }
    static let zoneVariants = ["age30", "declared", "custom", "strap-above", "strap-below", "lab", "conflict", "noage", "hold", "optical", "after-erase"]

    static let all: [Scenario] = zoneVariants.map(zones) + [.today, .weekDone, .historyUnplanned, .historyConflict, .firstWeek, .lucasOnboarded, .lucas10Onboarded, .race29Onboarded, .startToday, .startThursday, .weekOneUnderWay, .doubleDay, .doubleDayStrengthDone, .doubleDayHeld, .doubleDayUnavailable, .blocked, .blockedUrgent, .blockedAfterErase, .returning, .pending, .needsInput, .screenRequired, .restartOutsideScope,
                                  .clockUntrusted, .notEnrolled, .accountErased, .staleVersion, .integrityFailure, .recordLost]

    static func named(_ id: String?) -> Scenario { all.first { $0.id == id } ?? .today }
}
