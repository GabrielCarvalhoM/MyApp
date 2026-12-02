# i186-partial — #186 (Histórico: registro parcial não é "Não feito" na voz do atleta), frente C

## Figma `90oyvXHxxBQAvr1netov7S` (somente leitura, 02/12)
- Histórico / Lista (`687:2298`) e variantes (`687:3098`, `687:3404`, `687:4438`, `688:3330` semana fechada): nenhuma linha parcial. Toda
  linha de força mostra só o que o registro guarda ("7h00 · 42 min · 14 séries", `687:2418`; "41 min · 15 séries · supino 4 × 5 a 72,5 kg",
  `687:2442`), sem palavra de estado. Nenhuma linha da lista diz "Não feito".
- O estado parcial existe no treino concluído: `684:2695` "Concluído / Força · parcial (3 de 5 exercícios)" com "Etiqueta · Parcial"
  (`684:2739`) e "3 de 5 exercícios feitos"; `682:1464` "Corrida · limiar parcial" com `682:1495`. Esse rótulo depende do campo parcial do
  motor (FD-3 A, CCP-PLAN-1 #135, aberto): até lá o app não pode afirmá-lo, como já faz a linha `stopped` do Plano.
- "Não feita" só aparece em `688:3666` (Treino não feito), com "Você contou · Resposta: Não fiz": a palavra do atleta.

## Mudança
`HistoryLogged` (done / partial / notDone) lê só o registro: `completed == false` com algo declarado (minutos, uma série, uma distância) é
parcial. Linha e voz do parcial mostram só o declarado, sem palavra de estado; "Não feito" fica só para o registro sem nada declarado (o
"não fiz" do atleta). O ícone da linha e a marca do dia desenham como não feito só esse caso. Sem mudança de copy, motor ou contrato.

## Motor real (somente leitura)
`ios/Packages/RepMileUI/Tools/capture-engine.mjs` seção 10 (saída em `replay-output.txt`): Lucas começando na terça 1 dez; corrida de
terça com "Fiz só uma parte" (25 min) e a força de quarta com 2 séries declaradas e 30 min, como o app envia, com a triagem. O motor guarda as
duas linhas com `completed: false`, os minutos do atleta e só as séries declaradas (asserções no próprio script). Capturas:
`Captures/i186-partial-*`; as 38 capturas anteriores ficaram idênticas byte a byte; duas execuções dão os mesmos bytes.
Achado lateral (sem efeito no app): o validador do motor recusa (`LIMIT_EXCEEDED`, `limit: cycle`) um relato em que duas séries apontam
para o mesmo objeto `load` em JavaScript; o app codifica JSON, então cada série tem seu próprio objeto.

## Gates (código `63262ba9`, simulador RepMile-C-3, iOS 27.2, 02/12)
- RepMileUI unit (`sim.sh test --package ios/Packages/RepMileUI`): 383/383, incl. `HistoryPartialLogTests` 4/4 (cheio, parcial de força,
  parcial de corrida, nada declarado; linha e voz).
- `sim.sh all --sim RepMile-C-3`: build + launch + 125/125, incl. `HistoryProgressTests.testAPartialLogSaysOnlyWhatTheAthleteDeclared`
  (cenário `history-partial`, capturas do motor real).
- Escuro: o mesmo teste com `--appearance dark --only RepMileUITests/HistoryProgressTests/testAPartialLogSaysOnlyWhatTheAthleteDeclared`:
  1/1 (`dark-test-summary.json`).
- `guard.mjs`: 0 exigem aprovação · 0 proibidos. `swift-size.mjs`: 0 acima do limite.

## Screenshots (`screenshots/`, reduzidas, SHA256SUMS)
Linha do Histórico (`687:2298`) com força parcial "08:35 · 30 min · 2 séries · agachamento goblet 1 × 5 a 16 kg um implemento" e corrida
parcial "25:00"; detalhe "Você · 30 min" com as duas séries declaradas. Claro e escuro.

## Para a integração
`LiveDueJourneyTests.testDuePartialStrengthLogIsRecordedAndHistoryShowsOnlyTheDeclaredSets` vive em `claude/v1-ios-integration`, não na
frente C: depois do merge, trocar o comentário "#186" por asserções de que a linha não contém "Não feito" e contém "30 min · 2 séries", e de
que a voz do atleta não contém "Não feito".

## Revisão QRE #198 (CHANGES_NEEDED) — primeira etapa, código `17ea5ecd`
- P2-1: uma regra só para as duas marcas. `WeekSummary` lê o registro por `HistoryLogged` (parcial = `stopped`, "não fiz" = `missed`);
  `DayMark.filled` e `HistoryDayMark.filled` ficam cheias quando toda sessão do esporte no dia está feita ou parcial.
  `HistoryPartialRuleTests.testBothDayMarksFollowOneRule` compara as duas, dia a dia, em `history-partial` e em `P-logged-after-w0`.
  A faixa da semana no screenshot claro (`i186-687-2298-historico-parcial-claro.png`, refeito) mostra terça e quarta cheias, como a marca do dia.
  O screenshot escuro ainda é do código `63262ba9` (faixa vazada); será refeito na etapa seguinte.
- P3-1: `minutes <= 0` nunca aparece nem conta como declaração; só série com `reps` ou `load` conta; `stopReason` e `rpe` contam
  (`testTheEdgesOfStated`). P3-2: voz ATHLETE do conflito = "5 min" (`testTheConflictedAthleteVoiceSaysItsMinutes`). P3-3: documentado em
  `HistoryLogged` (km medidos com `completed: false` = parcial; a distância continua do aparelho).
- Gates em árvore limpa: RepMileUI unit 386/386; `--only HistoryProgressTests --only PlanAndSessionTests` 24/24.
