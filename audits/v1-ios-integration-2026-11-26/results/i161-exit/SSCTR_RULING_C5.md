# SSCTR: nova revisão C5 do #161 e do #193 (rotas clínicas fora do plano)

**Registro:** SSCTR-I161-R2 (condição C5 do SSCTR-I161-R1) · 2026-12-02 · agente SSCTR-1.0.0 · constituição SSCTR-CONST-1.0.0 · protocolo de evidência 1.0.0.
**Instância:** instância nova chamada pelo Chief. É uma revisão em contexto independente, não uma revisão humana nem uma validação clínica ou empírica. O revisor não escreveu o código revisado.
**Autoridade:** PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. O julgamento clínico continua **CLINICAL_HUMAN_REQUIRED**. A V1 não tem orçamento para um revisor clínico humano, então este parecer segue os critérios de mitigação de risco: falha fechada, encaminhamento conservador e orientação clara para procurar atendimento.
**Alvo:**
- PR #166, branch `claude/v1-ios-integration-i151-ccp-plan2`, head `4f680e07`;
- commit de motor `84b6c855` (`CoachingCore/src/r6-adaptation.mjs` e `CoachingCore/test/v1i161c-clinical-routes-outside-the-plan.test.mjs`);
- registro `b998d03c` (`CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json`, emenda `REPMILE-COACHINGCORE-V1-I161-CLINICAL-ROUTES-AMENDMENT-9`);
- CCP-161 §2/§4/§5 e a evidência em `results/i161-c1-i193/`.

Salvo indicação contrária, as linhas citadas são do head `4f680e07`.
**Modo:** somente leitura. Não alterei código, teste nem arquivo do PR. Este arquivo é a única escrita.

## 0. Capacidades e acesso

- **Ferramentas:** leitura do repositório, `git show`/`git diff` e execução local do motor (Node 24) no worktree do PR. As sondagens passam pelo limite real de integração (`createIntegration` e custódia), com atletas sintéticos e as duas visões de regras (R6 e PLAN-2A). Os scripts ficaram no scratchpad da sessão e não foram commitados.
- Para comparar com a AMENDMENT-8, rodei as mesmas sondagens numa cópia de scratch com `r6-adaptation.mjs` de `22c3d3c2`. Entre `22c3d3c2` e `84b6c855` esse é o único arquivo de `src/` que mudou.
- **Testes executados:** `v1i161c-…test.mjs` e `v1i161-redflag-before-week1.test.mjs`, 35/35. Não rodei a suíte inteira. A evidência do implementador (`npm-test.txt`) registra 2028/2028.
- **Literatura:** não fiz busca, e nenhuma era necessária. A pergunta é de fidelidade de engenharia, sobre se rotas clínicas que já existem são alcançadas. Não há afirmação científica nova. Nenhuma conclusão abaixo depende de literatura. Não avaliei o conteúdo clínico (sinais, níveis, textos), que continua `INTERIM_PENDING_G04`.
- **Delegação:** nenhuma.

## 1. O que o diff faz

`r6-adaptation.mjs`:

- `:567` mantém `preStart`.
- `:568` acrescenta `postEnd`, que exige ao mesmo tempo:
  - `asOf` local presente;
  - `w` inteiro e `w >= weeks.length`;
  - existir uma última semana;
  - `asOf` posterior ao último dia do plano (`onDate(lastWeek.startDate,6)`).
- `:569` define `dateOnly`: todas as falhas são de cronologia, ou são `weekIndex` com `preStart` ou `postEnd`.
- `:571-572` é a rota de sinais da AMENDMENT-8, sem mudança.
- `:573` dá HOLD imediato para uma revisão malformada, como antes.
- Uma revisão `dateOnly` segue então pelo **mesmo caminho de um dia do plano**, com quatro pontos de saída:
  1. `:594`: porta da flag clínica de elegibilidade, sem mudança (`clinicalGate`);
  2. `:598`: elegibilidade ausente ou vencida e sem sinal dá o HOLD de cronologia, no lugar do ASK;
  3. `:601`: o ASK pós-prova é pulado;
  4. `:607`: uma guarda com status diferente de CLINICAL leva ao HOLD de cronologia; a guarda clínica segue em `:608-611`, sem mudança.
- Depois vêm os HOLDs de integridade (`:612-635`), na mesma ordem.
- `:638`: `clinicalRoute(kind, review)`, a mesma função de `:686` no dia do plano (definida em `:1035`). Ela devolve a rota clínica ou o HOLD de cronologia. Uma declaração de prontidão não tem triagem, então resulta no HOLD de cronologia.
- Toda saída passa por `finish` (`:501`), que aplica `withReference` (`:65`, a dependência clínica fica pegajosa em `:67`) e `withHoldFact` (`:46`, o fato `CLINICAL_HOLD`).

## 2. Sondagens (motor real, head `4f680e07`)

**Matriz principal:** 12 respostas clínicas e 3 controles, em 5 janelas (2 dias e 1 dia antes do início; 1, 9 e 60 dias depois do fim), nas duas visões de regras. A referência de comparação é a mesma resposta no meio do plano (semana 4).

| Resposta | Dia do plano | Antes do início (−2, −1) | Depois do fim (+1, +9, +60) |
|---|---|---|---|
| Sinal: dor no peito | CLINICAL · URGENT | igual · BLOCKED · 0 executáveis · `CLINICAL_HOLD` | igual · BLOCKED · 0 · `CLINICAL_HOLD` |
| Sinal: inchaço | CLINICAL · PROFESSIONAL | igual, idem | igual, idem |
| Flag `injury`, `illness`, `clinicalConcern`; `status` CLINICAL | CLINICAL · PROFESSIONAL | igual, idem | igual, idem |
| Pausa INJURY, ILLNESS ou texto clínico, por WEEKLY_REVIEW, RETURN_AFTER_PAUSE ou UNAVAILABLE_DAY | CLINICAL · PROFESSIONAL | igual, idem | igual, idem |
| Substituição de exercício com dor (`pain: true` ou texto clínico) | CLINICAL · PROFESSIONAL | igual, BLOCKED | igual, BLOCKED |
| Controles sem resposta clínica: nada, pausa TRAVEL, sem elegibilidade | KEEP, MODIFY ou ASK | HOLD de cronologia | HOLD de cronologia |

Em todas as linhas clínicas, status, nível, motivo e sinais são idênticos ao dia do plano. Em todas as janelas: `proposal: null`, `applied: false`, visão BLOCKED com 0 sessões executáveis, e um fato `CLINICAL_HOLD` no registro. Não encontrei nenhuma resposta clínica fora do plano que termine sem rota, nem nenhuma prescrição. A substituição com dor não está nos testes do implementador, mas também passa por `clinicalRoute`.

**Bordas e falha fechada (motor direto):**

| Caso | Resultado |
|---|---|
| `w = L` com `asOf` no **último dia** do plano (L = número de semanas) | HOLD (malformado). A custódia não gera esse caso, porque `weekIndexOf` dá `L−1` nesse dia. |
| `w = L` com `asOf` em `fim+1`, 00:30 local | CLINICAL (a borda do dia local está correta) |
| `w = L−1` (válido) ou `w = 999`, com `asOf` depois do fim | CLINICAL |
| `w = −1` ou `w = L` com `asOf` **dentro** do plano | HOLD |
| `w` não inteiro depois do fim; versão de contrato errada; `event.id` vazio | HOLD |
| `observations`/`actualLedger` que não são lista; `athleteModel` inválido (fora do plano, com pausa clínica) | O HOLD de integridade de cada um, como no dia do plano |
| `referenceState` adulterado + pausa clínica, fora do plano | HOLD (no dia do plano, HOLD de integridade da referência) |
| `referenceState` adulterado + flag clínica, fora do plano | CLINICAL (a porta da flag vem antes da guarda, como no dia do plano) |
| Sinal "sim" sem tela de elegibilidade, fora do plano | CLINICAL · URGENT |
| Pausa clínica **sem** tela de elegibilidade, fora do plano | HOLD de cronologia (no dia do plano, ASK pedindo a tela; ver §3, Q3) |

**Persistência:**
- Aberto antes do início, por flag, pausa ou sinal:
  - uma 2ª revisão sem sinal antes do início continua CLINICAL;
  - uma prontidão antes do início continua CLINICAL ("Prior clinical dependency is preserved");
  - no dia 1, BLOCKED, com 0 executáveis e o nível preservado (URGENT ou PROFESSIONAL);
  - uma revisão sem sinal no dia 1 continua CLINICAL;
  - uma prontidão no dia 2 resulta em MODIFY/RETURNING, com 6 executáveis.
- Aberto depois do fim: uma revisão posterior sem sinal continua CLINICAL; a pausa declarada fica no registro (`INTERRUPTION_DECLARED`).
- Prontidão antes do início com o hold **só** no registro, sem estado de referência: HOLD, e nenhum `READINESS_DECLARED` é gravado. Não libera.

**Relatos de sessão** (um relato da última semana enviado em `fim+1`, junto com a resposta clínica):

| Rota | Último dia do plano | `fim+1` |
|---|---|---|
| Sinal | gravado | **não gravado** |
| Flag clínica | gravado | gravado |
| Pausa clínica | gravado | **não gravado** |
| Guarda (hold existente) | — | gravado |

**Saída do hold depois do fim:**

| Caso | Prontidão depois do fim | Novo plano (`restart`) |
|---|---|---|
| B. Hold aberto depois do fim (AMENDMENT-9) | CLINICAL, sem `READINESS_DECLARED` | CLINICAL ("before a new plan … readiness declaration", `v1-f08.mjs:326`) |
| C. Hold aberto na última semana, que dura além do fim | CLINICAL | CLINICAL |
| C na AMENDMENT-8 (`22c3d3c2`) | CLINICAL | CLINICAL. **Já existia.** |
| B na AMENDMENT-8 | HOLD genérico, sem hold nem rota clínica | (sem hold) |

## 3. Respostas às perguntas do implementador

### Q1. O ramo `dateOnly`: **confirmado**

- `postEnd` exige inteiro, `w >= weeks.length` e `asOf` depois do último dia (`:568`).
- Índice além do plano com data dentro do plano ou antes do início continua malformado: as sondagens dão HOLD, e o teste `:100` cobre o caso.
- `w = 999` depois do fim é aceito como data. Isso é simétrico a `preStart`, que aceita qualquer inteiro `<= 0`. Como o único efeito possível é uma rota clínica, sem prescrição, não vejo risco.
- O ramo só reusa regras existentes:
  - `signRoute` (`:572`);
  - a porta de elegibilidade (`:594`, linha sem mudança);
  - a guarda (`:603`, `:608-611`);
  - `clinicalRoute` (`:638`, a mesma função de `:686`), que inclui `substitutionClinical` (`:915`) e o episódio clínico do registro (`EPISODE_CLINICAL`).
- **Nenhuma regra clínica nova.** Sinais, níveis, textos e status são os de sempre.

### Q2. Basta comparar status, nível, motivo e sinais? **Sim para C1/C2, com uma recomendação**

Esses quatro campos são o conteúdo da rota que o host mostra. A persistência não depende da rota escolhida: toda saída passa por `finish`, `withHoldFact` e `withReference`. As sondagens confirmaram o `CLINICAL_HOLD` e a visão BLOCKED com 0 executáveis em todos os casos e janelas.

A forma do registro só difere nos relatos de sessão (ver C3). **Recomendação (não é condição):** acrescentar ao teste do #193 o mesmo assert de visão BLOCKED e 0 executáveis que o teste C1 já faz (`:45`), mais o fato `CLINICAL_HOLD` para todos os `CASES`. Hoje o lado "depois do fim" (`:47-55`) só compara a rota.

### Q3. Diferenças no caminho `dateOnly`: **todas em falha fechada**

- **Guarda HOLD/ASK → HOLD de cronologia (`:607`).** Os dois lados não decidem nada. Uma dependência clínica no estado de referência continua vencendo por `withReference` (`:67`). A porta da flag vem antes da guarda nos dois caminhos (sondagem com referência adulterada).
- **ASK pós-prova pulado (`:601`).** Depois do fim, `phases[w]` com `w >= L` é indefinido, então a condição nunca se aplicaria. Com `w` válido e data fora da semana, pular o ASK só leva a uma rota clínica ou ao HOLD. O resultado é mais conservador que o dia do plano, onde esse ASK vem antes de `clinicalRoute`.
- **HOLDs de integridade antes de `clinicalRoute`.** A ordem é a mesma do dia do plano (`:612-635` antes de `:638`, como antes de `:686`). Isso foi verificado nas sondagens.
- **Uma diferença que não foi listada.** Uma pausa clínica **sem** tela de elegibilidade, fora do plano, recebe o HOLD de cronologia (`:598`). No dia do plano, recebe o ASK pela tela, e a rota clínica vem depois. Nenhum dos dois é clínico, e nos dois nada é prescrito. Hoje o app não monta `.reportBreak` (só aparece em `FixtureCoaching.swift:155`), e `eligibility` é opcional em `ReviewRequest` (`Reviews.swift:176`). **Restrição para o futuro fluxo de pausa (Product + Engenharia):** ele deve enviar a tela de elegibilidade, como os outros fluxos fazem (GAP-20). Sem a tela, uma pausa clínica fora do plano fica sem rota e sem pergunta.

### Q4. A prontidão antes do dia 1 continua sem liberar? **Sim**

`:638`, com `readinessOk`, leva ao HOLD de cronologia. `withReference` (`:67`) converte o resultado em CLINICAL "Prior clinical dependency is preserved". Sem estado de referência, o resultado é HOLD, e nenhum `READINESS_DECLARED` é gravado. A visão no dia 1 continua BLOCKED, e a prontidão num dia do plano libera (teste `:87-89`). A nota de experiência do R1 (categoria 4) continua de pé, sem mudança.

## 4. Pareceres por condição

### C1. Flag de elegibilidade e pausa clínica antes da semana 1: **ACCEPT**

- **Código:** `r6-adaptation.mjs:567`, `:569`, `:594`, `:603-611`, `:638`, `:1035`.
- **Teste:** `v1i161c-…test.mjs:27-46`. São 7 respostas, comparadas com o dia de início nas duas visões, com visão BLOCKED e 0 executáveis. 28 dos 32 testes falham primeiro na AMENDMENT-8 (`failing-first-amendment-9.txt`).
- **Sondagens:** 12 respostas clínicas × 2 janelas × 2 visões, todas idênticas ao dia do plano.
- Quando há sinal junto com flag, o sinal define o nível (CCP-79 item 2), conforme o teste `:34` e a sondagem.

### C2 (#193). Revisões depois da última semana: **ACCEPT**

- **Código:** `:568-569`.
- **Testes:** `:47-65` e `:92-107` (malformadas, inclusive depois do fim).
- **Sondagens:** `fim+1`, `+9` e `+60`, a borda 00:30 local e `w = L−1`/`L`/`999`. Todas as respostas clínicas tomam a rota do dia do plano, e nada é prescrito.
- O beco sem saída depois do fim (C7, abaixo) não é falha da C2: já existia para holds abertos dentro do plano, e antes a alternativa era não ter rota nenhuma.

### C3. Texto "nada registrado": **ACCEPT_WITH_CONDITIONS**

O erro do R1 foi corrigido. O hold e a pausa **são** registrados e persistem (CCP-161 §2 `:17-19`; comentário `:563-565`; `corrects` em `I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json:118-124`). O campo da AMENDMENT-8 não foi reescrito, o que está certo para um registro escrito uma vez.

O texto novo, porém, acrescenta uma afirmação que vale só em parte: "no session report comes from such a review" / "nenhum relato de sessão vem dessa revisão" (`:565`, CCP-161 `:18`, `corrects.now`).
- Vale para as rotas de sinal (`:572`) e de pausa (`:638`), que usam `keep` e não gravam relatos.
- **Não vale** para a rota da flag (`clinicalGate`, `:591`) nem para a da guarda (`:610`). As duas chamam `recordedFacts` (`:584`) e gravam os relatos que a revisão traz. Na sondagem com um relato da última semana enviado em `fim+1`, flag e guarda gravaram o relato; sinal e pausa, não.

**Condições:**

- **C3a (só documentação, pode entrar neste PR, verificação pelo QRE):** dizer exatamente o que acontece. Fora do plano, as rotas de flag e de guarda gravam os relatos de sessão que a revisão traz, como num dia do plano (CF-OBS-1, CCP-79 item 5); as rotas de sinal e de pausa não gravam. O lugar é CCP-161 §2/§5 e o comentário de `:558-566`; o `corrects` da AMENDMENT-9 fica como está, e a precisão é anotada na próxima emenda. De passagem: CCP-161 §5 `:51` cita a porta da flag em `:587`, mas no head ela está em `:594`.
- **C3b (issue separada, dono Engenharia + Data; não bloqueia o #161):** decidir se as rotas de sinal e de pausa fora do plano também devem gravar os relatos, como manda o CCP-79 item 5 ("a safety alert never discards the facts of a session"). Do lado esportivo, **gravar é preferível**: preserva o histórico que o próximo plano lê (C-Q08-1, exposição executada nos últimos 28 dias). Hoje a perda vai na direção conservadora (o novo plano veria menos treino), então não há risco esportivo. Não é condição de segurança.

### C4. Teste de regressão da persistência: **ACCEPT**

- **Teste:** `v1i161c-…test.mjs:76-90`. Cobre o `CLINICAL_HOLD` no registro, a 2ª revisão antes do início que mantém o hold, o dia 1 BLOCKED com 0 executáveis e URGENT preservado, e a prontidão no dia 1 que libera e retoma o plano.
- As sondagens estendem a persistência às rotas de flag e de pausa e à janela depois do fim.
- Recomendação (não é condição): fixar também em teste a persistência das rotas de flag e de pausa e o caso "prontidão antes do início não libera". Os dois foram verificados nas sondagens.

## 5. Achado novo: sem saída do hold depois do fim do plano (C7)

**Fato.** Um hold clínico que existe depois do último dia do plano não tem saída:
- a declaração de prontidão depois do fim cai no HOLD de cronologia (`:638`), que `withReference` torna CLINICAL, e nenhum `READINESS_DECLARED` é gravado;
- o novo plano (`restartIntake`) exige essa declaração antes (`v1-f08.mjs:326`, `missingInputs: ['readiness']`);
- o atleta fica em BLOCKED para sempre, e o app manda "tell us … that you are ready" por um caminho que não funciona.

**Origem.** O problema já existia na AMENDMENT-8 para um hold aberto dentro do plano que dura além do fim (caso C, reproduzido em `22c3d3c2`). A AMENDMENT-9 estende o problema ao hold aberto depois do fim (caso B), que antes não tinha **nenhuma** rota clínica. Trocar "sem rota" por "rota sem saída" é a troca certa do ponto de vista de segurança. **Não é regressão.**

**Classificação (regra 14).** O hold em si é da categoria 1. A falta de saída é um defeito da categoria 5 (conservadorismo sem risco real), e é material para atleta real.

**Restrição esportiva para a correção (sem regra clínica nova):**
- só uma declaração de prontidão explícita libera o hold; tempo decorrido ou um plano novo, sozinhos, não liberam;
- a declaração depois do fim deve ser **registrada** (`READINESS_DECLARED`, ligada aos holds), sem planejar nada sobre o plano encerrado, ou ser aceita pelo próprio `restart`;
- o novo plano aplica o piso que já existe depois de hold clínico (C-Q08-2: `restart.minimumClass` MODERATE, restrições em vigor, esportes não declarados prontos fora do plano);
- sinais "sim" na própria declaração continuam roteando primeiro.

A escolha da mecânica é da Engenharia + Product. O QRE verifica. Uma nova revisão do SSCTR é necessária na entrega.

**Encaminhamento.** Abrir issue própria. Ela **bloqueia REAL_ATHLETE_READY**, mas não bloqueia fechar o #161 nem o #193, cujo escopo é o roteamento.

**Observação fora de escopo (não investigada a fundo).** Uma prontidão dentro do plano, em semana de polimento ou de prova, com sessões não relatadas continua CLINICAL. O motivo mostrado é "Prior clinical dependency is preserved", enquanto `missingInputs` pede `observations.unreportedSessions|interruption`, e o motivo mostrado esconde a pergunta que de fato está pendente. O comportamento é anterior a este PR e o dono é Engenharia + UX. Pode ser um artefato do meu atleta sintético, que não relatou nada.

## 6. Fechamento

- **#161 (lado do motor):** pode fechar depois da **C3a**, que é só texto e não exige nova revisão do SSCTR; o QRE confere. C1 e C4 estão aceitas.
- **#193 (lado do motor):** **pode fechar.** A C2 está aceita. A falta de saída depois do fim vai para issue nova (C7).
- **O que ainda mantém REAL_ATHLETE_READY = NO:**
  1. **C7:** hold sem saída depois do fim do plano (issue nova, bloqueante).
  2. QRE e Core ainda pendentes sobre a AMENDMENT-9 (CCP-161 §5).
  3. O conteúdo clínico (sinais, níveis, textos) continua `INTERIM_PENDING_G04`, sem revisão clínica humana; vale a mitigação de risco (#87).
  4. O vermelho documentado do #160 na integração (`LiveSafetyJourneyTests`, `gates.txt`) e o #162, fora deste parecer.
  5. C3a ainda em aberto até a correção do texto.

## 7. Classificação (AGENTS regra 14)

| Item | Categoria | Flexível? |
|---|---|---|
| Rotas clínicas (sinal, flag, guarda, pausa, substituição) fora do plano; nada prescrito; o hold persiste até a prontidão | 1. Segurança/elegibilidade | Não |
| Revisão malformada não decide nada (QRE) | 1 (integridade) | Não |
| Só a declaração de prontidão libera o hold | 1 | Não; a mecânica da C7 é livre dentro disso |
| C7: falta de saída depois do fim | 5. Defeito, conservadorismo sem risco real | Sim, corrigir em favor da experiência, dentro da restrição acima |
| C3a (texto) | Fidelidade do registro | Não |
| C3b (gravar relatos nas rotas de sinal e de pausa fora do plano) | 3/5 (fidelidade de dados; a perda atual é conservadora) | Sim |
| Pausa clínica sem tela fora do plano dá HOLD, não ASK | 5 (alcançável só quando existir fluxo de pausa) | Sim, desde que o fluxo envie a tela |
| Prontidão antes do dia 1: aceitar ou explicar (do R1) | 4. Preferência de experiência | Sim |

Estabilidade do plano: nenhuma rota fora do plano reescreve o plano nem propõe mudança (`proposal: null`). Não há replanejamento desnecessário.

## 8. Campos separados

- **Disposição:** C1 ACCEPT · C2 ACCEPT · C3 ACCEPT_WITH_CONDITIONS (C3a; C3b em issue separada) · C4 ACCEPT · C7 nova (bloqueia REAL_ATHLETE_READY).
- **Evidência:** não há afirmação científica nova. É fidelidade de rota de segurança. O conteúdo clínico é OUT_OF_SCOPE_CLINICAL e está pendente da G04.
- **Ação proposta:** o merge da AMENDMENT-9 é aceitável. Fazer a C3a neste PR. Abrir as issues C7 (bloqueante para atleta real) e C3b.
- **Gate e publicação:** este parecer não fecha gate, não publica Product Truth e não autoriza release. QRE e Core continuam pendentes.
- **Revalidação humana:** sem impacto prescritivo, então não há entrada na fila de revalidação humana financiada. Encaminhamentos clínicos não esperam financiamento.
- **Nova revisão:** na entrega da C7; se mudar `signRoute`, `guidanceOf`, `CLINICAL_KEYS`, `screenInterruptionReason`, `clinicalRoute`, `weekIndexOf`, a validação de `:554-573` ou o portão de hold do `restartIntake`; ou se houver evento adverso.

Arquivos:
- no head `4f680e07` do PR #166: `CoachingCore/src/r6-adaptation.mjs`, `CoachingCore/src/v1-f08.mjs`, `CoachingCore/src/boundary/custody.mjs`, `CoachingCore/test/v1i161c-clinical-routes-outside-the-plan.test.mjs`, `CoachingCore/v1/I161_CLINICAL_ROUTES_OUTSIDE_THE_PLAN_V1.json`, `audits/v1-ios-integration-2026-11-26/results/i161-exit/CCP-161.md` e `audits/v1-ios-integration-2026-11-26/results/i161-c1-i193/`;
- no iOS: `ios/Packages/CoachingPresentation/Sources/CoachingPresentation/Requests/Reviews.swift` e `ios/Packages/RepMileUI/Sources/RepMileUI/Data/FixtureCoaching.swift`.
