# SSCTR — parecer sobre #161 (sinal de alerta antes da semana 1)

**Registro:** SSCTR-I161-R1 · 2026-12-02 · agente SSCTR-1.0.0 · constituição SSCTR-CONST-1.0.0 · protocolo de evidência 1.0.0.
**Instância:** instância nova chamada pelo Chief (adaptador `.claude/agents/sports-science-concurrent-training-reviewer.md`). Revisão de contexto independente. Não é revisão humana, validação clínica nem validação empírica.
**Autoridade:** PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. O julgamento clínico continua **CLINICAL_HUMAN_REQUIRED**. A V1 não tem orçamento para revisor clínico humano, então este parecer usa critérios de mitigação de risco: falha fechada, encaminhamento conservador e orientação clara para procurar atendimento.
**Alvo:** commit `ac208aeb` (branch `claude/v1-ios-integration-i151-ccp-plan2`, PR #166, head `9d0907ce`), emenda `REPMILE-COACHINGCORE-V1-I161-REDFLAG-AMENDMENT-8` (`CoachingCore/v1/I161_REDFLAG_BEFORE_WEEK1_V1.json`) e nota CCP-161 §4.
**Modo:** somente leitura. Nenhum código do motor, teste ou arquivo do PR foi alterado. Este arquivo é a única escrita.

## 0. Capacidades e acesso

- **Ferramentas usadas:** leitura do repositório, `git show` e execução local do motor (Node) no worktree do PR, com scripts de sondagem no scratchpad da sessão. Os scripts não foram commitados, mas os casos estão descritos na §2 e podem virar testes.
- **Literatura:** nenhuma busca foi feita, e nenhuma era necessária. A pergunta trata da fidelidade de engenharia de uma rota clínica que já existe (CCP-79 `signRoute`, D5 `guidanceOf`), não de uma nova afirmação científica ou de treino. Nenhuma conclusão abaixo depende de literatura. Não avalio aqui a escolha dos sinais nem os níveis de orientação. Eles continuam `INTERIM_PENDING_G04`.
- **Delegação:** nenhuma.

## 1. O que o diff faz

`CoachingCore/src/r6-adaptation.mjs` no head do PR:

- `:554-557` faz a validação de sempre. `weekIndex` precisa ser inteiro e nomear uma semana (`program.weeks[w]`), e `asOf` precisa cair dentro dessa semana.
- `:563` define `preStart`: `asOf` local existe, `w` é inteiro `<= 0`, existe `weeks[0]` e `asOf < weeks[0].startDate`.
- `:564` entra no ramo novo só quando **todas** as falhas são de cronologia (`'weekIndex/asOf chronology'`), ou são `'weekIndex'` com `preStart`. Qualquer falha de contrato, evento ou `asOf` continua no HOLD de `:566` (QRE-AIF-01, QRE-CORE-R2-01).
- `:564-565` lê os sinais com a mesma expressão do caminho válido (`[review.wellbeing, review.wellbeingCheck, review.readiness].flatMap(signsYesIn)`, igual a `:574`). Com pelo menos um "sim", chama `signRoute(s)` (`v1-f08.mjs:59`) e devolve `finish('CLINICAL_HUMAN_REQUIRED', …, keep({guidance, warningSigns}))`.
- `finish` (`:501`) aplica `withReference` (pendência clínica no estado de referência, `:67`) e `withHoldFact` (`:46`), que **acrescenta um fato `CLINICAL_HOLD` ao registro**. `keep` (`:544`) também guarda uma pausa declarada, se houver. Não há `proposal` e `applied` fica `false`.
- A custódia (`boundary/custody.mjs:311` e `:326`) persiste o `actualLedger` devolvido e o estado de referência. A visão (`boundary/views.mjs:59`) fica `BLOCKED` enquanto houver hold no registro ou referência clínica pendente.
- A custódia calcula o índice com `weekIndexOf` (`custody.mjs:47`, `Math.floor`), então qualquer dia antes do início dá um inteiro negativo. Os outros campos do contrato (`version`, `synthetic`, `purpose`, `asOf`, `event.id`) são definidos pelo servidor (`custody.mjs:297`).

## 2. Sondagens executadas (motor real, atletas sintéticos, head `9d0907ce`)

| # | Caso | Resultado |
|---|---|---|
| 1 | Dor no peito "sim" antes do início (`w=-1`) | CLINICAL_HUMAN_REQUIRED · URGENT_CARE_ADVISED · fato `CLINICAL_HOLD` gravado · visão BLOCKED, 0 sessões executáveis |
| 2 | O mesmo, app reaberto no dia 1 e no dia 5 | BLOCKED, hold=true, URGENT_CARE_ADVISED, 0 executáveis |
| 3 | Dia 1, revisão semanal sem sinal depois do caso 1 | CLINICAL_HUMAN_REQUIRED (a dependência continua) |
| 4 | Segunda revisão antes do início, sem sinal, depois do caso 1 | CLINICAL_HUMAN_REQUIRED ("Prior clinical dependency is preserved"), BLOCKED |
| 5 | Declaração de prontidão **antes** do início, depois do caso 1 | CLINICAL_HUMAN_REQUIRED: não libera |
| 6 | Declaração de prontidão **no dia 1** | MODIFY/RETURNING: libera pelo caminho normal |
| 7 | `w = -5`, `w = 0` ou `w = 3` com `asOf` antes do início, mais um sinal | CLINICAL_HUMAN_REQUIRED · URGENT |
| 8 | Sinal só em `exerciseResponse` (X1), ou só em `wellbeingCheck` (W5) | CLINICAL_HUMAN_REQUIRED · URGENT |
| 9 | Resposta parcial (W6 sim, W7 não, os outros ausentes) | CLINICAL_HUMAN_REQUIRED · PROFESSIONAL_ASSESSMENT |
| 10 | Sinal sem tela de elegibilidade | CLINICAL_HUMAN_REQUIRED · URGENT |
| 11 | Sinal mais flag clínica na elegibilidade | CLINICAL_HUMAN_REQUIRED · URGENT |
| 12 | Sinal mais pausa declarada | CLINICAL_HUMAN_REQUIRED; registro com `INTERRUPTION_DECLARED` e `CLINICAL_HOLD` |
| 13 | **Flag clínica na elegibilidade (`injury`/`pain` = sim) sem sinal, antes do início** ("Não estou 100%" e "Não posso neste dia") | **HOLD genérico** ("Review contract or chronology failed validation"); visão NEEDS_INPUT com `missingInputs: []`, também no dia 1; **sem rota clínica nem orientação** |
| 13-ref | A mesma resposta **no dia de início** | CLINICAL_HUMAN_REQUIRED · PROFESSIONAL_ASSESSMENT (`:587`) |
| 14 | **Pausa com motivo clínico (INJURY, ILLNESS, texto "hurt…doctor") antes do início** | **HOLD genérico** |
| 14-ref | A mesma pausa no dia de início | CLINICAL_HUMAN_REQUIRED · PROFESSIONAL_ASSESSMENT (`screenInterruptionReason`, `:910`) |
| 15 | **Sinal "sim" depois do fim do plano** (`w = weeks.length`, que é o valor de `weekIndexOf` para essa data) | **HOLD genérico, sem rota clínica** |
| 16 | `w` igual a `null`, `undefined`, `"-1"`, `-1.5` ou `999` antes do início; `asOf` ausente; `event.id` ausente; versão de contrato errada | HOLD (malformado: nada é decidido, conforme a regra do QRE) |
| 17 | Sinal como string `"yes"` em vez de `true` | Antes do início: HOLD. No dia de início: ASK ("answer each sign yes or no"). Nenhum dos dois é clínico. O iOS envia `Bool`, então o caso não é alcançável pela UI. |

## 3. Pareceres

### Q1. Encaminhar um "sim" a sinal de alerta antes da semana 1 pela rota clínica existente é seguro para o esporte e falha fechada? **ACCEPT**

- Para os sinais W1–W15 e X1–X4, o resultado é idêntico ao do dia de início: mesmo status, nível e sinais nomeados (teste `v1i161-redflag-before-week1.test.mjs:15-27` e sondagens 1, 7–12). O nível URGENT_CARE_ADVISED para W2–W5 e X1 é preservado (`v1-f08.mjs:57-58`).
- É falha fechada. Nada é prescrito (`proposal: null`, `applied: false`), a visão fica BLOCKED sem sessões executáveis, e o plano não é reescrito (`:26` do teste).
- O ramo novo só entra com cronologia inválida e o resto bem formado. Ele não amplia o que uma revisão malformada decide (sondagem 16).
- Encaminhar por sinal independe da data. Isso não é julgamento esportivo nem clínico: é a aplicação, em todo lugar, de uma rota de segurança que já existia. Não há o que flexibilizar aqui (AGENTS regra 14, categoria 1).

### Q2. Algum "sim" de alerta antes da semana 1 ainda pode terminar sem rota? **CHANGES_NEEDED**

Sim. Três lacunas da mesma classe do #161:

1. **Flags clínicas da tela de elegibilidade sem sinal W/X** (sondagem 13). Alcançável no iOS. "Não estou 100%" sempre envia uma tela respondida na hora (`NotFeeling100ViewModel.swift:8-12`, #72), e a tela permite responder "sim" às seis flags (`SafetyComponents.swift:72`; `Intake.swift:38`, `statesAClinicalFlag`). Antes do início, a resposta "tenho uma lesão/dor" recebe o HOLD genérico. No dia de início, a mesma resposta recebe CLINICAL_HUMAN_REQUIRED (`r6-adaptation.mjs:587`). É exatamente a assimetria que o #161 descreve, por outro canal clínico. A constituição exige (SSCTR-05): "If an answer reveals a clinical concern, route accordingly."
2. **Pausa declarada com motivo clínico** (sondagem 14). No dia de início é clínica (`screenInterruptionReason`, `:910`). Antes do início recebe o HOLD genérico. A alcançabilidade pela UI antes do início não foi verificada (`Reviews.swift:192`, `reportBreak`). Mesmo assim, o motor não pode depender da UI para isso.
3. **Depois do fim do plano** (sondagem 15). `weekIndexOf` dá `w >= weeks.length`, `preStart` é falso e um "sim" a dor no peito recebe o HOLD genérico. Isso fica fora da janela "antes da semana 1", mas responde à pergunta sobre "outros valores de weekIndex". Não é regressão do #166.

Sem lacuna: qualquer `w` inteiro `<= 0`, ou `w` válido com data fora da semana (sondagem 7), respostas parciais (9), elegibilidade ausente (10) e os três portadores de sinal (8). Data de início ausente não chega a este ponto, porque `validProgram` dá HOLD de integridade antes (`:502`). Quando há falha de contrato ou de `asOf`, nada é decidido por regra do QRE. Pela custódia, esses campos vêm do servidor, então essa falha só aconteceria por defeito do host (sondagem 16; risco residual aceito, ver C6).

**Condições (bloqueiam o fechamento do #161 e REAL_ATHLETE_READY; não bloqueiam o merge do diff atual, que é ganho líquido sem regressão):**

- **C1.** No mesmo ramo "só a data falhou" (`:564`), uma revisão bem formada antes do início também deve seguir a rota clínica já existente em dois casos:
  - (a) flag clínica na elegibilidade (`CLINICAL_KEYS` com `isYes`, ou `status` CLINICAL / PAIN_OR_INJURY), com o mesmo resultado de `:587`;
  - (b) pausa cujo motivo `screenInterruptionReason` classifica como clínico ou possivelmente clínico, com o mesmo resultado do dia de início.

  Nenhuma regra nova: o objetivo é paridade com o dia de início, que os testes devem verificar caso a caso (status, nível e motivo), como `v1i161…test.mjs` já faz para os sinais. Quando houver sinal "sim" junto, o sinal continua definindo o nível (CCP-79 item 2). A implementação é da Engenharia, a verificação do QRE.
- **C2.** Abrir issue separada (segurança, bloqueia release para atleta real) para revisões datadas **depois** da última semana: um sinal "sim" ou uma flag clínica deve seguir a mesma rota. Uma revisão malformada continua sem decidir nada.

### Q3. "Nada planejado nem registrado" está certo, ou a pausa deveria persistir? **ACCEPT_WITH_CONDITIONS**

O comportamento está certo, e mais seguro do que a nota diz: **a pausa persiste**. `withHoldFact` (`:46`) grava `CLINICAL_HOLD` no registro, `withReference` (`:67`) deixa a pendência clínica, a custódia persiste os dois (`custody.mjs:311`, `:326`), e a visão fica BLOCKED no dia 1 e depois (sondagens 1–4). O plano **não** começa normalmente se o atleta reabrir o app. A saída é a declaração de prontidão no caminho normal (sondagem 6). É isso que a falha fechada exige: um alerta sem rota persistente seria esquecido ao reabrir o app.

"Nada planejado" está correto. "Nada registrado" **não** está: o hold é registrado, e uma pausa declarada também (`keep`, `:544`; sondagem 12). Os relatos de sessão não são gravados, mas antes do início não existem.

**Condições:**

- **C3.** Corrigir o texto (só documentação, sem mudar comportamento) em CCP-161 §2 e §4, no campo `change` da emenda AMENDMENT-8 e no comentário de `:558-562`. A redação deve dizer: nada é planejado; o hold clínico e a pausa declarada são registrados e persistem até a declaração de prontidão; nenhum relato de sessão vem dessa revisão. Um registro de emenda que contradiz o próprio comportamento atrapalha revisões futuras.
- **C4.** Fixar a persistência em teste de regressão (hoje o teste só olha a visão logo após o envio, `:25`):
  - no dia 1, a visão está BLOCKED, com 0 executáveis e o nível URGENT preservado;
  - uma segunda revisão antes do início, sem sinal, mantém o hold;
  - uma declaração de prontidão no dia 1 libera.

**Nota de experiência (não é condição de segurança; dono: Product/UX + Engenharia):** antes do início, a declaração de prontidão não libera o hold (sondagem 5), mas o texto da rota diz "When you are ready to train again, you can tell us sport by sport". Um atleta que foi atendido antes do dia 1 recebe "Prior clinical dependency is preserved; this reference cannot clear it". Classificação pela regra 14: **categoria 4** (preferência de experiência entre alternativas seguras). Aceitar a prontidão antes do início, ou explicar que ela vale a partir do 1º dia, são opções igualmente seguras, porque nada é executável enquanto o hold está de pé. Flexibilizar aqui em favor da experiência é legítimo. O que não pode mudar é a regra de que só uma declaração de prontidão libera.

**Observação fora do escopo do #161 (categoria 5 / defeito, não segurança):** uma revisão antes do início **sem** sinal (paridade do teste `:29-32`) deixa a visão em NEEDS_INPUT com `missingInputs: []` até o dia 1, sem sessões executáveis e sem pergunta respondível (mesma visão da sondagem 13, reproduzida também sem flag nem sinal). É conservador e não traz risco esportivo, mas a intenção do atleta (descansar/reduzir) se perde e o app fica sem caminho. Fica com Engenharia + Product.

### Q4. Cria julgamento clínico além do `signRoute` da CCP-79? **ACCEPT**

Não cria. O conjunto de sinais (`:564` é igual a `:574`), a função de rota (`signRoute`, `v1-f08.mjs:59`), o nível (`guidanceOf`, `:58`, `INTERIM_PENDING_G04`), o texto ("stop now and seek urgent medical care… call your local emergency number" / "seek a professional assessment") e o status são os mesmos. O diff decide **quando** a rota existente é alcançada, não **o quê** ela diz. A C1 também não cria regra clínica: só exige que as duas rotas clínicas que já existem (`:587` e `screenInterruptionReason`) sejam alcançadas antes do início. Nada aqui diagnostica, libera nem prescreve. O conteúdo clínico continua CLINICAL_HUMAN_REQUIRED e pendente da G04.

## 4. Classificação (AGENTS regra 14)

| Item | Categoria | Flexível? |
|---|---|---|
| Rota clínica de um sinal "sim" independe da data; o hold persiste até a prontidão; nada é prescrito | 1. Segurança/elegibilidade não negociável | Não |
| C1 (flags e pausa clínica antes do início) e C2 (depois do fim) | 1 | Não |
| Revisão malformada não decide nada (QRE) | 1 (integridade; dono QRE) | Não |
| C3 (texto) e C4 (teste) | Fidelidade do registro / evidência | Não |
| Prontidão antes do dia 1: aceitar ou explicar | 4. Preferência de experiência entre alternativas seguras | Sim, em favor da experiência |
| NEEDS_INPUT vazio depois do HOLD sem sinal | 5. Conservadorismo sem risco real (defeito) | Sim, corrigir em favor da experiência |

Estabilidade do plano: com sinal, o plano fica guardado e não muda (`:26` do teste) e volta pelo caminho normal de prontidão (sondagem 6). Não há replanejamento desnecessário.

## 5. Campos separados

- **Disposição:** Q1 ACCEPT · Q2 CHANGES_NEEDED · Q3 ACCEPT_WITH_CONDITIONS · Q4 ACCEPT.
- **Evidência:** não há afirmação científica nova. A rota é de segurança (falha fechada). O conteúdo clínico é OUT_OF_SCOPE_CLINICAL e está pendente da G04.
- **Ação proposta:** o merge do diff atual é aceitável como ganho de segurança sem regressão. O #161 continua aberto até C1, C3 e C4. A issue nova da C2 deve ser criada. **REAL_ATHLETE_READY = NO** até C1 e C2.
- **Gate e publicação:** este parecer não fecha gate, não publica Product Truth e não autoriza release. QRE e Core continuam pendentes (CCP-161 §4).
- **Revalidação humana:** sem impacto prescritivo, então não há entrada na fila de revalidação humana financiada. Encaminhamentos clínicos não esperam financiamento.
- **C5 (re-revisão):** nova revisão SSCTR se mudar `signRoute`, `guidanceOf`, `CLINICAL_KEYS`, `screenInterruptionReason`, `weekIndexOf` ou a validação de `:554-566`, ao entregar C1/C2, ou se houver evento adverso.
- **C6 (risco residual aceito):** uma revisão com sinal "sim" mas malformada por defeito do host continua sem rota (regra do QRE). Como defesa em profundidade, Engenharia/Product podem considerar: quando um envio com sinal "sim" voltar com algo diferente de CLINICAL_HUMAN_REQUIRED, o app mostra o texto interino de "pare e procure atendimento" que já existe. Isso é recomendação, não condição.

Arquivos: `CoachingCore/src/r6-adaptation.mjs`, `CoachingCore/src/v1-f08.mjs`, `CoachingCore/src/boundary/custody.mjs`, `CoachingCore/src/boundary/views.mjs`, `CoachingCore/test/v1i161-redflag-before-week1.test.mjs` (todos no head `9d0907ce` do PR #166); `ios/Packages/RepMileUI/Sources/RepMileUI/Features/Adapt/Presentation/ViewModels/NotFeeling100ViewModel.swift`; `ios/Packages/RepMileUI/Sources/RepMileUI/Features/Adapt/Presentation/Views/SafetyComponents.swift`; `ios/Packages/CoachingPresentation/Sources/CoachingPresentation/Requests/Intake.swift`.
