import CoachingPresentation
import RunRecorder
import SwiftUI

/// Execução de corrida (Figma page 40, V1 variant "sem FC ao vivo", row `879:3062`). Time and steps from the prescription through
/// `RunRecorder`; distance and pace measured by the iPhone are shown live and kept local ("medido pelo iPhone · não usado pelo plano").
/// Location states are visible and never stop a run by time.
struct RunSessionScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(RunRecorder.self) private var recorder
    @Environment(\.dismiss) private var dismiss
    /// nil = an unplanned run ("corrida avulsa").
    let session: PlannedSession?
    @State private var confirmFinish = false
    @State private var finished: FinishedRecording?

    private var presentation: RunSessionPresentation? { session.flatMap { model.presentation?.runSession(for: $0) } }
    /// The prescribed steps expanded like the recorder's, for each step's intensity (pace band, RPE) on screen.
    /// Expanded exactly like `RecorderStep.steps(of:)` (same filter), so the recorder's step index names the same step here.
    private var runSteps: [RunStep] {
        (presentation?.blocks ?? []).flatMap { b in (0..<max(1, b.repeat_)).flatMap { _ in b.steps.filter { s in
            (s.target.type.raw == "TIME" && s.target.seconds != nil) || (s.target.type.raw == "DISTANCE" && s.target.metres != nil) } } }
    }

    var body: some View {
        Group {
            if let finished {
                RunReportView(session: session,
                              viewModel: RunReportViewModel(recording: finished, writer: model.writer, planToday: { [model] in model.plan?.today },
                                                            markReported: { [recorder] in recorder.markReported(eventId: $0) },
                                                            holdGuidance: { [model] in model.plan?.clinicalGuidance })) { dismiss() }
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { _ in live }
            }
        }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        // On the stable container: the live view it would otherwise sit on is replaced by the report when the run finishes.
        .confirmationDialog(L.t("run.finishConfirm"), isPresented: $confirmFinish, titleVisibility: .visible) {
            Button(L.t("run.finish")) { finished = recorder.finish() }.accessibilityIdentifier("run-finish-confirm")
            Button(L.t("run.discard"), role: .destructive) { recorder.discard(); dismiss() }
        }
        // VoiceOver: a gate that arrives while the screen is open is announced (the steps disappear at that moment). An urgent hold is
        // announced by its own banner, once (QRE P3-b).
        .onChange(of: model.runSafetyGate(for: session)) { old, new in
            guard old == nil, let new, !(new == .blocked && model.plan?.clinicalGuidance == .urgentCare) else { return }
            AccessibilityNotification.Announcement(Self.gateTitle(new) + ". " + Self.gateMessage(new)).post()
        }
        .onAppear {
            recorder.resumeIfNeeded()
            if recorder.state == nil { recorder.start(sessionId: session?.id, sessionDate: session?.date, steps: RecorderStep.steps(of: presentation)) }
            // Killed on the report screen: the finished recording comes back to its report.
            if finished == nil, let f = recorder.finishedRecording { finished = f }
        }
    }

    /// The banner's title per reason, the same titles Hoje uses; the message never repeats it.
    static func gateTitle(_ r: NotStartableReason) -> String {
        switch r {
        case .outsideV1Scope: L.t("state.outsideScope.title")
        case .screenRequired: L.t("state.screenRequired.title")
        case .recordUnavailable: L.t("state.opError.title")   // QRE #183 P2: no plan read is not a safety pause
        default: L.t("state.blocked.title")
        }
    }
    static func gateMessage(_ r: NotStartableReason) -> String {
        r == .blocked ? L.t("run.safety.keepRecording") : L.t("reason." + r.rawValue) + " " + L.t("run.safety.keepRecording")
    }

    private var live: some View {
        // #38: a safety gate that applies now (also one that arrived while the recording was stopped by a killed process) withholds the
        // prescription: no step, target, intensity, timeline or countdown; the recording, its measurement, pause and finish → report stay.
        let gate = model.runSafetyGate(for: session)
        let current = gate == nil ? recorder.currentStep : nil
        let step = current.map { runSteps.indices.contains($0.index) ? runSteps[$0.index] : nil } ?? nil
        let steps = recorder.state?.steps ?? []
        let paused = recorder.state?.phase == .paused
        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) { header }.padding(.top, 4)
            if let gate, gate == .blocked, model.plan?.clinicalGuidance == .urgentCare {
                // #73 (QRE P3-3): a hold at URGENT_CARE_ADVISED shows its existing INTERIM text, never "a gravação continua".
                UrgentCareBanner(reportKept: true)
                    .padding(.top, 20)
                    .accessibilityIdentifier("run-safety-gate")
            } else if let gate {
                StateBanner(tone: .safety, icon: .pausa, title: Self.gateTitle(gate), message: Self.gateMessage(gate))
                    .padding(.top, 20)
                    .accessibilityIdentifier("run-safety-gate")
            }
            if let c = current, !steps.isEmpty {
                RunStepTimeline(steps: steps, current: (c.index, c.remaining)).padding(.top, 22)
            }
            VStack(spacing: 2) {
                if paused {
                    Text(L.t("run.paused")).rmText(.micro, RM.Palette.agora)
                } else if let c = current {
                    Text(RunStepText.headline(steps: steps, index: c.index)).rmText(.micro, RM.Palette.corrida)
                        .accessibilityIdentifier("run-step")
                }
                if let c = current, case .seconds(let total) = c.step.target {
                    Text(Fmt.clock(c.remaining)).rmText(.numeroXXL, paused ? RM.Palette.textoSecundario : RM.Palette.textoPrimario)
                        .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        .accessibilityIdentifier("run-timer")
                    Text(paused ? RunStepText.pausedCaption(steps: steps, index: c.index) : L.f("run.remainingOf", Fmt.clock(total)))
                        .rmText(.corpo, RM.Palette.textoSecundario)
                } else if let c = current, case .metres = c.step.target {
                    Text(Fmt.distance(km: c.remaining / 1000)).rmText(.numeroXL).accessibilityIdentifier("run-timer")
                    Text(L.t("run.distanceStep")).rmText(.corpo, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                } else {
                    Text(Fmt.clock(recorder.movingTime)).rmText(.numeroXXL, paused ? RM.Palette.textoSecundario : RM.Palette.textoPrimario)
                        .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        .accessibilityIdentifier("run-timer")
                    Text(L.t("run.elapsed")).rmText(.corpo, RM.Palette.textoSecundario).accessibilityIdentifier("run-timer-elapsed")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 20)
            if !paused, let i = step?.intensity {
                if let rpe = i.rpe, !rpe.isEmpty { RunEffortScale(rpe: rpe, domain: i.effortDomain).padding(.top, 24) }
                if let p = i.pace { RunPaceBand(pace: p).padding(.top, 22) }
            }
            if paused { Text(L.t("run.soFar")).rmText(.micro, RM.Palette.textoTerciario).padding(.top, 28) }
            HStack(alignment: .top, spacing: 12) {
                RunStat(value: Fmt.clock(recorder.movingTime), label: L.t(paused ? "run.stat.trainingTime" : "run.stat.totalTime"))
                RunStat(value: recorder.measuredMetres.map { Fmt.distance(km: $0 / 1000) } ?? "–", label: L.t("run.measuredLocal"))
                    .accessibilityIdentifier("run-local-distance")
            }
            .padding(.top, paused ? 12 : 20)
            if paused {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("run.pauseNote.title")).rmText(.rotulo)
                    Text(L.t("run.pauseNote.body")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.top, 20)
            } else if let c = current, let next = RunStepText.next(steps: steps, index: c.index) {
                nextCard(next, canSkip: { if case .metres = c.step.target { return recorder.location != .good }; return false }())
            }
            Spacer(minLength: 16)
            controls(paused: paused, gated: gate != nil)
        }
        .padding(.horizontal, RM.Space.gutter)
        .accessibilityElement(children: .contain).accessibilityIdentifier("screen-run")
    }

    /// `879:2010`: the session title and its day, centred; the GPS state at the right. (The chevron that minimises the run has no flow in
    /// V1: the run stays on screen until it is finished.)
    @ViewBuilder private var header: some View {
        ZStack {
            VStack(spacing: 1) {
                Text(session.map(TodayContent.title) ?? L.t("run.freeRun")).rmText(.subtitulo).lineLimit(1)
                if let d = session?.date ?? recorder.state?.sessionDate {
                    Text(Fmt.weekdayName(d).replacingOccurrences(of: "-feira", with: "") + ", " + Fmt.dayMonthShort(d)).rmText(.detalhe, RM.Palette.textoSecundario)
                }
            }
            .padding(.horizontal, 96)
            HStack { Spacer(); LocationChip(state: recorder.location) }
        }
        .frame(minHeight: 44)
        if recorder.location != .good {
            Text(L.t("location." + recorder.location.rawValue)).rmText(.detalhe, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity).padding(.top, 6)
        }
    }

    /// "A seguir" (`879:2084`): the next step; "Pular etapa" only where the recorder can move on (a distance step without a good signal).
    private func nextCard(_ text: String, canSkip: Bool) -> some View {
        HStack(spacing: 10) {
            Text(L.t("run.next")).rmText(.micro, RM.Palette.textoTerciario)
            Text(text).rmText(.rotulo).frame(maxWidth: .infinity, alignment: .leading)
            if canSkip {
                Button { recorder.advanceDistanceStep() } label: { Text(L.t("run.skipStep")).rmText(.rotulo, RM.Palette.textoSecundario) }
                    .buttonStyle(.plain).accessibilityIdentifier("run-skip-step")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.top, 18)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("run-next")
    }

    /// `879:2089` (running: Pausar) and `659:401` (paused: Encerrar, Retomar). Under a safety gate "Encerrar" stays one tap away.
    private func controls(paused: Bool, gated: Bool) -> some View {
        HStack(alignment: .bottom) {
            if paused || gated {
                RunControl(icon: .fechar, label: L.t("run.end")) { confirmFinish = true }.accessibilityIdentifier("run-finish")
            } else {
                Color.clear.frame(width: 56, height: 1)
            }
            Spacer()
            RunControl(icon: paused ? .play : .pausa, label: paused ? L.t("run.resume") : L.t("run.pause"), main: true) {
                paused ? recorder.resume() : recorder.pause()
            }
            .accessibilityIdentifier("run-pause")
            Spacer()
            Color.clear.frame(width: 56, height: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 20).padding(.bottom, 12)
    }
}
