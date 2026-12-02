import CoachingPresentation
import SwiftUI

/// "Não estou 100%" (Figma 72; F08 Situation 1). Condition → the engine's signs for it → the eligibility screen (every entry point, #72:
/// the engine routes no sign, red flags included, without it) → the intents the engine accepts for it → submit, on as soon as the screen
/// is answered. The answer decides; the UI shows its state (BLOCKED, ASK, kept). State, the read of the set
/// and the write live in `NotFeeling100ViewModel`; this view renders them.
struct NotFeeling100Flow: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: NotFeeling100ViewModel

    init(viewModel: NotFeeling100ViewModel) { _viewModel = State(initialValue: viewModel) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if case .outcome(let outcome) = viewModel.phase { outcomeView(outcome) }
                    else if case .needsAnswers = viewModel.phase { needsAnswers }
                    else if let set = viewModel.questionSet { questions(set) } else { conditions }
                }
                .padding(RM.Space.gutter)
            }
            .background(RM.Palette.fundoApp.ignoresSafeArea())
            .navigationTitle(L.t("nf.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // `805:354`: the kept result goes back with a chevron; the questions close with ✕.
                    if case .outcome(.kept) = viewModel.phase {
                        Button { dismiss() } label: { RMIconView(.chevronEsquerda, size: 18) }.accessibilityLabel(L.t("common.back"))
                            .accessibilityIdentifier("nf-back-kept")
                    } else {
                        Button { dismiss() } label: { RMIconView(.fechar, size: 18) }.accessibilityLabel(L.t("common.close"))
                    }
                }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("flow-not-feeling-100")
    }

    /// "Não estou 100% · o que está acontecendo?" (Figma `843:1631`): one option marked (nothing marked at first), then "Continuar".
    private var conditions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("nf.condition")).rmText(.manchete).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
            ForEach(NotFeeling100ViewModel.conditionOrder, id: \.self) { c in
                let on = viewModel.selection == c
                Button { viewModel.selection = c } label: {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("condition." + c.rawValue)).rmText(.subtitulo)
                            Text(L.t("condition." + c.rawValue + ".detail")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        ZStack {
                            Circle().strokeBorder(on ? .clear : RM.Palette.linhaBase, lineWidth: 1.5)
                            if on { Circle().fill(RM.Palette.agora); RMIconView(.check, size: 14).foregroundStyle(RM.Palette.agoraSobre) }
                        }
                        .frame(width: 24, height: 24)
                    }
                    .padding(.leading, 14).padding(.trailing, 16).padding(.vertical, 14)
                    .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(on ? RM.Palette.agora : .clear, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.reading)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("condition-\(c.rawValue)")
            }
            Text(L.t("nf.condition.footnote")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
            PlainPrimaryButton(title: L.t("common.continue"), enabled: viewModel.selection != nil && !viewModel.reading) { Task { await viewModel.continueWithSelection() } }
                .padding(.top, 16)
                .accessibilityIdentifier("nf-continue")
        }
    }

    @ViewBuilder private func questions(_ set: WarningSignQuestionSet) -> some View {
        @Bindable var vm = viewModel
        SignQuestionnaire(title: L.t("signs.title"), signs: set.warningSigns, answers: $vm.answers)
        EligibilityForm(screen: $vm.eligibility).disabled(viewModel.sending)
        Text(L.t("ob.eligibility.body")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("nf.intent")).rmText(.titulo)
            ForEach(viewModel.intents, id: \.self) { i in
                Button { viewModel.intent = i } label: {
                    HStack {
                        Text(L.t("intent." + i.rawValue)).rmText(.corpo)
                        Spacer()
                        if viewModel.intent == i { RMIconView(.check, size: 16).foregroundStyle(RM.Palette.positivo) }
                    }
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain).accessibilityIdentifier("intent-\(i.rawValue)")
            }
        }
        PrimaryActionButton(L.t("nf.send"), icon: .check, enabled: viewModel.canSend) { Task { await viewModel.send { change in withAnimation { change() } } } }
            .accessibilityIdentifier("nf-send")
    }

    private var needsAnswersBanner: some View {
        StateBanner(tone: .neutral, icon: .lista, title: L.t("state.needsInput.title"), message: L.t("nf.needsAnswers")).accessibilityIdentifier("nf-needs-answers")
    }

    /// The engine asked for more: back to the same questions, answers kept.
    @ViewBuilder private var needsAnswers: some View {
        needsAnswersBanner
        SecondaryPillButton(L.t("ob.back")) { viewModel.back() }.accessibilityIdentifier("nf-back")
    }

    @ViewBuilder private func outcomeView(_ o: NotFeeling100ViewModel.Outcome) -> some View {
        switch o {
        case .kept: kept
        case .modified: StateBanner(tone: .neutral, icon: .repetir, title: L.t("nf.title"), message: L.t("nf.modified")).accessibilityIdentifier("nf-modified")
        // The engine records nothing with this route (#72 replay: recorded=0): never "o seu registro continua guardado" (#68's banner).
        case .blocked(let guidance): ClinicalRouteBanner(reportKept: false, guidance: guidance).accessibilityIdentifier("nf-blocked")
        case .needsAnswers: needsAnswersBanner
        // #175 A: before the plan's first day the engine holds the declaration (HOLD, nothing recorded): said as such (`1791:7728`), never
        // "Falta uma resposta sua" (`598:2601`). After the start, #160's reading stands (QRE #187 P3-1).
        case .held:
            if let start = viewModel.heldBeforeStart {
                NotFeelingNotSaved(startsOn: start, today: viewModel.planDay, noSign: viewModel.noWarningAnswered, close: { dismiss() })
            } else {
                StateBanner(tone: .neutral, icon: .lista, title: L.t("state.needsInput.title"), message: L.t("state.needsInput.body")).accessibilityIdentifier("nf-held")
            }
        case .failed(let c): StateBanner(tone: .neutral, icon: .repetir, title: L.t("state.opError.title"), message: c == "CONFLICT_STALE_VERSION" ? L.t("state.stale.body") : L.t("state.opError.body"))
        }
        if o != .kept && !(o == .held && viewModel.heldBeforeStart != nil) { SecondaryPillButton(L.t("common.close")) { dismiss() } }
    }

    /// "Não estou 100% · nenhum sinal, plano mantido" (Figma `805:354`). The "o que você pode fazer hoje" rows wait for their flows (#102 SPEC).
    @ViewBuilder private var kept: some View {
        VStack(alignment: .leading, spacing: 10) {
            if viewModel.allAnsweredNo, let n = viewModel.lastSet?.warningSigns.count {
                Text(L.f("nf.kept.count", "\(n)", "\(n)")).rmText(.micro, RM.Palette.textoTerciario)
            }
            Text(L.t("nf.kept.title")).rmText(.manchete).accessibilityAddTraits(.isHeader)
            Text(L.t("nf.kept.body")).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 4) {
                Text(L.t("nf.kept.notAssessment.title")).rmText(.subtitulo)
                Text(L.t("nf.kept.notAssessment.body.interim")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.top, 10)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nf-kept")
        PlainPrimaryButton(title: L.t("nf.kept.action")) { dismiss() }.padding(.top, 12).accessibilityIdentifier("nf-kept-close")
    }
}
