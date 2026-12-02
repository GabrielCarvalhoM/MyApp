import CoachingPresentation
import IntegrationContracts
import RunRecorder
import SwiftUI

/// The app root. In the parallel phase it composes the fixture providers (front C); at integration the composition root passes front A's
/// CoachingHost and front B's adapter instead, and nothing below changes.
public struct RepMileShell: View {
    /// What the production composition root (`ios/App/Composition`, #16) hands the shell besides the model: the athlete id the host was
    /// opened with (the intake carries it), the onboarding's folder and the hook run once the account is known erased (the next launch is a
    /// new account, CCP-A-05).
    public struct Live {
        public let athleteId: String
        /// The onboarding store's folder; nil: its standard place (`FileOnboardingStore.standardDirectory`). Set only by an isolated Debug
        /// launch (`-isolatedLiveStores`, #83), so a live UI test never reads, writes or erases the athlete's onboarding answers.
        public let onboardingDirectory: URL?
        public let accountErased: @MainActor () -> Void
        public init(athleteId: String, onboardingDirectory: URL? = nil, accountErased: @escaping @MainActor () -> Void) {
            self.athleteId = athleteId; self.onboardingDirectory = onboardingDirectory; self.accountErased = accountErased
        }
        var onboardingFolder: URL { onboardingDirectory ?? FileOnboardingStore.standardDirectory }
    }

    @State private var model: AppModel
    @State private var recorder: RunRecorder
    /// nil: the fixture composition (`-scenario`). Set: the live composition, which never swaps in a fixture reader.
    private let live: Live?
    /// The onboarding's local store (spec F-ONBOARDING-FIGMA §5): Application Support in the live composition, a fixture folder otherwise.
    private let onboardingStore: OnboardingStoring
    /// True from an accepted intake until the athlete leaves 31–34 (the record already routes to the app).
    @State private var onboardingHeld = false

    /// The fixture composition's recorder (`-scenario`, Debug only; the live composition passes its own). CoreLocation on a device; a
    /// scripted source for UI tests (`-simulatedLocation`), so no permission prompt blocks a journey.
    @MainActor static func makeRecorder() -> RunRecorder {
        let args = ProcessInfo.processInfo.arguments
        let simulated = args.contains("-simulatedLocation")
        let source: LocationSource = simulated ? SimulatedLocationSource(state: .noSignal) : CoreLocationSource()
        let store = RecordingStore(directory: fixtureRecordingsDirectory(arguments: args, simulated: simulated, temporary: FileManager.default.temporaryDirectory))
        return RunRecorder(source: source, store: store)
    }

    /// Where the fixture composition keeps its recordings: never the live `RecordingStore.standardDirectory` (#76), so a fixture launch can
    /// neither show nor erase the athlete's real recordings, nor leave one that the live composition would then index. UI tests
    /// (`-simulatedLocation`): a store per launch, so one journey's recording never resumes in the next; `-recordingStore <name>` reuses one
    /// on purpose (a relaunch that must resume). CoreLocation: one fixture store kept across launches, as before, still not the live one.
    static func fixtureRecordingsDirectory(arguments: [String], simulated: Bool, temporary: URL,
                                           newName: () -> String = { UUID().uuidString }) -> URL {
        let named = arguments.firstIndex(of: "-recordingStore").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        let name = named.flatMap { $0.isEmpty || $0.contains("/") || $0.hasPrefix(".") ? nil : $0 } ?? (simulated ? newName() : "device")
        return temporary.appendingPathComponent("fixture-recordings-" + name, isDirectory: true)
    }

    /// Parallel-phase composition: replay the bundled CoachingCore captures for `scenario` (launch argument `-scenario <id>`).
    public init(scenario: String? = nil) {
        RMFonts.register()
        let store = FixtureStore.bundled ?? FixtureStore(directory: URL(fileURLWithPath: "/nonexistent"))
        let chosen = Scenario.named(scenario ?? UserDefaults.standard.string(forKey: "scenario"))
        _model = State(initialValue: AppModel(reader: FixtureCoachingReader(scenario: chosen, store: store), writer: FixtureCoachingWriter(scenario: chosen, store: store),
                                              health: FixtureHealthIngestStatus(queued: chosen.healthQueued), athleteName: "Lucas Andrade"))
        _recorder = State(initialValue: RepMileShell.makeRecorder())
        live = nil
        onboardingStore = RepMileShell.fixtureOnboardingStore()
    }

    public init(model: AppModel) {
        RMFonts.register(); _model = State(initialValue: model); _recorder = State(initialValue: RepMileShell.makeRecorder()); live = nil
        onboardingStore = RepMileShell.fixtureOnboardingStore()
    }

    /// Fixture launches never touch the live onboarding store. UI tests (`-simulatedLocation`) get one per launch; `-onboardingStore <name>`
    /// reuses one on purpose (a relaunch that must resume, `838:3918`).
    @MainActor static func fixtureOnboardingStore(arguments: [String] = ProcessInfo.processInfo.arguments) -> OnboardingStoring {
        let named = arguments.firstIndex(of: "-onboardingStore").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        let name = named.flatMap { $0.isEmpty || $0.contains("/") || $0.hasPrefix(".") ? nil : $0 }
            ?? (arguments.contains("-simulatedLocation") ? UUID().uuidString : "device")
        let store = FileOnboardingStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("fixture-onboarding-" + name, isDirectory: true))
        #if DEBUG
        OnboardingDebugSeed.apply(arguments: arguments, to: store)
        #endif
        return store
    }

    /// The live composition: the recorder is the composition's (its `RecordingStore` is also front B's `AppRecordingIndex`).
    public init(model: AppModel, recorder: RunRecorder, live: Live) {
        RMFonts.register(); _model = State(initialValue: model); _recorder = State(initialValue: recorder); self.live = live
        onboardingStore = FileOnboardingStore(directory: live.onboardingFolder)
    }

    public var body: some View {
        Group {
            if RepMileShell.showsOnboarding(route: model.route, held: onboardingHeld) {
                onboarding
            } else {
                switch model.route {
                case .loading: LoadingSkeleton()
                case _ where model.route.opensTabs:   // `.app`, and a load error: Hoje shows it under the tab bar (`577:2074`)
                    #if DEBUG
                    // `-route` (#98): the fixture composition only; the live composition never opens a Debug route.
                    AppTabs(debugRoute: live == nil ? DebugRoute.launch : nil)
                    #else
                    AppTabs()
                    #endif
                default: StateScreen(route: model.route, primary: {}, retry: { Task { await model.load() } })
                }
            }
        }
        .environment(model)
        .environment(recorder)
        // An account found erased (GONE) erases this front's recordings and the onboarding's local profile too (G07), also when the erasure
        // happened elsewhere, and leaves 31–34 for the erased state. A failed removal is not lost in the live composition: the rotation leaves
        // the device erasure pending, and the next open removes the folder or does not open (`DEVICE_ERASURE_PENDING`, #63 P3-1, #76); the
        // onboarding store keeps its own pending marker and loads nothing until its folder is gone (QRE P2-3).
        .onChange(of: model.route) { _, r in
            if r == .accountErased { try? recorder.eraseAllRecordings(); RepMileShell.accountErased(onboarding: onboardingStore); onboardingHeld = false; live?.accountErased() }
        }
        .task { if model.route == .loading { await model.load() } }
    }

    /// Fixture phase: the scenario read after an accepted intake (Debug `-afterOnboarding <scenario id>`, e.g. `lucas-onboarded`; else the first week).
    static var afterOnboarding: Scenario {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        if let i = args.firstIndex(of: "-afterOnboarding"), args.indices.contains(i + 1) { return Scenario.named(args[i + 1]) }
        #endif
        return .firstWeek
    }

    /// The onboarding stays on screen from an accepted intake to "Ir para Hoje" (31–34), never over an erased account.
    static func showsOnboarding(route: RootRoute, held: Bool) -> Bool { route == .onboarding || (held && route != .accountErased) }
    static func accountErased(onboarding store: OnboardingStoring) { store.erase() }

    private var onboarding: some View {
        let store = onboardingStore, writer = model.writer, athleteId = live?.athleteId
        return OnboardingFlow(make: {
            athleteId.map { OnboardingViewModel(writer: writer, store: store, athleteId: $0) } ?? OnboardingViewModel(writer: writer, store: store)
        },
                              enrolled: {
            onboardingHeld = true
            // Live: the host reads the new record. Never a fixture reader here.
            if live != nil { Task { await model.load() } }
            // Fixture phase: the state the engine answered after an accepted intake (`special-none-plan`, the first week).
            else if let store = FixtureStore.bundled { Task { await model.replaceReader(FixtureCoachingReader(scenario: RepMileShell.afterOnboarding, store: store)) } }
            else { Task { await model.load() } }
        }, finished: { onboardingHeld = false })
    }
}

enum Route: Hashable {
    case profile
    case dataPrivacy
    case hrZones
    case session(String, String)
}

struct AppTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(RunRecorder.self) private var recorder
    @State private var tab: AppTab = .today
    @State private var todayPath: [Route] = []
    @State private var planPath: [Route] = []
    @State private var sheet: Sheet?
    /// What to present once the current sheet is gone (one presentation at a time: a sheet opening a flow or the run cover).
    @State private var afterDismiss: (() -> Void)?
    @State private var runLaunch: Launch?
    @State private var planSegment: PlanScreen.Segment = .week
    /// Set only by the Debug `-route today/week` (#98) or `today/race` (#122).
    @State private var todayScrollTo: TodayAnchor?
    #if DEBUG
    /// `-route <destination>` (#98, Debug only): applied once, after a resumed recording had its say.
    var debugRoute: DebugRoute?
    #endif

    struct Launch: Identifiable { let id = UUID(); let session: PlannedSession? }
    enum Sheet: Identifiable {
        case add, changes, notFeeling, readiness, strength(Launch), moving(PlannedSession)
        var id: String {
            switch self {
            case .add: "add"; case .changes: "changes"; case .notFeeling: "not-feeling"; case .readiness: "readiness"
            case .strength(let l): "strength-\(l.id)"; case .moving(let s): "moving-\(s.id)\(s.date)"
            }
        }
    }

    /// Defence in depth: a session starts only when the host says `.startable` (the buttons are already gated).
    private func start(_ s: PlannedSession) {
        guard model.canStart(s), PlanStart.notStarted(model.plan) == nil else { return }   // #175 A: nothing starts before the plan's first day
        if s.sport.raw == "RUN" { runLaunch = Launch(session: s) } else { sheet = .strength(Launch(session: s)) }
    }
    private func then(_ action: @escaping () -> Void) { afterDismiss = action }
    /// QRE #187 P2-A: the route itself refuses "Algo mudou?" and "Não estou 100%" before the plan's first day while `PreStartSafetyGate` is
    /// closed (#161), whatever asked for them.
    private func present(_ s: Sheet) {
        switch s {
        case .changes, .notFeeling: guard PlanStart.changesOpen(model.plan) else { return }
        default: break
        }
        sheet = s
    }
    /// Defence in depth, as `start(_:)`: the gate is read again when the sheet is gone (a reload may have raised it meanwhile).
    private func startUnplannedRun() {
        guard !model.isLoading, runGate == nil else { return }
        runLaunch = Launch(session: nil)
    }
    /// The gate that stops a live unplanned run (`AppModel.unplannedRunGate`, the same rule that withholds the steps of a run in progress).
    private var runGate: NotStartableReason? { model.unplannedRunGate }

    private var showsTabBar: Bool { (tab == .today && todayPath.isEmpty) || (tab == .plan && planPath.isEmpty) || tab == .history || tab == .progress }

    var body: some View {
        GeometryReader { geo in
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .today:
                    NavigationStack(path: $todayPath) {
                        today
                            .tabBarInset(TabBarArea.contentInset(safeBottom: geo.safeAreaInsets.bottom))
                            .toolbar(.hidden, for: .navigationBar)
                            .background(RM.Palette.fundoApp)
                            .navigationDestination(for: Route.self, destination: destination)
                    }
                case .plan:
                    NavigationStack(path: $planPath) {
                        PlanScreen(segment: planSegment, openSession: { planPath.append(.session($0.id, $0.date)) }, cantThisDay: { s in if PlanStart.notStarted(model.plan) == nil { sheet = .moving(s) } },
                                   openReadiness: { sheet = .readiness })
                            .tabBarInset(TabBarArea.contentInset(safeBottom: geo.safeAreaInsets.bottom))
                            .navigationDestination(for: Route.self, destination: destination)
                    }
                case .history: NavigationStack { HistoryScreen().tabBarInset(TabBarArea.contentInset(safeBottom: geo.safeAreaInsets.bottom)) }
                case .progress: NavigationStack { ProgressScreen().tabBarInset(TabBarArea.contentInset(safeBottom: geo.safeAreaInsets.bottom)) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if showsTabBar {
                TabBarArea(selection: $tab, onAdd: { sheet = .add }).ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .sheet(item: $sheet, onDismiss: {
            let next = afterDismiss; afterDismiss = nil
            if let next { next() } else { Task { await model.load() } }
        }) { which in
            switch which {
            case .add: AddWorkoutSheet(startRun: { then { startUnplannedRun() } }, logStrength: { then { sheet = .strength(Launch(session: nil)) } },
                                       runBlockedReason: runGate.map { L.t("reason." + $0.rawValue) }, runPending: model.isLoading)
            case .changes: ChangesSheet(notFeeling100: { then { present(.notFeeling) } }, readiness: { then { sheet = .readiness } }, blocked: model.plan?.state == .blocked,
                                         today: model.plan?.today, startsOn: PlanStart.notStarted(model.plan), notFeelingOpen: PlanStart.changesOpen(model.plan))
            case .notFeeling: NotFeeling100Flow(viewModel: NotFeeling100ViewModel(reader: model.reader, writer: model.writer, planToday: { [model] in model.plan?.today },
                                                                                  holdGuidance: { [model] in model.plan?.clinicalGuidance },
                                                                                  planStart: { [model] in PlanStart.notStarted(model.plan) }))
            case .readiness: ReadinessFlow(viewModel: ReadinessViewModel(reader: model.reader, writer: model.writer, planToday: { [model] in model.plan?.today },
                                                                         holdGuidance: { [model] in model.plan?.clinicalGuidance }))
            case .strength(let l): StrengthLogView(viewModel: StrengthLogViewModel(session: l.session, writer: model.writer, planToday: { [model] in model.plan?.today },
                                                                                   holdGuidance: { [model] in model.plan?.clinicalGuidance }))
            case .moving(let s):
                UnavailableDaySheet(viewModel: UnavailableDayViewModel(session: s, writer: model.writer, planToday: { [model] in model.plan?.today },
                                                                       reload: { [model] in await model.load() },
                                                                       presentation: { [model] in model.presentation },
                                                                       holdGuidance: { [model] in model.plan?.clinicalGuidance }))
            }
        }
        .fullScreenCover(item: $runLaunch, onDismiss: { recorder.close(); Task { await model.load() } }) { RunSessionScreen(session: $0.session) }
        .onAppear {
            // A recording that survived a killed process comes back on screen.
            recorder.resumeIfNeeded()
            // Running, paused or finished-but-not-reported: the report identity comes from the recording itself, whatever week is loaded.
            if let st = recorder.state, runLaunch == nil {
                let all = (model.plan?.week?.sessions ?? []) + model.weeks.flatMap(\.sessions)
                runLaunch = Launch(session: all.first { $0.id == st.sessionId && $0.date == st.sessionDate })
            }
        }
        #if DEBUG
        .task { if let debugRoute { apply(debugRoute) } }
        #endif
    }

    /// Hoje, or the load error in its place (`577:2074`): the tabs stay.
    @ViewBuilder private var today: some View {
        if case .operationalError(let code) = model.route {
            LoadErrorView(code: code, retry: { Task { await model.load() } })
        } else {
            TodayView(openProfile: { todayPath.append(.profile) },
                      openSession: { todayPath.append(.session($0.id, $0.date)) },
                      startSession: start,
                      openChanges: { present(.changes) },
                      openReadiness: { sheet = .readiness }, scrollTo: todayScrollTo,
                      scrolled: { todayScrollTo = nil })
        }
    }

    #if DEBUG
    /// Opens what `-route` names exactly as a tap would: the tab and stacks, then a start through `start(_:)` (the host's gate) or a sheet.
    private func apply(_ route: DebugRoute) {
        guard runLaunch == nil, sheet == nil, DebugRoute.claim() else { return }   // a resumed recording comes first; once per process
        let landing = route.landing(current: model.plan?.week?.sessions ?? [], weeks: model.weeks)
        planSegment = landing.planSegment; todayScrollTo = landing.todayScrollTo
        todayPath = landing.todayPath; planPath = landing.planPath; tab = landing.tab
        switch route {
        case .run:
            guard let plan = model.plan else { return }
            let content = TodayContent.build(plan: plan, logged: model.logged, presentation: model.presentation, weekPlan: model.weekPlan,
                                             paused: [.outsideV1Scope, .clinicalHumanRequired].contains(model.globalGate), startability: model.startability(of:))
            if let next = content.next { start(next.session) }
        case .sheet(let s):
            guard DebugRoute.opens(s, planBlocked: model.plan?.state == .blocked) else { return }
            switch s {
            case .add: sheet = .add
            case .changes: present(.changes)
            case .notFeeling: present(.notFeeling)
            case .readiness: sheet = .readiness
            }
        default: break
        }
    }
    #endif

    @ViewBuilder private func destination(_ r: Route) -> some View {
        switch r {
        case .profile:
            ProfileScreen(openZones: { todayPath.append(.hrZones) }, openDataPrivacy: { todayPath.append(.dataPrivacy) })
        case .dataPrivacy:
            DataPrivacyScreen(viewModel: ProfileViewModel(writer: model.writer, reload: { [model] in await model.load() },
                                                          eraseRecordings: { [recorder] in try? recorder.eraseAllRecordings() },
                                                          accountErased: { [model] in await model.accountErased() }))
        case .hrZones: HeartRateZonesScreen()
        case .session(let id, let date):
            if let s = (model.plan?.week?.sessions ?? []).first(where: { $0.id == id && $0.date == date })
                ?? model.weeks.flatMap(\.sessions).first(where: { $0.id == id && $0.date == date }) {
                SessionDetailView(session: s, onStart: start, onCantThisDay: { s in if PlanStart.notStarted(model.plan) == nil { sheet = .moving(s) } }, onReadiness: { sheet = .readiness },
                                  backTitle: L.t(tab == .plan ? "tab.plan" : "tab.today"))
            }
        }
    }
}
