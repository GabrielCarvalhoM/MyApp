# SSCTR: revisão da entrega da C7 (#201), com #202, C3a, QRE P2-2 e P3-4

**Registro:** SSCTR-I161-R3 (entrega da condição C7 do SSCTR-I161-R2) · 2026-12-02 · agente SSCTR-1.0.0 · constituição SSCTR-CONST-1.0.0 · protocolo de evidência 1.0.0.
**Instância:** instância nova chamada pelo Chief. É uma revisão em contexto independente, não uma revisão humana nem uma validação clínica ou empírica. O revisor não escreveu o código revisado. A C7 é uma restrição que este papel escreveu (R2); julgar se a entrega a cumpre é verificação de fidelidade, não aprovação de política própria.
**Autoridade:** PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. O julgamento clínico continua **CLINICAL_HUMAN_REQUIRED**. A V1 não tem orçamento para revisor clínico humano, então valem os critérios de mitigação de risco do #87: falha fechada, encaminhamento conservador e orientação clara para procurar atendimento.
**Alvo:**
- PR #166, branch `claude/v1-ios-integration-i151-ccp-plan2`, head `659f8941`;
- commit de motor `f02f24fc` (`CoachingCore/src/r6-adaptation.mjs`, o único arquivo de `src/` alterado desde `4f680e07`);
- registro `08ac4819` (`CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json`, emenda `REPMILE-COACHINGCORE-V1-I161-HOLD-EXIT-AMENDMENT-10`);
- testes `CoachingCore/test/v1i161d-hold-exit-after-the-plan.test.mjs` (novo) e `v1i161c-clinical-routes-outside-the-plan.test.mjs` (atualizado);
- CCP-161 §2, §4, §5 e o novo §6; evidência em `results/i201-i202/`.

Salvo indicação contrária, as linhas citadas são do head `659f8941`.
**Modo:** somente leitura no PR. Não alterei código, teste nem arquivo do PR. Este arquivo é a única escrita.

## 0. Capacidades e acesso

- **Ferramentas:** leitura do repositório, `git diff 4f680e07..659f8941` e execução local do motor (Node 24.19.0) no worktree do PR. As sondagens passam pelo limite real de integração (`createIntegration` e custódia), com atletas sintéticos, nas duas visões de regras (R6 e PLAN-2A). Algumas chamam `evaluateProgram` direto, com a entrada que a custódia montou. Para comparar com a AMENDMENT-9, rodei a mesma sondagem numa cópia de scratch da árvore em `4f680e07`. Os scripts ficaram no scratchpad da sessão e não foram commitados.
- **Testes executados:** `v1i161d-…`, `v1i161c-…` e `v1i161-redflag-before-week1.test.mjs`: 46/46. O verificador `v1-i161-hold-exit-amendment.mjs --check` deu 91/91. Não rodei a suíte inteira. A evidência do implementador registra 2039/2039 (`npm-test.txt`), failing-first 18/43 na AMENDMENT-9 e `sim.sh` 166/167, com a única falha sendo o vermelho já documentado do #160 (`gates.txt`).
- **Literatura:** não fiz busca, e nenhuma era necessária. A pergunta é de fidelidade de engenharia: se uma rota de saída que já existe é alcançada e se o piso já revisado (C-Q08-2) é aplicado. Não há afirmação científica nova e nenhuma conclusão abaixo depende de literatura. O conteúdo clínico (sinais, níveis, textos) continua `INTERIM_PENDING_G04`.
- **Delegação:** nenhuma.

## 1. O que a entrega faz

`r6-adaptation.mjs`:

- **`recordedFacts` subiu** de dentro do caminho do dia do plano para antes do ramo `dateOnly` (`:577`), e ganhou o atalho `recordedOr` (`:585`). O corpo é o mesmo.
- **Rotas de sinal (`:587`) e de pausa (`:665`) fora do plano** passam a usar `recordedOr`, e gravam os relatos de sessão (#202).
- **`:607` (QRE P2-2):** a pausa clínica sem tela fora do plano continua o HOLD de cronologia, mas com `keep`, que mantém a pausa declarada.
- **`:618` (QRE P3-4):** fora do plano, uma guarda com status `HOLD` (recusa de integridade) segue para `:619` com o próprio motivo. Outros status não clínicos continuam no HOLD de cronologia.
- **`:634-637` (#201):** `afterThisPlan`. Uma declaração gravada depois do último dia deste plano não dispara o HOLD "plano mais antigo que o registro". Só vale com `postEnd`, que só existe em revisão `dateOnly`.
- **`:655-665` (#201), o núcleo da entrega:**
  - com `readinessOk && postEnd`, junta os holds como o dia do plano junta: continuação clínica do estado de referência, episódios clínicos não aplicados e holds do registro (`:658-660`);
  - se houver hold, chama `readinessAfterPlan` (`:661`);
  - se as verificações passam, devolve `KEEP`/`READINESS_RESTART` com o fato `READINESS_DECLARED` no registro e sem proposta (`:662`);
  - se alguma falha, devolve o status da verificação com `recordedOr` (`:663`);
  - sem hold, ou fora do caso `postEnd`, o caminho é o de antes: `clinicalRoute` ou o HOLD de cronologia (`:665`).
- **`readinessChecks` (`:1960`):** as verificações movidas de `readinessRestart`. `readinessRestart` (`:1902`) agora chama essa função em `:1907`.
- **`readinessAfterPlan` (`:1990`):**
  - `replayOf`;
  - `readinessChecks(ctx, holds, [])`;
  - o texto (`:1995`);
  - `readinessFact`, ligado aos holds (`v1-f08.mjs:202`).

`restartIntake` (`v1-f08.mjs:309`, portão em `:326`, piso em `:359`) não mudou.

## 2. Pergunta 2: as verificações movidas são idênticas? **Sim**

Comparei linha a linha o trecho removido de `readinessRestart` (`4f680e07`) com `readinessChecks` (`:1960-1981`):

- **Iguais na ordem e no texto:** `readReadiness`; o `return` de `r.clinical`; o ASK, ou o hold quando há holds; "nada a reiniciar"; o hold nomeado (`names`); `afterHold` e `holdAt` por `standingHolds(ctx.f08)`; a tela de hoje; ao menos um esporte pronto.
- **Diferença 1, só de forma:** cada saída agora vem embrulhada em `{decision: …}`, e `readinessRestart` devolve `g.decision` (`:1907`).
- **Diferença 2:** `heldNow` passou a ser calculado depois do teste `!ready.length`. É uma expressão pura, sem efeito colateral.
- **Diferença 3:** `tz` vem de `ctx.program`, que é o mesmo objeto que `program` em `readinessRestart` (`:1903`).
- **Diferença 4:** em `readinessAfterPlan`, `open` é `[]`, porque o plano encerrado não tem semana `w` para `v1HoldsOf`. Só a saída "nada a reiniciar" lê `open`, e ela fica inalcançável ali, porque `holds` nunca é vazio (`:661`). As demais saídas não leem `open`.
- **Diferença 5:** `fullLedger` é o `actualLedger` cru, e não o normalizado. Ele só serve a `replayOf`, para detectar reuso de id. Os ids de evento são atribuídos pela custódia. No pior caso, a resposta é a pergunta pelo id, ou seja, falha fechada.

**Parecer: IDÊNTICAS** quanto ao que decidem.

## 3. Pergunta 1: a C7 está cumprida, com segurança e em falha fechada? **Sim, com uma condição (C7a)**

### 3.1 As três restrições da C7

| Restrição (R2 §5) | Evidência | Resultado |
|---|---|---|
| Só uma declaração explícita libera; tempo ou plano novo, sozinhos, não liberam | Sondagem P1 (hold aberto em fim+1), nas duas visões. Todas estas respostas ficaram CLINICAL, sem `READINESS_DECLARED` gravado e com a visão em BLOCKED: revisão semanal limpa; RECOVERED; retorno de pausa não clínica; prontidão com pausa declarada; prontidão com sinal em `wellbeing`; prontidão com flag `injury`; prontidão que nomeia um hold inexistente; prontidão incompleta; prontidão sem tela. Em fim+90, o `restart` sem declaração deu CLINICAL (`missingInputs: ['readiness']`) e a visão continuou BLOCKED. Testes `v1i161d:30`, `:53` e `:76`. | Cumprida |
| A declaração depois do fim é registrada, ligada aos holds, sem planejar nada no plano encerrado | P1, P3 e testes `:30` e `:53`. `READINESS_DECLARED` vem com `readiness.hold` contendo os holds (RECORD, CONTINUATION e EPISODE). `proposal: null`, `applied: false` e o hash do programa não muda. O estado de referência sai com `pending: null` (`withReference`, `:67`, porque o resultado traz `readinessRestart`). Uma revisão semanal depois da liberação, no plano encerrado, é o HOLD de cronologia, e o programa continua o mesmo. A visão da semana encerrada mostra 0 de 6 sessões executáveis. | Cumprida |
| O novo plano aplica o piso pós-hold (C-Q08-2) | Ver §4. | Cumprida |
| Um sinal "sim" na própria declaração continua roteando primeiro | Rota `dateOnly` de sinais (`:586-587`) antes de tudo. No teste `:76`, a dor no peito dá URGENT_CARE_ADVISED. Na P1, um sinal em `wellbeing` dá a rota de sinal. | Cumprida |

**Falha fechada (motor direto, P3):**
- `weekIndex` = L−1 com data depois do fim: CLINICAL, sem liberar (`postEnd` exige `w >= L`).
- `w` = 0, −1 ou 2.5: CLINICAL, sem liberar.
- `w` = L com `asOf` no último dia: não libera.
- Estado de referência adulterado: HOLD de integridade.
- Sem estado de referência e só com o hold do registro: libera (a declaração é do próprio atleta, ligada ao hold do registro).
- Só com a continuação no estado de referência, sem linha de hold: libera, e a declaração é ligada a CONTINUATION.

A custódia envia `weekIndex` = 8 com L = 8 depois do fim.

**Ciclos repetidos:** liberação em fim+2, novo hold por sinal em fim+5 (2 linhas `CLINICAL_HOLD`, BLOCKED), `restart` em fim+6 dá CLINICAL, nova declaração em fim+6 libera (2 linhas `READINESS_DECLARED`), e o `restart` dá PROPOSED, a partir da 2ª declaração e com o piso MODERATE.

**Caso C** (hold aberto na última semana que dura além do fim): libera da mesma forma (teste `:53`; P4 em fim+1).

### 3.2 Achado: a liberação depois do fim é desfeita por uma revisão posterior quando o hold veio de uma pausa clínica (C7a)

**Fato (sondagem, nas duas variantes B e C):**
1. Pausa declarada com motivo INJURY e `clinicalReason`, depois do fim (ou na última semana): CLINICAL, 1 `CLINICAL_HOLD`.
2. Declaração de prontidão em fim+2: KEEP/READINESS_RESTART, ligada a CONTINUATION e EPISODE (identidade da pausa).
3. Qualquer revisão posterior depois do fim, mesmo uma revisão só com a tela (`WEEKLY_REVIEW` com `eligibility`, o que o app envia antes de uma importação do HealthKit), no mesmo dia ou depois: **CLINICAL de novo**, com o motivo "The interruption reason is clinical or possibly clinical (INJURY)". Abre-se um **2º `CLINICAL_HOLD`** e a visão volta a BLOCKED.
4. O `restart` então dá CLINICAL ("A clinical hold is on record"). O atleta precisa declarar de novo e fazer o plano novo sem nenhuma revisão no meio.

**Comparação:**
- Com `restart` logo depois da liberação, sem revisão no meio, o novo plano sai PROPOSED. O dia 1 do novo plano fica KEEP, em RETURNING. `restartIntake` lê a liberação corretamente (`v1-f08.mjs:321`: a pausa é anterior à declaração).
- **No dia do plano** (pausa clínica na semana 3, prontidão no dia seguinte, revisão semanal 2 dias depois), a revisão seguinte é KEEP, sem novo hold. Ali a prontidão **aplica** a pausa mantida (`ctx.keptBreak`, `:694`). Depois do fim nada é aplicado, porque nada é planejado. Assim `keptBreaks` continua lendo a pausa como não aplicada com causa clínica, e `EPISODE_CLINICAL` (`:542`) leva a revisão seguinte a `clinicalRoute` (`:665`).

**Classificação:** é falha fechada, sem prescrição e sem risco esportivo. Mas a saída que a C7 pediu fica frágil para uma das quatro origens de hold (a pausa clínica). Um fato já respondido pela declaração reabre o hold, e o texto mostrado cita como atual uma pausa da qual o atleta já declarou ter se recuperado. Categoria 5 (conservadorismo sem risco real) e material, porque uma importação do HealthKit entre a declaração e o plano novo basta para reabrir o hold.

**Condição C7a (motor, neste PR ou antes de fechar o #201):** depois de uma declaração gravada depois do fim, a pausa clínica que ela liga (identidade EPISODE em `readiness.hold`) não pode rotear de novo uma revisão posterior. É o mesmo efeito que a aplicação da pausa tem no dia do plano. A mecânica é da Engenharia. Limites:
- nenhuma regra clínica nova;
- uma resposta clínica **nova** continua roteando (nova pausa clínica, sinal "sim", flag);
- a liberação continua exigindo a declaração;
- nada é planejado no plano encerrado;
- teste de regressão pelo limite de integração: pausa clínica (antes e depois do fim), prontidão depois do fim e, em seguida, uma revisão só com a tela e uma revisão semanal. As duas devem dar o HOLD de cronologia, sem novo `CLINICAL_HOLD`, e o `restart` deve dar PROPOSED com o piso. Também a contraprova: uma nova pausa clínica depois da liberação continua CLINICAL (o teste `v1i161d:107` já cobre).

Verificação: o QRE confere. O SSCTR faz uma checagem curta só deste item, porque mexe na leitura de `EPISODE_CLINICAL`, um gatilho de nova revisão do R2.

**Parecer C7: ACCEPT_WITH_CONDITIONS (C7a).**

## 4. Pergunta 3: o piso chega mesmo ao novo plano? **Sim**

Sondagem P2: o mesmo atleta sintético, a mesma intake e as mesmas datas, com e sem hold liberado depois do fim.

| Caso | `canonical.restart` do novo plano | Efeito medido |
|---|---|---|
| Controle, sem hold | `readinessEventId: null`, `fromRecord`, sem `minimumClass` | 1ª corrida da semana 0: 40 min (5+5) |
| Hold liberado depois do fim | `readinessEventId` = a declaração, `minimumClass: 'MODERATE'`, `fromRecord` | 1ª corrida da semana 0: **15 min** (3+3), na entrada de retorno |
| Força declarada não pronta | `notReady: ['STRENGTH']`, MODERATE | **0** sessões de força no novo plano |
| Força com `AVOID_LOWER_BODY_STRENGTH` (corrida respondida `runningNotRestricted`) | `strengthRegions: ['LOWER']`, MODERATE | Nenhum exercício de membro inferior. A adaptação `STRENGTH_RESTRICTION` segue no plano, e uma declaração posterior, num dia do novo plano, encerra a restrição (MODIFY/READINESS_RESTART, 29 linhas inferiores voltam pela receita de retorno) |

O caminho do piso já existia e não mudou:
- `v1-f08.mjs:359` (`minimumClass: 'MODERATE'`, restrições e `notReady`);
- `r6-intake.mjs:241` e `:271` (validação e transporte);
- `r6-program.mjs:38-42` (`held`, `floorFor`, e a classe RESTART "starts no higher than the return entry").

O teste `v1i161d:30` fixa `minimumClass` e `readinessEventId`, e o `:66` fixa `notReady`. **Recomendação (não é condição):** fixar também em teste o efeito na dose (entrada de retorno na 1ª semana), que hoje só a sondagem mostra.

**Parecer: CONFIRMADO.**

## 5. Pergunta 4: o texto da resposta

Texto completo (`:1995`), caso padrão: "You told us you are ready to train again. Your plan has ended, so nothing is planned on it: your declaration is recorded, and the new plan you make next starts from it, with a conservative entry as after any clinical hold. This is your own statement; the app makes no medical judgment. If a warning sign appears, stop and seek a professional assessment."

- **Correto e adequado:**
  - diz que nada é planejado;
  - diz que a declaração foi registrada;
  - indica o próximo passo (o plano novo);
  - não promete dose;
  - o plano novo de fato começa conservador (§4);
  - afasta a ideia de liberação médica, como pede a SSCTR-05;
  - mantém a orientação de parar e procurar avaliação.
- **Cláusula de restrição** ("strength leaves out the lower body rows until you tell us the restriction ended"): **correta**. O caminho existe (§4).
- **Cláusula de esporte não pronto** ("strength stays out until you tell us you are ready"): **promete um caminho que não existe** (§6, C8). Ela é verdadeira só se a C8 for corrigida.
- Ajustes de redação ("lower-body", "for running" no meio da frase) são da UX, não deste papel.

**Parecer: ADEQUADO**, salvo a cláusula de esporte não pronto, que depende da C8.

## 6. Pergunta 5: novos caminhos de liberação sem declaração ou de planejamento no plano encerrado

**Liberação sem declaração explícita: nenhum caminho encontrado.**
- `readinessAfterPlan` só é alcançado com `readinessOk && postEnd && holds.length` (`:656`, `:661`). `readinessOk` exige o tipo READINESS_DECLARATION sem pausa declarada (`:541`).
- O fato só é gravado quando todas as verificações passam (`:662`).
- `withReference` só limpa a dependência quando o resultado traz `readinessRestart` (`:67`), e isso só acontece em `:662`.
- As guardas só se abrem para a prontidão, como antes (`:36`, `:60`).
- `restartIntake` não mudou e continua exigindo a declaração (`v1-f08.mjs:326`).
- Uma repetição da mesma declaração (`replayOf`) dá KEEP sem fato novo. Com um hold mais novo no estado de referência, `withReference` mantém CLINICAL. É o mesmo comportamento do dia do plano.

**Planejamento no plano encerrado: nenhum caminho encontrado.**
- O ramo `dateOnly` (`:655-665`) não gera proposta.
- A exceção `afterThisPlan` (`:636`) só se aplica com `postEnd`, que existe apenas em revisões `dateOnly`. Uma revisão num dia válido de qualquer plano continua sujeita ao HOLD "behindRecord".
- Num plano restaurado, mais antigo e enviado direto ao motor (fora da custódia), o pior caso é gravar uma declaração. O plano em vigor então passa a responder "behindRecord" até o `restart`. É falha fechada.

**Achado relacionado, anterior a este PR (C8): um esporte declarado não pronto não volta depois que o plano termina.**

Sondagens P5, no head e reproduzida em `4f680e07`:
1. Prontidão parcial (corrida pronta, força não) num dia do plano ou depois do fim.
2. O plano termina com a força ainda retida.
3. Uma 2ª declaração depois do fim, com a força pronta e sem hold clínico, dá o HOLD de cronologia e não é gravada.
4. O plano novo exclui a força (`notReady`, `r6-program.mjs:38`, com `programmed: false`) **sem** a adaptação `SPORT_HELD`.
5. Uma declaração num dia do plano novo responde "No clinical hold, held sport or restriction is on record: there is nothing to restart".
6. Cada `restart` posterior relê a última declaração gravada, que ainda tem `notReady: ['STRENGTH']`.

Resultado: a força fica fora para sempre. As restrições não têm esse problema, porque a adaptação `STRENGTH_RESTRICTION` acompanha o novo plano.

- **Origem:** existia antes (caminho dentro do plano). A AMENDMENT-10 abre um 2º acesso (a declaração parcial depois do fim) e um texto que promete a volta.
- **Classificação (regra 14):** categoria 5, conservadorismo sem risco real, e material: um esporte que o atleta escolheu desaparece sem saída.
- **Restrição esportiva para a correção (sem regra clínica nova):**
  - o esporte só volta por uma declaração explícita de que está pronto, com a tela de hoje e sem sinal "sim";
  - ele entra pela receita de retorno, não acima do piso MODERATE;
  - nada é planejado num plano encerrado.
- **Mecânica:** a escolha é da Engenharia + Product. Por exemplo: o plano novo carrega o esporte como `SPORT_HELD` liberável, ou a declaração depois do fim é gravada quando a última declaração retém um esporte.
- **Encaminhamento:** issue própria. **Bloqueia REAL_ATHLETE_READY**, mas não bloqueia fechar #201/#202. Até a correção, a cláusula de esporte não pronto do texto de `:1995` promete o que não existe. Se a C8 não entrar antes de atleta real, essa cláusula deve mudar.

## 7. Pergunta 6: #202, P2-2, P3-4 e C3a

- **#202 (C3b): ACCEPT.** Na sondagem, um relato da última semana enviado em fim+1 foi gravado (2 de 2) nas rotas de sinal, flag e pausa, e a revisão seguinte, já na guarda, também gravou o seu. Os testes `v1i161c:56-68` e `:69-80` comparam o `actualLedger` com o mesmo envio num dia do plano. O CCP-79 item 5 passa a valer em todas as rotas fora do plano, e a preferência esportiva da R2 (preservar o histórico que o próximo plano lê, C-Q08-1) está atendida.
- **QRE P2-2: ACCEPT.** A pausa clínica sem tela fora do plano mantém a pausa no HOLD (`:607`), e a revisão seguinte toma a rota clínica, com BLOCKED e 0 executáveis (teste `v1i161c:82-95`). Isso fecha a lacuna que a R2 §3 Q3 apontou. A restrição para o futuro fluxo de pausa continua como recomendação: enviar a tela (GAP-20) para rotear já na própria revisão, e não só na seguinte.
- **QRE P3-4: ACCEPT.** A recusa de integridade da guarda mantém o próprio motivo fora do plano (`:618`, teste `v1i161d:119`). Continua sem decidir nada.
- **C3a: ACCEPT.** O §2, o §4 e o §5 do CCP-161, o comentário de `:558-569` e o campo `corrects` do registro da AMENDMENT-10 dizem o que acontece, sem reescrever a AMENDMENT-9. A referência `:587` foi corrigida (hoje `:601`, conferida).

## 8. Fechamento

| Issue | Lado do motor |
|---|---|
| **#161** | **Pode fechar.** A C3a foi entregue; C1 e C4 já estavam aceitas (R2). |
| **#193** | **Pode fechar** (C2 aceita na R2; nada mudou contra ela). |
| **#201** | **Ainda não fecha.** Fecha quando a **C7a** for entregue, com teste, conferência do QRE e checagem curta do SSCTR. O resto da C7 está aceito. |
| **#202** | **Pode fechar.** |

**O que ainda mantém REAL_ATHLETE_READY = NO:**
1. **C7a:** a liberação depois do fim é desfeita por uma revisão posterior quando o hold veio de uma pausa clínica.
2. **C8 (issue nova):** um esporte declarado não pronto não volta depois do fim do plano; o texto de `:1995` promete essa volta.
3. A revisão do QRE e a do Core sobre a AMENDMENT-10 continuam pendentes. O QRE P2-3 também: a jornada observada no app montado (regra 12) deve mostrar:
   - a declaração oferecida em BLOCKED depois do fim;
   - a leitura de `READINESS_RESTART` sem proposta;
   - o encaminhamento ao plano novo.

   Hoje, depois da liberação, a visão do plano encerrado é VALID_PLAN, com 0 executáveis. Depois de qualquer revisão, passa a NEEDS_INPUT vazio, a categoria 5 já registrada. O dono é UX + Engenharia.
4. O conteúdo clínico (sinais, níveis, textos) continua `INTERIM_PENDING_G04`, sem revisão clínica humana. Vale a mitigação do #87.
5. O vermelho documentado do #160 (`LiveSafetyJourneyTests`) e o #162, fora deste parecer.
6. **Observação da R2, agora com evidência mais nítida (não é condição):** no **último dia** do plano, a prontidão do caso C dá CLINICAL "Prior clinical dependency is preserved", com `missingInputs: ['observations.unreportedSessions|interruption']`. No dia seguinte, já depois do fim, a mesma declaração libera. O motivo mostrado esconde a pergunta que de fato está pendente. O dono é Engenharia + UX. Recomendo uma issue.

## 9. Classificação (AGENTS regra 14)

| Item | Categoria | Flexível? |
|---|---|---|
| Só a declaração explícita libera; nada é planejado no plano encerrado; sinal "sim" roteia primeiro | 1. Segurança e elegibilidade | Não |
| Verificações da declaração (tela de hoje e depois do hold, todas as respostas, hold nomeado, esporte pronto) | 1 | Não |
| Piso pós-hold no novo plano (C-Q08-2: MODERATE, restrições, esportes não prontos fora) | 2. Decisão com evidência (já revisada na C-Q08-2) | Não, dentro desta entrega |
| Mecânica escolhida: declaração gravada via `READINESS_DECLARATION` em vez de um campo novo no `restart` | 3. Alternativas válidas | Sim; a escolha da Engenharia é aceitável |
| C7a: a pausa clínica já respondida reabre o hold depois da liberação | 5. Conservadorismo sem risco real | Sim; corrigir em favor da experiência, dentro dos limites da §3.2 |
| C8: esporte não pronto sem volta depois do fim | 5 | Sim; corrigir dentro dos limites da §6 |
| Texto da resposta depois do fim | 4. Preferência de experiência (forma) | Sim, desde que não prometa caminho inexistente nem sugira liberação médica |
| #202 (relatos gravados em todas as rotas) | Fidelidade de dados (CCP-79 item 5) | Não |
| P2-2 (pausa mantida no HOLD sem tela) | 1 (não perder o fato clínico) | Não |

Estabilidade do plano: a liberação depois do fim não reescreve nada (`proposal: null`, hash igual). O novo plano parte do zero frio com o piso, sem replanejamento desnecessário.

## 10. Campos separados

- **Disposição:**
  - C7: ACCEPT_WITH_CONDITIONS (C7a);
  - moved checks: IDÊNTICAS;
  - piso: CONFIRMADO;
  - texto: ADEQUADO, salvo a cláusula de esporte não pronto (C8);
  - #202: ACCEPT;
  - P2-2: ACCEPT;
  - P3-4: ACCEPT;
  - C3a: ACCEPT;
  - nova: C8 (bloqueia REAL_ATHLETE_READY).
- **Evidência:** não há afirmação científica nova. É fidelidade de rota de segurança e aplicação de um piso já revisado. O conteúdo clínico é OUT_OF_SCOPE_CLINICAL e está pendente da G04.
- **Ação proposta:**
  - entregar a C7a neste PR, com teste;
  - abrir a issue da C8;
  - o resto da AMENDMENT-10 é aceitável para merge do lado esportivo, sujeito ao QRE e ao Core.
- **Gate e publicação:** este parecer não fecha gate, não publica Product Truth e não autoriza release.
- **Revalidação humana:** sem decisão prescritiva nova (o piso é o da C-Q08-2, já revisado), então não há entrada nova na fila de revalidação humana financiada. Encaminhamentos clínicos não esperam financiamento.
- **Nova revisão:**
  - checagem curta na entrega da C7a;
  - revisão na entrega da C8;
  - ou se mudar `readinessChecks`, `readinessAfterPlan`, `keptBreaks`/`EPISODE_CLINICAL`, `withReference`, `standingHolds`, o portão ou o piso de `restartIntake`, ou o tratamento de `notReady` em `r6-program.mjs`;
  - ou se houver evento adverso.

Arquivos (head `659f8941` do PR #166, worktree `~/.codex/worktrees/myapp-v1-int-plan2/MyApp`):
- `CoachingCore/src/r6-adaptation.mjs`, `CoachingCore/src/v1-f08.mjs`, `CoachingCore/src/r6-program.mjs`, `CoachingCore/src/r6-intake.mjs`, `CoachingCore/src/boundary/custody.mjs`;
- `CoachingCore/test/v1i161d-hold-exit-after-the-plan.test.mjs`, `CoachingCore/test/v1i161c-clinical-routes-outside-the-plan.test.mjs`;
- `CoachingCore/v1/I161_HOLD_EXIT_AFTER_THE_PLAN_V1.json`, `audits/v1-ios-integration-2026-11-26/results/i161-exit/CCP-161.md`;
- `audits/v1-ios-integration-2026-11-26/results/i201-i202/`.
