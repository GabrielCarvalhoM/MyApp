# Validação pós-integração (#148)

Registro da passagem que leva uma issue de `Integrated` a `Verified` (docs/engineering/WORKFLOW.md §2a). Cada linha da tabela de builds é
um commit da branch de integração em que os gates rodaram no **app composto**. Só um commit com **PASS** pode virar a build verificada
do fundador (`tools/orchestration/verified.sh advance`; checkout em `~/Documents/RepMile-Verified`).

## Builds da integração

| commit | data | gates no app composto | resultado | observação |
|---|---|---|---|---|
| `a507102e` | 01/12 | `sim.sh all` RepMile-INT 96/96 (manifest 20261201T123525Z, árvore limpa) · CoachingCore 1952/1952 · pacotes Swift: CoachingPresentation 40, HealthKitIngest 165, IntegrationContracts 10, RunRecorder 14, CoachingHost 72 (0 falhas, 1 opt-in de Keychain real pulado) | PASS | composição antes do sync C 4: onboarding e Plano ainda da frente C anterior (#101/#102 fora) |

## Pendências por issue Integrated (auditoria de 01/12, decidida issue a issue)

Nada aqui foi promovido por número de testes, CI verde, revisão de código ou merge. Classe = o que ainda falta provar.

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
| #6 fixtures | composição | decidir se o critério ainda vale com as portas reais (#16) |
| #16 portas reais | composição | jornada real do #18 no commit integrado mais recente |
| #37 · #58 · #59 · #61 · #68 · #72 | fluxo/segurança | jornada no app composto do commit integrado (os testes existem; falta o registro por issue) |
| #73 orientação do motor | fluxo/segurança | condições #79 (PR #117) e #87 |
| #74 triagem | decisão + visual | #114 (visual), #79, #87 |
| #76 seguimentos do #63 | fluxo | #92 |
| #83 testes ao vivo isolados | — | **Verified** em `a507102e` (sim.sh all 96/96) |
| #85 retryLater | contrato | HealthKitIngest no commit integrado; condição de release R-3 |
| #49 condições do CoachingHost | contrato | P2-1/P2-2/P3-4 e CCP-A-05 (#28) ainda abertos na issue |
| #109 CCP-ONB-1 | — | **Verified** em `a507102e` (CoachingPresentation 40/40, CoachingHost 72/0, app composto 96/96); as telas que usam o contrato seguem no #8 |
| #112 governança da missão | — | **Verified** em `a507102e`: CURRENT_MISSION/CLAUDE/AGENTS dizem que a implementação está autorizada |
