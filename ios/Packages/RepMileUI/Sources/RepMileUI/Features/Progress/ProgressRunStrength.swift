import CoachingPresentation
import SwiftUI

/// "Corrida · capacidade atual estimada" (`728:331`) for the plan's race distance: the range is the message (central never alone, never a
/// promise). No goal marker: the goal time is not in the contract (K2). An unavailable estimate shows its reason, never a number; no
/// estimate at all shows the card's empty state (#208).
struct ProgressCapacityCard: View {
    let capacity: ProgressCardStates.Capacity
    var more: (() -> Void)?
    private var kind: String { capacity.kind }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.f("progress.capacity.label", L.code("event", Code(raw: kind)) ?? kind)).rmText(.micro, RM.Palette.textoTerciario)
            if let estimate = capacity.estimate, estimate.status.raw == "AVAILABLE", let lo = estimate.lowSeconds, let hi = estimate.highSeconds {
                Text(Fmt.clock(lo) + "–" + Fmt.clock(hi)).rmText(.numeroXL).lineLimit(1).minimumScaleFactor(0.6)
                HStack { Spacer(); Text(L.t("progress.capacity.faster")).rmText(.tab, RM.Palette.textoTerciario) }
                band(lo: lo, hi: hi, central: estimate.centralSeconds)
                if let c = estimate.centralSeconds {
                    Text(L.f("progress.capacity.note", Fmt.clock(c))).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
            } else if let estimate = capacity.estimate {
                Text(L.code("progress.estimate.unavailable", estimate.reason) ?? L.t("progress.estimate.unavailable")).rmText(.detalhe, RM.Palette.textoSecundario)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ProgressEmptyText(key: capacity.emptyKey)
            }
            if let more {
                RMDivider().padding(.top, 6)
                Button(action: more) { ChevronRow(title: L.t("progress.capacity.more"), detail: nil) }
                    .buttonStyle(.plain).accessibilityIdentifier("progress-more-run")
            }
        }
        .padding(.top, 28)
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-capacity")
    }

    private func band(lo: Double, hi: Double, central: Double?) -> some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Rectangle().fill(RM.Palette.linhaBase).frame(height: 1)
                    Capsule().strokeBorder(RM.Palette.corrida, lineWidth: 1.5).background(Capsule().fill(RM.Palette.corridaSuave))
                        .frame(width: g.size.width * 0.8, height: 14).offset(x: g.size.width * 0.1)
                    if let c = central, hi > lo {
                        Circle().fill(RM.Palette.textoPrimario).frame(width: 9, height: 9)
                            .offset(x: g.size.width * (0.1 + 0.8 * CGFloat((c - lo) / (hi - lo))) - 4.5)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 18)
            HStack {
                Text(Fmt.clock(lo)).rmText(.detalhe, RM.Palette.textoTerciario)
                Spacer()
                if let c = central { Text(L.f("progress.capacity.central", Fmt.clock(c))).rmText(.detalhe, RM.Palette.textoSecundario); Spacer() }
                Text(Fmt.clock(hi)).rmText(.detalhe, RM.Palette.textoTerciario)
            }
            .padding(.horizontal, 8)
        }
        .accessibilityHidden(true)
    }
}

/// "Força · cargas principais" (`728:355`): per exercise, the latest logged load at its most logged repetitions, the change since the
/// first comparable record, and the last three loads as small bars. Descriptive: no 1RM, no recommendation.
struct ProgressLoadsCard: View {
    let state: CardState<[LoadProgress]>
    var more: (() -> Void)?
    var body: some View {
        RMCard {
            Text(L.t("progress.loads.label")).rmText(.micro, RM.Palette.textoTerciario)
            switch state {
            case .value(let loads):
                ForEach(Array(loads.enumerated()), id: \.element.exerciseId) { i, l in
                    if i > 0 { RMDivider() }
                    row(l)
                }
            case .empty(let key): ProgressEmptyText(key: key)
            }
            if let more {
                RMDivider()
                Button(action: more) { ChevronRow(title: L.t("progress.loads.more"), detail: nil) }
                    .buttonStyle(.plain).accessibilityIdentifier("progress-more-strength")
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-loads")
    }

    private func row(_ l: LoadProgress) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(l.name).rmText(.subtitulo)
                HStack(spacing: 0) {
                    Text(L.f("session.setsReps", "\(l.latest.sets)", "\(l.reps)")).rmText(.detalhe, RM.Palette.textoSecundario)
                    if let delta = l.deltaText, let first = l.sessions.first {
                        Text(" · ").rmText(.detalhe, RM.Palette.textoSecundario)
                        Text(delta).rmText(.detalhe, l.delta > 0 ? RM.Palette.positivo : RM.Palette.textoSecundario)
                        Text(" " + L.f("progress.loads.since", Fmt.dayMonthShort(first.date))).rmText(.detalhe, RM.Palette.textoSecundario)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            sparkBars(l.sessions.suffix(3).map(\.top))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(l.loadText).rmText(.numeroS)
                Text(l.unitText).rmText(.detalhe, RM.Palette.textoSecundario)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func sparkBars(_ v: [Double]) -> some View {
        let lo = (v.min() ?? 0) * 0.9, hi = v.max() ?? 1
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(v.enumerated()), id: \.offset) { _, x in
                RoundedRectangle(cornerRadius: 1).fill(RM.Palette.forca)
                    .frame(width: 5, height: hi > lo ? 6 + 12 * CGFloat((x - lo) / (hi - lo)) : 12)
            }
        }
        .frame(height: 18, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// "Estimativas de prova" (Corrida, `729:478`): every distance the engine estimates, range first; an unavailable one says why.
struct ProgressEstimatesCard: View {
    let state: CardState<[String: DistanceEstimate]>
    private var estimates: [String: DistanceEstimate] { if case .value(let e) = state { e } else { [:] } }
    var body: some View {
        RMCard {
            Text(L.t("progress.estimates.title")).rmText(.subtitulo)
            if case .empty(let key) = state { ProgressEmptyText(key: key) }
            ForEach(["5K", "10K", "HALF_MARATHON", "MARATHON"].filter { estimates[$0] != nil }, id: \.self) { k in
                let e = estimates[k]!
                HStack(alignment: .firstTextBaseline) {
                    Text(L.code("event", Code(raw: k))?.capitalizedFirst ?? k).rmText(.rotulo, RM.Palette.textoSecundario).frame(width: 110, alignment: .leading)
                    if e.status.raw == "AVAILABLE", let lo = e.lowSeconds, let hi = e.highSeconds {
                        Text(Fmt.clock(lo) + "–" + Fmt.clock(hi)).rmText(.numeroS)
                    } else {
                        Text(L.code("progress.estimate.unavailable", e.reason) ?? L.t("progress.estimate.unavailable")).rmText(.detalhe, RM.Palette.textoTerciario)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
            Text(L.t("progress.estimates.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-estimates")
    }
}

/// "Resultados e marcas registradas" (Corrida, `729:478`): results the athlete ran, never estimates.
struct ProgressResultsCard: View {
    let state: CardState<[RunResult]>
    private var results: [RunResult] { if case .value(let r) = state { r } else { [] } }
    var body: some View {
        RMCard {
            Text(L.t("progress.results")).rmText(.subtitulo)
            if case .empty(let key) = state { ProgressEmptyText(key: key) }
            ForEach(Array(results.enumerated()), id: \.offset) { _, x in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text([L.code("progress.result", x.kind), x.distanceKm.map { Fmt.distance(km: $0) }].compactMap { $0 }.joined(separator: " · ")).rmText(.rotulo)
                        if let d = x.date { Text(Fmt.shortDate(d)).rmText(.detalhe, RM.Palette.textoSecundario) }
                    }
                    Spacer()
                    if let s = x.seconds { Text(Fmt.clock(s)).rmText(.numeroS) }
                }
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-results")
    }
}

/// "Séries por grupo" (Força, `730:748`): planned and executed sets by primary muscle, descriptive only.
struct ProgressStrengthExposureCard: View {
    let state: CardState<ProgressCardStates.Exposure>
    var body: some View {
        RMCard {
            Text(L.t("progress.strength")).rmText(.subtitulo)
            switch state {
            case .value(let v): bars(v.exposure, v.planned)
            case .empty(let key): ProgressEmptyText(key: key)
            }
            Text(L.t("progress.strength.note")).rmText(.detalhe, RM.Palette.textoTerciario)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-strength")
    }

    @ViewBuilder private func bars(_ exposure: StrengthExposure, _ planned: [String: Double]) -> some View {
        let maxV = max(1, planned.values.max() ?? 1)
        ForEach(planned.keys.sorted().filter { L.code("muscle", Code(raw: $0)) != nil }, id: \.self) { k in
            HStack(spacing: 8) {
                Text(L.code("muscle", Code(raw: k)) ?? "").rmText(.detalhe, RM.Palette.textoSecundario).frame(width: 130, alignment: .leading)
                GeometryReader { g in
                    Capsule().fill(RM.Palette.forcaPrevisto).frame(width: g.size.width * CGFloat((planned[k] ?? 0) / maxV), height: 6)
                        .overlay(alignment: .leading) {
                            Capsule().fill(RM.Palette.forca).frame(width: g.size.width * CGFloat((exposure.executed?.byPrimaryMuscle?[k] ?? 0) / maxV), height: 6)
                        }
                        .frame(maxHeight: .infinity)
                }
                .frame(height: 12)
                // `730:748` "9 de 9": executed of planned (Visual #213 P2), never the planned figure alone.
                Text(L.f("progress.constancy.cell", Fmt.number(exposure.executed?.byPrimaryMuscle?[k] ?? 0), Fmt.number(planned[k] ?? 0)))
                    .rmText(.tab, RM.Palette.textoSecundario).lineLimit(1).fixedSize()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// #208: a card's empty state, the milestone after which it has something to show (never a number, never a date).
struct ProgressEmptyText: View {
    let key: String
    var body: some View {
        Text(L.t(key)).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("progress-empty")
    }
}
