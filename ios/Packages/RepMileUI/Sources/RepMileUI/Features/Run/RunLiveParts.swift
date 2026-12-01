import CoachingPresentation
import RunRecorder
import SwiftUI

/// "Estrutura · a linha branca é o agora" (`879:2021`): every recorder step as a segment, its width the step's share of the prescribed
/// time (a distance step gets the mean width, its duration is not known), work blocks tall, the others thin; done steps solid, the current
/// one split at "now", the ones ahead dimmed. "Aquec." / "Desaq." under the ends when the plan has them. Decorative: the step line says it.
struct RunStepTimeline: View {
    let steps: [RecorderStep]
    let current: (index: Int, remaining: Double)?
    private static func seconds(_ s: RecorderStep) -> Double? { if case .seconds(let v) = s.target { return v }; return nil }
    private static func tall(_ s: RecorderStep) -> Bool { ["WORK", "STEADY", "STRIDES", "STRIDES_RELAXED_FAST"].contains(s.kind) }

    var body: some View {
        let known = steps.compactMap(Self.seconds)
        let mean = known.isEmpty ? 1 : known.reduce(0, +) / Double(known.count)
        let weights = steps.map { Self.seconds($0) ?? mean }
        let total = max(1, weights.reduce(0, +))
        VStack(spacing: 4) {
            GeometryReader { g in
                let gap: CGFloat = 4, usable = max(0, g.size.width - gap * CGFloat(max(0, steps.count - 1)))
                HStack(alignment: .center, spacing: gap) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                        let w = usable * CGFloat(weights[i] / total)
                        let h: CGFloat = Self.tall(s) ? 26 : 8
                        let done = current.map { i < $0.index } ?? true
                        let isNow = current?.index == i
                        let part = isNow ? CGFloat(1 - (current?.remaining ?? 0) / max(1, Self.seconds(s) ?? 1)) : 0
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: h > 8 ? 5 : 4).fill(done ? RM.Palette.corrida : RM.Palette.corridaPrevisto)
                            if isNow, Self.seconds(s) != nil {
                                RoundedRectangle(cornerRadius: h > 8 ? 5 : 4).fill(RM.Palette.corrida).frame(width: w * min(1, max(0, part)))
                                Rectangle().fill(RM.Palette.textoPrimario).frame(width: 2, height: 34).offset(x: w * min(1, max(0, part)) - 1)
                            }
                        }
                        .frame(width: w, height: h)
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 36)
            HStack {
                if steps.first?.kind == "WARMUP" { Text(L.t("run.timeline.warmup")).rmText(.tab, RM.Palette.textoTerciario) }
                Spacer()
                if steps.last?.kind == "COOLDOWN" { Text(L.t("run.timeline.cooldown")).rmText(.tab, RM.Palette.textoTerciario) }
            }
        }
        .accessibilityHidden(true)
    }
}

/// "Esforço" (`879:2042`): the prescribed effort on the 1–10 scale, its band lit. Only what the step's intensity holds.
struct RunEffortScale: View {
    let rpe: [Double]
    let domain: Code?
    var body: some View {
        let lo = rpe.first ?? 0, hi = rpe.last ?? lo
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.f("run.effort", Fmt.rpe(rpe) ?? "")).rmText(.titulo)
                Text(L.code("effort", domain).map { L.f("run.effort.detail", $0) } ?? L.t("run.effort.of10")).rmText(.detalhe, RM.Palette.textoSecundario)
                    .lineLimit(2)
            }
            HStack(spacing: 4) {
                ForEach(1...10, id: \.self) { n in
                    Capsule().fill(Double(n) >= lo && Double(n) <= hi ? RM.Palette.corrida : RM.Palette.fundoElevado2).frame(height: 8)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("run-effort")
    }
}

/// "Faixa" (`879:2065`): the prescribed pace band between "mais lento" and "mais rápido". No live marker and no "Na faixa": comparing the
/// iPhone's pace with the band is pending (K29, the measurement the plan does not use, GAP-16).
struct RunPaceBand: View {
    let pace: PaceBand
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(RM.Palette.fundoElevado2).frame(height: 6)
                    Capsule().fill(RM.Palette.corridaPrevisto).frame(width: g.size.width * 0.4, height: 6).offset(x: g.size.width * 0.3)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 14)
            HStack {
                Text(L.t("run.pace.slower")).rmText(.tab, RM.Palette.textoTerciario)
                Spacer()
                Text(Fmt.clock(pace.slowSecondsPerKm * (Fmt.usesMiles ? 1.609344 : 1))).rmText(.tab, RM.Palette.textoSecundario)
                Spacer()
                Text(Fmt.clock(pace.fastSecondsPerKm * (Fmt.usesMiles ? 1.609344 : 1))).rmText(.tab, RM.Palette.textoSecundario)
                Spacer()
                Text(L.t("run.pace.faster")).rmText(.tab, RM.Palette.textoTerciario)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.f("run.pace.band", Fmt.paceBand(fast: pace.fastSecondsPerKm, slow: pace.slowSecondsPerKm)))
        .accessibilityIdentifier("run-pace-band")
    }
}

/// A round control with its label under it (`879:2090`, `879:2094`, `659:402`): 84 pt in the run action colour for the main one, 56 pt
/// fundo/elevado for the others.
struct RunControl: View {
    let icon: RMIcon
    let label: String
    var main = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                RMIconView(icon, size: main ? 30 : 22).foregroundStyle(main ? RM.Palette.acaoCorridaTexto : RM.Palette.textoPrimario)
                    .frame(width: main ? 84 : 56, height: main ? 84 : 56)
                    .background(main ? RM.Palette.acaoCorrida : RM.Palette.fundoElevado, in: Circle())
                Text(label).rmText(.detalhe, RM.Palette.textoSecundario)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}

/// "GPS" (`879:2016`): a dot and "GPS", lit when the signal is good, muted otherwise. Never stops a run.
struct LocationChip: View {
    let state: LocationState
    var body: some View {
        HStack(spacing: 6) {
            // The state in words is the line under the title (`RunSessionScreen.header`); the chip only says whether GPS is good.
            Circle().fill(state == .good ? RM.Palette.corrida : RM.Palette.textoTerciario).frame(width: 6, height: 6)
            Text(L.t("run.gps")).rmText(.rotulo, state == .good ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
        }
        .padding(.leading, 10).padding(.trailing, 11).padding(.vertical, 8)
        .background(RM.Palette.fundoElevado, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.t("location." + state.rawValue))
        .accessibilityIdentifier("run-location-" + state.rawValue)
    }
}

/// "tempo total" / "distância" (`879:2074`): a number over its label.
struct RunStat: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).rmText(.numeroS).monospacedDigit().lineLimit(1)
            Text(label).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
