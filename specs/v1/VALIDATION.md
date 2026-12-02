# Validação pós-integração (#148)

Registro da passagem que leva uma issue de `Integrated` a `Verified` (docs/engineering/WORKFLOW.md §2a). Cada linha da tabela de builds é
um commit da branch de integração em que os gates rodaram no **app composto**. Só um commit com **PASS** pode virar a build verificada
do fundador (`tools/orchestration/verified.sh advance`; checkout em `~/Documents/RepMile-Verified`).

## Builds da integração

| commit | data | gates no app composto | resultado | observação |
|---|---|---|---|---|
| `5235013b` | 02/12 | `sim.sh all` RepMile-C-4 164/167 (árvore limpa) · evidência no PR #197 (`audits/v1-ios-post-integration-2026-12-02/results/live-journeys/validate-20261202/`) | 3 falhas: 72a (#160), 72c (#161 + #160) e `testRealOnboardingCreatesAPlanThenErase…`, que estourou os 300 s com a máquina carregada e passou sozinho em 326 s | Passagem #148: 6 cards Verified (#68, #76, #109, #127, #61, #126), 3 de volta para Ready (#6, #74, #120); os demais seguem em Integrated, com o motivo registrado em cada card |
| `f929680a` | 01/12 | `sim.sh all` RepMile-C-3 155/155 (árvore limpa; inclui as jornadas ao vivo de onboarding e a de segurança #158) · RepMileUI unit 308/308 · CoachingCore 1952/1952 · pacotes Swift sem falha (CoachingHost 72, 1 opt-in pulado) · evidência `audits/v1-engineering-orchestration-2026-11-26/results/validation/f929680a/` | PASS | sync C 4 + #158 + #149; #159/#160 ainda na frente C |
| `a507102e` | 01/12 | `sim.sh all` RepMile-INT 96/96 (manifest 20261201T123525Z, árvore limpa) · CoachingCore 1952/1952 · pacotes Swift: CoachingPresentation 40, HealthKitIngest 165, IntegrationContracts 10, RunRecorder 14, CoachingHost 72 (0 falhas, 1 opt-in de Keychain real pulado) · RepMileUI unit 191/191 (`-scheme RepMileUI`, fora do `sim.sh all`) | PASS | composição antes do sync C 4: onboarding e Plano ainda da frente C anterior (#101/#102 fora) |

## Pendências por issue Integrated (auditoria de 01/12, decidida issue a issue)

Padrão (fundador, 01/12): Verified só com o app buildado do commit integrado executando o cenário com a composição real e o comportamento observado (WORKFLOW §2a). Nada aqui foi promovido por número de testes, CI verde, revisão de código ou merge. Classe = o que ainda falta provar.

| issue | classe | falta |
|---|---|---|
| #1 CoachingHost | hardware | aparelho bloqueado e reinstalação no app integrado (#19) |
| #2 HealthKitIngest | hardware | autorização real e background delivery (#19) |
| #11 RunRecorder | hardware | GPS real, pausa, morte do processo (#19) |
| #38 retomada sob bloqueio | hardware | iPhone (#19) |
| #48 achados P3 do HealthKitIngest | hardware | iPhone R2-03 (#19) |
| #63 background delivery | hardware | iPhone (#19) |
| #4 shell · #5 design system · #7 navegação e estados | visual | screenshots do app composto × Figma (MATCH); #145 (tab bar) |
| #8 onboarding | visual | sync C 4 (#101 ainda não está na integração), screenshots × Figma |
| #9 Hoje | visual | #146 (hero), #147 (sem turnos), screenshots × Figma |
| #10 Plano | visual | #102 + sync C 4, #143 (menu), screenshots × Figma |
| #12 execução · #13 histórico/perfil | visual | screenshots do app composto × Figma |
| #6 fixtures | PARTIAL | FixtureReplayTests ×6 decodificam as 109 fixtures; falta renderizar tela/preview por fixture (só Hoje passa por TodayContent) |
| #16 portas reais | — | **Verified** em `a507102e` |
| #59 · #68 · #72 | fluxo/segurança | **regredidos em 01/12** (prova era unit/replay/UI com fixture): falta a jornada ao vivo no app composto (#18) |
| #37 registro de força | visual | comportamento provado em `a507102e`; falta o controle "Fiz como prescrito" × Figma (depois do sync C 4) |
| #58 reler depois de escrever | visual | comportamento provado em `a507102e`; falta a exibição do erro de consentimento × Figma (depois do sync C 4) |
| #61 padrões do onboarding | SSCTR | comportamento provado em `a507102e`; falta o veredito SSCTR dos outros valores iniciais (PR #64) e a tela de INVALID_INPUT × Figma |
| #73 orientação do motor | fluxo/segurança | condições #79 (PR #117) e #87 |
| #74 triagem | decisão + visual | #114 (visual), #79, #87 |
| #76 seguimentos do #63 | fluxo | #92 |
| #83 testes ao vivo isolados | — | **Verified** em `a507102e` (sim.sh all 96/96) |
| #85 retryLater | fluxo | **regredido em 01/12** (prova era teste de pacote): falta provocar a falha de gravação no app composto e ver o reenvio (ou #19) |
| #49 condições do CoachingHost | bloqueado | P2-1/P2-2/P3-4/P3 provados em `a507102e`; falta CCP-A-05 (#28, aguarda o fundador; `Requests/Intake.swift:48` ainda diz "A sets it from the authenticated account") e o Release no aparelho (#19) |
| #109 CCP-ONB-1 | fluxo | **regredido em 01/12** (prova era contrato): falta o onboarding do app composto mandando os campos novos ao motor real (depois do sync C 4) |
| #112 governança da missão | — | **Verified** em `a507102e`: CURRENT_MISSION/CLAUDE/AGENTS dizem que a implementação está autorizada |

## Lacunas de cobertura encontradas na verificação

- RepMileUI unit (191) não roda no `sim.sh all` (o scheme RepMile não tem a ação de teste): a passagem roda `xcodebuild test -scheme RepMileUI` em `ios/Packages/RepMileUI`.
- Nenhuma jornada Swift → JSC ao vivo grava relato ou correção do atleta; a prova contra o motor real de #59/#68/#72 é um replay em Node (#59 ligado ao Swift por golden request). Registrado no #18.
