# CCP-PLAN-1 · Levantamento campo a campo (fase 1, #135)

**Origem:** issue #135 e o comentário FD-16 (30/11); decisões do fundador no #132 (FD-1 A, FD-3 A, FD-4 A, FD-6, FD-7 A progressivo, FD-8 A,
FD-10 A). Lacunas descritas na SPEC do #102 §4, §6 e §7 (`origin/claude/v1-ios-swiftui-i102-plan`,
`audits/v1-ios-swiftui-2026-11-26/results/i102-plan/SPEC.md`).

**Escopo:** só o levantamento. Nenhum byte de CoachingCore, IntegrationContracts, CoachingPresentation ou do app mudou. Os formatos abaixo são
**propostas** para a fase 2 (CCP §11) e não foram implementados.

**Base:** integração `c098470b`. O CCP-ONB-1 (#109, PR #121, `RM-APP-PROJECTIONS-2`) ainda não está na integração. A fase 2 parte dele e sobe
para `RM-APP-PROJECTIONS-3` / `RM-ABC-CONTRACT-3`.

**Evidência:** `probes/*.mjs` rodam o motor real pela fronteira de integração (`createIntegration` + `api.mjs`, o mesmo `athlete()` do
`e2e-runner.mjs`) sobre atletas sintéticos em memória. A saída de cada probe está no `.txt` de mesmo nome. `probes/runner-fd16-input.mjs`
passa o caso FD-16 pelo próprio `Facade/e2e-runner.mjs` (`runner-fd16-output.txt`). Para reproduzir, rode
`node probes/<probe>.mjs` a partir desta pasta, com Node 24. A saída é determinística.

## Resumo

| Campo | O motor produz? | Exposto hoje? | Caminho | SSCTR | Esforço |
|---|---|---|---|---|---|
| FD-1 Treino-chave | **Sim**: `session.key` (e `essential`) no programa | Não: `planView` descarta | CCP de apresentação | Sim (significado do `key` visível ao atleta) | P |
| FD-3 Parcial | **Sim**: `row.partial` gravado no registro pelo próprio binding | Não: `loggedEntries` descarta | CCP de apresentação | Sim (leve: rótulo de parada com minutos) | P–M |
| FD-4 Origem da sessão movida | **Sim**: `moved.from` no destino, `movedTo` + `SKIPPED` na origem | Não: `planView` descarta | CCP de apresentação | Não (fato do registro; QRE) | P |
| FD-6 Horário da largada | **Não** (só passa sem validação; perde-se numa troca de objetivo) | — | Fato do atleta guardado pelo app (frente A). Sem CCP no motor | Não | M |
| FD-7 Motivos das narrativas | **Em parte**: códigos de fase, semana provisória, gates e ação da revisão gravados; avisos do fechamento de bloco não | Só `phase` | CCP de apresentação (progressivo) + texto por código | Sim (texto por código) | M por fatia |
| FD-8 Diferença de força da proposta | **Sim** (os dois lados): plano em vigor e `pending.proposal` completos no registro | Não: `presentation().pending` só traz corridas | CCP de apresentação (diferença estrutural) | Sim (título e resumo) | M |
| FD-10 Alternativas de exercício | **Em parte**: o catálogo congelado lista substitutos e o motor valida a escolha (`substitution.to`). A lista exata de válidas não sai do motor | Não | CCP de apresentação (catálogo + exclusões do registro + validação pelo motor). Emenda só se a lista exata for exigida | Sim (obrigatória pelo FD-10) | M (L com emenda) |
| FD-16 Sessão passada sem relato | **Sim** pelos fatos do registro (`status`, data, nenhuma linha). A leitura interna do motor (`MISSED`) não é exportada | Os fatos sim; a leitura pronta não | CCP de apresentação (estado de registro por sessão) | Não (QRE) | P |

P = até ~0,5 dia; M = 1–2 dias; L = 3 dias ou mais. Cada estimativa inclui fachada, tipos Swift, fixtures capturadas, testes de contrato,
bundle de A reconstruído e gates. As revisões SSCTR/QRE ficam fora da estimativa. Nenhum campo pede emenda no CoachingCore para a V1. A
única emenda possível, opcional, é a do FD-10, explicada abaixo.

**Proposta de corte da fase 2:** uma projeção `sessionMarks` (FD-1, FD-3, FD-4, FD-16, P–M no total) + `weekPlan` ampliado (FD-7, fatia 1) +
`pendingChange` (FD-8) + `exerciseAlternatives` (FD-10). O FD-6 fica fora do CCP da fachada e vai para a frente A.

## Achado fora da lista (honestidade de hoje)

O motor lê uma corrida **interrompida com minutos** (`completed:false, minutes:12`) como **PARCIAL**, não como não feita
(`r6-adaptation.mjs:239`; no probe 09, a revisão da semana registra `EASY … (PARTIAL,PARTIAL,MISSED)`). A SPEC do #102 marca "Não feita" sempre que
`completed == false`. Uma parada com minutos aparece hoje como "Não feita", contra a leitura do motor. A correção vem com o FD-3. Até lá, a regra
do #102 deve tratar `completed == false` com `minutes > 0` ou com séries registradas como "feita em parte / sem rótulo", nunca como "Não feita".
Fica com o QRE do #102.

---

## FD-1 · Treino-chave ("Chave", `509:115`; "Treino-chave", página 31)

**Fonte no motor.** Cada sessão do programa tem `key` e `essential` booleanos:
- corrida: `LONG` e `QUALITY` com `key:true` (`r6-program.mjs:435`, `:438`), `RACE_TOUCH` (`:1046`), longão e qualidade do polimento (`:1053`,
  `:1054`), prova (`:1190`); fácil e trote com `key:false` (`:447`); o retorno marca só o longão (`:428`);
- força: `key = heavy && alguma linha MAIN de SQUAT ou HINGE` (`r6-program.mjs:1184`);
- adaptações zeram o `key` quando rebaixam a sessão (`r6-composition.mjs:46`, `:109`, `:119`, `:130`, `:203–207`;
  `r6-prescription.mjs:121`).

O mesmo campo decide o que o motor move: só sessão `key` é movida, e só para um dia sem `key` (`r6-composition.mjs:61`, `:86`, `:97`).
É o campo semântico do domínio que o FD-1 A pede, não uma derivação de `role`.

**Exposto?** Não. `planView` monta a sessão só com `id,date,sport,role,turn,optional,status,executable,projected,prescription,explanation`
(`boundary/views.mjs:55`). Captura: `probe-01` ("session keys in record" × "PLANVIEW session keys") e `runner-fd16-output.txt`.

**Captura (probe-01, atleta A, semana 0):** `w0-str-d2 STRENGTH_FULL_A key=true`, `w0-str-d5 STRENGTH_FULL_B key=true`, `w0-run-d6 LONG key=true`, as
três fáceis `key=false`.

**Formato mínimo (aditivo):** em `sessionMarks(doc)`, por sessão: `key: Bool`, lido de `program.weeks[].sessions[].key`, nunca de `role`.
`essential` fica fora até uma tela pedir.

**SSCTR:** sim. O registro de semana 0 marca as duas sessões de força de estabelecimento como `key` (por terem agachamento ou levantamento
terra como MAIN). O SSCTR confirma que mostrar "Chave" ao atleta nesse caso é correto, ou define a regra de exibição. A regra fica no texto por
código, nunca em Swift. **Esforço:** P.

## FD-3 · Sessão parcial (`592:109`, `644:1798`, `806:3137`)

**Fonte no motor.** Ao ligar um relato à sessão, o motor calcula `complete = completed === true && (leitor de formato de corrida ?
leitura === 'DISTANCE' : minutos >= 0,9 × previstos && séries feitas >= previstas)` e grava `partial: !complete` na linha
(`r6-adaptation.mjs:212–215`). A linha vai para o `actualLedger` e fica no registro (`boundary/custody.mjs:270`, `:283`). Na revisão, o motor
separa o "não feito" do parcial com `notDone` (`completed === false`, sem minutos e sem séries; `r6-adaptation.mjs:229`) e lê a sessão como
`MISSED` / `PARTIAL` / `COMPLETED` (`:239`).

**Exposto?** Não. `loggedEntries` não lê `partial` (`Facade/app-projections.mjs:47–70`).

**Captura (probe-09, uma semana, quatro linhas; probe-01, uma corrida curta):**

| Sessão | Registro | Projeção hoje | Leitura do motor na revisão |
|---|---|---|---|
| `w0-run-d1` 60% dos minutos, `completed:true` | `partial=true` | `completed=true minutes=24` | PARTIAL |
| `w0-run-d3` parada aos 12 min | `partial=true` | `completed=false minutes=12` | PARTIAL |
| `w0-run-d5` não feita | `partial=true` | `completed=false minutes=null` | MISSED |
| `w0-run-d6` sem relato (hoje) | sem linha | sem linha | NOT_REPORTED |

O `row.partial` vale `true` também para a linha não feita. Por isso o campo cru não basta, e mostrá-lo direto em Swift seria inferência.

**Formato mínimo (aditivo):** em `LoggedEntry`, `execution: "COMPLETE" | "PARTIAL" | "NOT_DONE"`. A fachada calcula
`partial ? (notDone ? NOT_DONE : PARTIAL) : COMPLETE` sobre a linha gravada. O predicado `notDone` é a mesma definição de fidelidade de registro
do motor (três condições sobre os fatos da linha, nenhuma dose) e fica num lugar só, a fachada. O teste de contrato prova que, para cada linha
das fixtures, `execution` coincide com a leitura que o motor grava nos `reasons` da revisão semanal (`program.decisions[].reasons`, probe-09). O
"3 de 5 exercícios" sai de `exercises` (já exposto) contra `prescription.exercises`: é contagem, não regra.

**SSCTR:** sim, leve: rótulo e copy de "Parcial" para uma parada com minutos (inclusive por sintoma, onde a triagem já atua). **Esforço:** P–M.

## FD-4 · Sessão movida ("Movido para domingo", "veio de sábado", `592:109`, `645:1123`)

**Fonte no motor.** Um movimento escreve as duas pontas: o destino recebe o conteúdo com `moved:{from:<id de origem>}` e a origem fica
`status:'SKIPPED', movedTo:<id do destino>` (`r6-composition.mjs:63`). Os dois caminhos reais de reagendamento usam isso: dia indisponível
(`unavailableSessions`, `:80–91`) e sessão-chave perdida com oferta do treinador (`missedMove`, `:93–101`; a oferta espera o atleta,
`custody.mjs:297`). Uma volta de pausa remove o `movedTo` quando reescreve a sessão (`:109`, `:119`), então a marca some junto com a evidência.

**Exposto?** Não: `planView` não leva `moved` nem `movedTo` (`views.mjs:55`).

**Captura (probe-06, semana 3, `w3-run-d1 QUALITY key=true`):** pelo dia indisponível (`UNAVAILABLE_DAY / MODIFY / RESCHEDULE_WITHIN_WEEK`) e
pela sessão perdida (`MISSED_SESSION`, `pending.kind = MOVE`), depois de aceito: `w3-run-d1 … status=SKIPPED movedTo=w3-run-d3` e
`w3-run-d3 2026-12-10 QUALITY moved={"from":"w3-run-d1"}`. O `planView` mostra só `SKIPPED` / `PLANNED`.

**Formato mínimo (aditivo):** em `sessionMarks`, `movedFrom: {sessionId, date}?` no destino e `movedTo: {sessionId, date}?` na origem. A
data sai da sessão de mesmo id no mesmo programa. O id do destino continua sendo o do dia (`w3-run-d3`), e o relato do atleta cita esse id.

**SSCTR:** não (fato do registro, sem regra). QRE confere que nada aparece sem `moved`/`movedTo`. **Esforço:** P.

## FD-6 · Horário da largada (`592:1873`, `596:1812`)

**Fonte no motor.** O motor não tem esse campo. O evento normalizado é `{kind, date, timeGoalMinutes}` (`r6-intake.mjs:110–112`), e a sessão de
prova tem `turn:null` (`r6-program.mjs:1190`). A meta de tempo já chega pelo CCP-ONB-1 (`readings.runCalibration.goal`, probe-03:
`goalSeconds:2670`).

**Achado (probe-03):** uma chave extra `startTime:"07:00"` no evento do intake **sobrevive sem validação** dentro de
`program.goal.run.event` e `program.canonical`. Isso porque o intake clona o objeto (`r6-intake.mjs:105`). Não serve: o motor não valida o
valor; a chave entra no hash do intake; e uma troca de objetivo reconstrói o evento só com `kind, date, timeGoalMinutes` e a perde
(`r6-adaptation.mjs:2112`). Usar isso seria depender de um efeito colateral.

**Caminho:** o horário não muda dose nenhuma na V1. É um fato opcional do atleta, como pede o FD-6, e o app pode guardá-lo sem passar pelo
motor: frente A, ao lado do registro, apagado junto com a conta. Formato: `RaceStartTime { localTime: "HH:mm", source: "ATHLETE" }`, opcional,
sem valor padrão. A tela omite a hora quando ela não existe. O dono do tipo é a integração (IntegrationContracts, porta de A). Nenhum CCP de
fachada.

**Emenda no motor?** Só seria necessária se o horário passasse a ter efeito esportivo, por exemplo o horário do aquecimento ou o turno da prova.
Isso não está decidido e não é proposto. **SSCTR:** não. **Esforço:** M (persistência em A, apagamento, campo opcional no onboarding ou na
edição da prova, testes).

## FD-7 · Códigos de motivo das narrativas (fases, semana provisória, revisão semanal, notas do mês)

**O que o motor grava (probe-04, probe-10):**
- **Fases:** `week.phase` (já exposto em `weekPlan`), `blocks[]` com `family`, `weeks`, `contextualPriority.lead` (`RUN` / `STRENGTH` / `JOINT`)
  (`r6-program.mjs:93–96`, `:1193`), e o volume previsto por semana (`plannedRunMinutes`, já exposto). "O volume sobe até a semana 6" é a
  comparação desses números com texto por código de fase.
- **Semana provisória:** `week.startAuthority.{RUN,STRENGTH}.provenance` ∈ `INTAKE | WEEK_EVIDENCE | CONDITIONAL_PLAN | RETURN_ENTRY`
  (`r6-program.mjs:1257`). No probe-10, depois do cadastro, as semanas 1 a 7 vêm `CONDITIONAL_PLAN`. Cada revisão semanal passa a semana
  seguinte a `WEEK_EVIDENCE`. É o código exato de "ela se confirma na virada", e a SPEC N-2 hoje deduz isso da posição. Também ficam gravados
  `week.progressionGate` (`requires`, `fallback`, `regression`) e `conditional`.
- **Revisão semanal:** `program.decisions[]` = `{eventId, asOf, action, fromWeek, gates:{<chave de dose>: ADVANCE|HOLD|EARNED|REGRESS},
  reasons:[{key, gate, why}]}` (`r6-adaptation.mjs:267`, `:766`). A decisão da custódia traz `status`, `action`, `planValidity` e `adoption`
  (já em `history()` / `decision(id:)`). O "as sete sessões" é uma contagem sobre `loggedEntries` e as sessões da semana.
- **Não gravado:** os avisos de uma revisão (`BLOCK_REVIEW` com doses que mudaram ou se mantiveram, `RUN_QUALITY_INTRODUCED`,
  `RUN_QUALITY_NOT_YET`; `r6-adaptation.mjs:823`, `:861`) ficam na resposta do motor. A custódia não os guarda (probe-10: nem a resposta nem o
  registro os carregam). A introdução da qualidade sobrevive na sessão (`introduction:true`, `alternative`, `r6-program.mjs:438`).
- Os textos `why`, `intent` e `reason` estão em inglês livre. São do motor e não viram copy.

**Exposto?** Só `phase`, minutos e séries previstos e `timing`.

**Formato mínimo (aditivo, fatia 1):** `WeekPlanEntry` ganha `provenance: {run, strength}` (códigos), `lead` (código) e `progressionGate`
(códigos). Uma projeção `weekReviews` lista, por semana fechada, `{eventId, fromWeek, action, gates:{chave: código}}` sem o `why`. A copy sai
por código (fase, procedência, gate, ação), em PT-BR revisado. Os avisos de bloco ficam fora da V1. Trazê-los pediria emenda na fronteira
congelada (a custódia gravar `disclosures`). Isso não é proposto: os gates e a ação cobrem o cartão da revisão.

**SSCTR:** sim, para o texto por código (o que cada fase, procedência e gate diz ao atleta). **Esforço:** M por fatia: (1) códigos e semana
provisória; (2) cartão da revisão semanal; (3) notas do mês e "Rumo à prova".

## FD-8 · Diferença de força da proposta (GAP-08; `593:1025`, `593:1385`, `597:1642`, `597:1909`)

**Fonte no motor.** A custódia guarda a proposta inteira: `pending = {decisionId, kind, proposal, basisVersion}`
(`boundary/custody.mjs:297`). `kind` vem como `REQUESTED_CHANGE` ou com o tipo da oferta, por exemplo `MOVE`. O plano em vigor e a proposta são
programas completos do motor, com força. A decisão (`decision(id:)`) dá `kind / status / action`.

**Exposto?** Só as corridas da proposta: `presentation().pending` (`boundary/integration.mjs:412–413`). As linhas de força não aparecem
(`PlanView.swift` `Pending`: "strength rows of a proposal are not exposed").

**Captura:**
- probe-07 (troca de exercício, `SUBSTITUTE_FOR_REASON`): sete sessões de força mudam, por exemplo
  `w0-str-d2 goblet-squat:2x8@ESTABLISH → kb-goblet-squat:2x8@ESTABLISH`. `presentation().pending` traz 12 corridas e nenhuma força;
- probe-05 (força num dia indisponível, `RESCHEDULE_WITHIN_WEEK`): `w0-str-d2 PLANNED → SKIPPED`;
- probe-06: a proposta de movimento com `moved` / `movedTo`.

**Formato mínimo (aditivo):** `pendingChange(doc)` → `{decisionId, kind, sessions:[{sessionId, date, sport, change, before?, after?}],
weeks:[{index, plannedRunMinutes:{before, after}, plannedStrengthSets:{before, after}}]}`, com
`change ∈ MOVED_OUT | MOVED_IN | SKIPPED | PRESCRIPTION_CHANGED | ADDED | REMOVED` e `before`/`after` =
`{role, status, durationMinutes, exercises:[{id, sets, reps, load:{mode, value, unit, convention}}]}`. A comparação é campo a campo entre dois
documentos do motor, sem regra. "Corrida na semana 199 → 154 min" sai dos totais que o próprio motor calcula por semana. A marca de estímulo
diferente (peso do corpo ou elástico no lugar de carga) vem do catálogo congelado (`noExternalLoad`, `r7b-repertoire.mjs:81`), reexportado
como em `warningSignSet`.

**SSCTR:** sim, para o título e o resumo da mudança por código ("Trazer o longão para hoje à noite?" = `kind MOVE` + `MOVED_IN` de `LONG`). A
diferença estrutural em si não pede SSCTR. **Esforço:** M.

## FD-10 · Alternativas de exercício (`645:1683`, `645:667`)

**Fonte no motor.**
- O catálogo congelado e exportado `substitutesFor(exerciseId, {equipment, experience, known, role, auth})` (`r6-catalogue.mjs:30`) lista os
  substitutos de mesmo objetivo: mesmo padrão, papel admissível, equipamento do atleta, perícia compatível com a experiência, familiar
  primeiro, admitido pelo repertório. Marca `stimulusChange` quando o substituto troca carga por peso do corpo ou elástico, e
  `requiresEstablishment`.
- A decisão (`exerciseSubstitution`, `r6-adaptation.mjs:1014–1068`) aplica um filtro próprio, não exportado (`fits`, `:1026`): exclui o que o
  atleta já afastou (`strengthSelections[].setAside`), admite degraus já alcançados (`ladderReached`) e testa cada candidato como a decisão o
  aplicaria (`slipsFrom`, janela de equipamento `skillMismatchGap`, semanas de prova). Uma escolha nomeada (`substitution.to`) sem condições
  volta `ASK`, nunca é trocada por outra.
- **Interferência com a corrida:** os candidatos mantêm padrão e papel. O motor pesa a interferência ao recompor a proposta da escolha
  (`rebuild` → `composeWeeks` / arranjo, `r6-adaptation.mjs:1956–1979`), não item a item na lista.

**Exposto?** Não. Hoje o app só envia `ReviewRequest.exerciseSubstitution`, e o motor escolhe o primeiro candidato (probe-07).

**Captura:**
- probe-07 (atleta A, `goblet-squat` MAIN): o catálogo lista `kb-goblet-squat, leg-press, box-squat-bodyweight(estímulo ≠)`; o motor aceita
  as três como `to` (`MODIFY / SUBSTITUTE_FOR_REASON`, proposta aguardando o atleta);
- probe-08 (depois de aceitar `goblet-squat → kb-goblet-squat`): o catálogo lista `goblet-squat, leg-press, box-squat-bodyweight` para o novo
  exercício; o motor recusa `goblet-squat` (`ASK`: "cannot replace … here") porque o atleta o afastou. O catálogo sozinho mostraria uma opção
  morta.

**Formato mínimo (aditivo, sem emenda):** `exerciseAlternatives(doc, exerciseId)` →
`{exerciseId, role, options:[{id, pattern, familiar, closeVariation, stimulusChange, requiresEstablishment}]}` =
`substitutesFor` sobre os fatos do atleta no registro (`program.canonical.athlete`: equipamento, experiência, exercícios conhecidos), menos os
`setAside` gravados. Essas exclusões são fatos do registro, não uma regra nova. A escolha segue como `substitution.to`. O motor continua sendo o
juiz final, e um `ASK` raro (troca que escorregaria numa sessão, janela de equipamento, semana de prova) aparece com a pergunta do motor, nunca
como troca feita. O teste de contrato roda cada opção listada nas fixtures contra o motor e registra quantas voltam `ASK`.

**Por que uma emenda pode ser pedida (decisão à parte, não proposta aqui):** a lista **exata** das alternativas que o motor aceitaria depende
do `fits` e da tentativa `attempt` (`r6-adaptation.mjs:1026–1059`), que não são exportados. Copiá-los na fachada seria reproduzir regra
esportiva, o que é proibido. Se o SSCTR ou o QRE exigirem "nenhuma opção que o motor recuse", o único caminho limpo é o motor exportar uma
leitura pura (`substitutionOptions(program, exerciseId, reason, asOf)`). Isso é emenda no CoachingCore e decisão do fundador.

**SSCTR:** sim, obrigatória (FD-10: "validar esportivamente"). Pontos: equivalência apresentada (familiar, variação próxima, estímulo
diferente), a afirmação sobre interferência e se o `ASK` residual é aceitável. **Esforço:** M (L com a emenda).

## FD-16 · Sessão passada sem relato ("Sem registro · você fez este treino?", `592:109`)

**Fonte no motor.** `executable` é `false` para toda sessão de dia anterior a `today`, por construção: `ahead = s.date >= today`
(`boundary/views.mjs:54`). Por isso a regra P2-3 do #102 ("não executável nunca é Sem registro") esconde a linha sempre. O motor distingue o
caso nos fatos que a fronteira já entrega: a sessão tem `status:'PLANNED'` (não `SKIPPED`, não `REST`), tem prescrição, a data é anterior ao
`today` do plano e não há linha no registro com esse `sessionId`. Na revisão, o motor lê esse caso como `MISSED` sem evento
(`r6-adaptation.mjs:239`, `latest = null`), que é diferente do `MISSED` com relato de não feito. Essa leitura é interna, não exportada, e a
palavra "MISSED" não deve virar "não feito" na tela (SPEC: "nunca lido como 'não feito'").

**Captura (`runner-fd16-output.txt`, pelo `e2e-runner.mjs`; probe-01):** `today=2026-11-19`; `w0-run-d1 2026-11-17` e
`w0-str-d2 2026-11-18` vêm `status=PLANNED executable=false`, e `logged entries: 0`. Uma sessão movida para outro dia fica `SKIPPED` com
`movedTo` (FD-4) e não entra.

**Formato mínimo (aditivo):** em `sessionMarks(doc, {today})`, por sessão, `record: "REPORTED" | "NONE"` (há ou não uma linha viva, não
substituída, com o `sessionId`) e `due: "PAST" | "TODAY" | "AHEAD"` contra o `today` do plano (`planView.today`, mesmo relógio). "Sem
registro" = `status == PLANNED && due == PAST && record == NONE`. A tela só lê os três códigos, sem inferir nada em Swift e sem usar
`executable`. O "Registrar" continua dependendo do fluxo "+" (FD-5 A).

**SSCTR:** não (fato do registro; o QRE confere a regra P2-3 nova). **Esforço:** P.

---

## Formato consolidado proposto para a fase 2 (`RM-APP-PROJECTIONS-3`, aditivo)

```
sessionMarks(doc, {today}) → {programHash, sessions: [{
  sessionId, key: Bool,                                   // FD-1
  movedFrom: {sessionId, date}?, movedTo: {sessionId, date}?, // FD-4
  record: "REPORTED" | "NONE", due: "PAST" | "TODAY" | "AHEAD" // FD-16
}]}
LoggedEntry.execution: "COMPLETE" | "PARTIAL" | "NOT_DONE"   // FD-3
WeekPlanEntry.provenance {run, strength}, lead, progressionGate; weekReviews(doc) // FD-7, fatia 1
pendingChange(doc)                                           // FD-8
exerciseAlternatives(doc, exerciseId)                        // FD-10
```

Todos são opcionais na decodificação Swift (uma resposta antiga continua decodificando), lidos só do registro, e não alteram nenhum byte do
CoachingCore. Testes de contrato: fixtures capturadas do motor real para cada estado (movido pelas duas vias, parcial/parada/não feita/sem
relato, proposta de troca, de dia indisponível e de movimento, alternativa recusada). O FD-3 é conferido contra os `reasons` da revisão do
motor. O FD-10 roda cada opção contra o motor.

## Pendente

- Fase 2: implementar na branch de integração (CCP §11), com SSCTR por campo (FD-1, FD-3, FD-7, FD-8, FD-10) e QRE, e o rótulo do fundador nos
  caminhos SHARED. A alpha continua omitindo esses campos até lá.
- FD-6: tarefa da frente A (fato do atleta fora do motor). Não entra neste CCP.
- FD-10: emenda no motor só se o SSCTR ou o QRE recusarem o `ASK` residual. Nesse caso, Founder Decision à parte.
