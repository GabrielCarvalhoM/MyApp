# CCP-ANCHOR-1 · O resultado recente chega completo ao motor (#179, lado do app)

**Origem:** registro SSCTR `audits/v1-engineering-orchestration-2026-11-26/results/i151-plan-quality/SSCTR_I179_I180_I153_RUN_START_DISTANCE_VARIETY.md`
(r1, 01/12), condição **A** ("App only, no science"), e o achado já listado em `i109-ccp-onb/CCP-ONB-1.md` §4 ("Resultado recente como maior
corrida: o motor lê `sport`, `completed`, `durationMinutes`/`time`; o contrato envia `seconds` e não envia `sport`/`completed`").
Pedido de implementação do orquestrador (integração) em 01/12. **CoachingCore: nenhum byte alterado.** As condições B (regra do motor) e C
(apresentação da faixa leve) do registro SSCTR ficam para um CCP de Core e não estão aqui.

## Mudança de contrato (aditiva)

| Campo | Tipo | Quando vai | Quando é omitido |
|---|---|---|---|
| `PerformanceAnchor.sport` | `String?` | `"RUN"`: o resultado das telas 23/24 é sempre de corrida | — (só existe anchor quando o atleta corre) |
| `PerformanceAnchor.completed` | `Bool?` | `true` quando 24 "aguentou bem" = sim e o tipo é RACE_RESULT, TIME_TRIAL ou FIELD_TEST | não aguentou bem / não respondido: **omitido, nunca `false`** |
| `PerformanceAnchor.durationMinutes` | `Double?` | o tempo que o atleta deu em 23 (min + s/60), nas mesmas condições de `completed` | idem |

`nil` é omitido na codificação; nenhum valor inventado. `CoachingContract.version` RM-ABC-CONTRACT-2 → **RM-ABC-CONTRACT-3**. Projeções e
fixtures compartilhadas sem mudança.

## O que o motor faz com isso (replay, sem mudança de regra)

- `r6-intake` V1CP E2 passa a ler o resultado como uma corrida recente de N minutos **somente** quando a maior corrida recente não foi
  informada (ex.: "Já corri e parei", em que 21 não é perguntada). Nesse caso ele grava `recentRun.longestFromRace` e o revela em
  `uncertainty` (`performanceAnchors`). Uso: teto do longão da semana 1 e referência do teto de sessão única; nunca classe, ritmo ou volume.
- A calibração (RC) lê a mesma evidência: ela lê `seconds` primeiro e trata `completed` ausente como concluído. Status, evidência e faixas
  são iguais com e sem as chaves novas (asserção no teste).
- Quando 21 foi respondida (dias, minutos, maior corrida), os minutos semanais chegam e definem a classe (EASY_CURRENT 40/40/60 no
  replay); o resultado não é necessário para a maior corrida (regra do motor). O início de "2,4 km" do registro SSCTR vem de minutos
  semanais ausentes, não do resultado.

## Evidência

- `AnchorEngineReplayTests` (CoachingPresentation, macOS): Swift codifica → fronteira real (`Facade/e2e-runner.mjs`) → o que o motor leu.
  Entrada e saída: `replay-anchor-input-swift-encoded.json`, `replay-anchor-output-engine.json`.
- `coachinghost-replay.mjs` → `coachinghost-replay.txt`: as mesmas entradas codificadas pelo Swift pela fachada do CoachingHost
  (`entry.mjs`, a superfície que o host Swift chama).
- `OnboardingAnchorTests` (RepMileUI): o rascunho do onboarding só marca `completed` com "aguentou bem"; minutos semanais respondidos vão.
- Gates: `gates.txt`.
