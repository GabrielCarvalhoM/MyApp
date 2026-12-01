# CCP-D24 — volta de uma retenção do onboarding (#125)

**Autorização:** decisão do fundador na #125, comentário 7290226609 (30/11/2026; registrada pelo orquestrador em 7290349327): direção da opção A,
com experiência mínima e contextual. **Especificação:** parecer do SSCTR `SSCTR_MINIMAL_RETURN.md` §3 (na branch de orquestração,
`audits/v1-engineering-orchestration-2026-11-26/results/d24-exit/`). É o item seguinte da trilha de correções controladas (#79/#123, PR #117),
depois da emenda 4. Não é um novo ciclo de congelamento.

**Não libera REAL_ATHLETE_READY.** Saber se a pessoa está clinicamente apta continua CLINICAL_HUMAN_REQUIRED (#87). Não há prescrição para
gestação ou pós-parto.

## 1. Problema

Quem marca um sinal clínico no cadastro (ou não confirma a triagem) fica retido. O motor responde CLINICAL_HUMAN_REQUIRED (ou ASK), com
`enrolled:false`, e não grava nada. A declaração de prontidão só existe para quem já tem plano (`custody.mjs`, `submit` com
`READINESS_DECLARATION`). Por isso a pessoa retida não tinha saída; a única era apagar a conta.

## 2. O que muda (contrato)

**Entrada.** `enroll` (custódia, integração e `api.onboard`) aceita um bloco opcional:

```
retentionReturn: { readiness: { warningSigns, declaredRecovered, sports }, mergedAnswers? }
```

Os seis itens de Cuidados respondidos de novo vêm em `intake.athlete.eligibility`, no mesmo pedido. **Sem o bloco, o `enroll` responde e grava
byte a byte como antes** (5 casos fixados: plano, clínico, não confirmado, gestação, sem consentimento de sinais de saúde).

**Avaliação.** Uma decisão atômica, nesta ordem (`retentionReturnDecision`, `r6-index.mjs`):

| Passo | Condição | Resposta | Grava? |
|---|---|---|---|
| 1 | W2-W5 "sim" (ou X1 enviado mesmo fora do formulário) | `CLINICAL_HUMAN_REQUIRED`, `guidance.level=URGENT_CARE_ADVISED`, sinais nomeados, mesmo com o resto em falta ou recusado | não |
| 2 | qualquer outro "sim": sinal, item de Cuidados, causa de pausa clínica | `CLINICAL_HUMAN_REQUIRED`, o maior nível entre os itens "sim" (nunca rebaixado, #124) | não |
| 3 | intake fora do escopo V1 ou malformado | `UNSUPPORTED` / `INVALID_INPUT`, como no primeiro plano | não |
| 4 | item em falta ou fora do formulário (`returnSpeed`, `hold`, `exerciseResponse`, texto livre, modalidade não escolhida, `mergedAnswers` com a opção desligada) | `ASK` com **só** o que falta | não |
| 5 | `declaredRecovered:false`, ou nenhuma modalidade escolhida pronta | `NOT_READY_TO_RETURN` (sem pergunta de novo, sem laço de ASK) | não |
| 6 | tudo respondido e "não" | o primeiro plano, pelo motor composto (regras de força, calibração de corrida, formatos, perfil de FC), com os fatos de recomeço da prontidão | só com `PROPOSED` |

**Fatos de recomeço (passo 6).** `minimumClass:'MODERATE'`; uma marca própria **`fromRetention:true`**, que o `floorFor` lê como lê `fromRecord`
(nunca `fromRecord`: não existe registro); `notReady` com as modalidades não prontas (ficam fora do plano); as restrições de força; a pausa lida
como respondida pela declaração. Os fatos entram pelo símbolo `RESTART_FACTS`, só a custódia os passa; o intake nunca os carrega (`athlete.restart`
continua recusado).

**Saída e registro.** Igual ao `enroll` de hoje, com `guidance {level, wordingStatus}` e `warningSigns` quando o resultado é clínico. Com
`PROPOSED`, num único commit:

- o primeiro registro recebe uma linha `READINESS_DECLARED` selada (append-only, `inputHash`), com a declaração e a marca de origem fechada
  `ONBOARDING_RETENTION`, **sem causa**;
- o programa leva `restart.readinessEventId` = o `eventId` dessa linha, então revisões e recomeços futuros a leem (sem o HOLD de "plano mais
  antigo que o registro");
- o log de decisões recebe uma entrada `RETENTION_RETURN`;
- a resposta traz `release {basis:'READINESS_DECLARATION', readinessEventId}`.

Qualquer outro resultado, ou falha, não grava nada e deixa a retenção como está. Repetir o mesmo retorno depois do plano gravado responde
`CONFLICT_ALREADY_ENROLLED` (idempotente). O consentimento de sinais de saúde é exigido, porque a declaração é um fato F08.

**Fusões M1, M2, M4 (atrás de opção desligada).** `mergedAnswers {painNow, injuryNow, recoveredAndReady}` só é lido quando a integração/custódia é
criada com `retentionMerges:true` (padrão `false`). Desligado, `mergedAnswers` recebe ASK `retentionReturn.mergedAnswers`, e o caminho padrão
pergunta todas as chaves separadas (a reserva segura do SSCTR). Ligado:
- "não" responde todas as chaves que a fusão nomeia;
- "sim" responde só a chave ampla e nunca presume as outras;
- um conflito com a chave enviada à parte recebe ASK;
- M4 só vale com uma modalidade;
- a proveniência fica na linha (`readiness.merged {version:'D24-MERGE-1'}`).

**São mudança de contrato: Core e SEC validam antes de ligar.**

## 3. `loadHints` sob o piso (o SSCTR pediu para verificar)

`replay/d24-loadhints.mjs` e `loadhints.txt`: o mesmo atleta, com uma carga declarada de 20 kg no agachamento goblet, tem:
- `KNOWN=20` desde a semana 0 no primeiro plano comum;
- `ESTABLISH` e depois `FROM_LOG` na volta da retenção, com o piso ativo.

**Uma dica nunca vira dose planejada.** Ela só chega a dois lugares:
- a nota da linha de estabelecimento;
- `loggedLoadDecision`: uma carga que a pessoa **registra** depois da volta, a até um incremento da dica, é adotada de imediato, sem esperar um
  segundo registro igual.

É o comportamento de todo recomeço pelo registro hoje. Não foi mudado. Se a dica anterior à retenção deve sumir sob o piso é uma pergunta esportiva
para o SSCTR.

## 4. Consequências de contrato

- **CoachingHost (frente A).** A fachada só chama `api.onboard`. Para expor a volta, ela precisa:
  - passar `retentionReturn`;
  - limpar a retenção local **só** com `enrolled:true`;
  - tratar os status novos para o host: `NOT_READY_TO_RETURN` e a resposta clínica com `guidance` no `enroll`.

  Não mudei a fachada nem o Swift: é trabalho da frente A ou de um CCP-ONB.
- **App (frente C).** A jornada "Reavaliar meu retorno", em uma ordem: U1-U4 primeiro, os outros itens, prontidão e exposição. O formulário para no
  primeiro "Sim". O rascunho segue as regras do parecer. O status `NOT_READY_TO_RETURN` tem uma mensagem neutra.
- **Registro.** Uma linha `READINESS_DECLARED` pode agora existir sem `CLINICAL_HOLD` anterior e com o campo `origin`. Os leitores
  (`readableF08`, `standingHolds`, `restartIntake`) a leem como qualquer declaração. `declarationOk` exige o que exige hoje.
- **Contrato compartilhado.** IntegrationContracts e o enum Swift não mudam. As fixtures compartilhadas foram regeneradas e saíram byte a byte iguais.

## 5. Nova base

| | |
|---|---|
| Revisão | **REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5** |
| Registro | `CoachingCore/v1/CCPD24_RETENTION_RETURN_V1.json` (escrito uma vez, commit `36ee961`) |
| Commit do runtime | `4151a6f` (base `71b6b14`, a cabeça do PR #117) |
| Sucede | REPMILE-COACHINGCORE-V1-CCP79-AMENDMENT-4 (`3abf413`); a cadeia inteira continua byte a byte |
| Arquivos lidos pelo runtime | os mesmos 91; 8 emendados com o diff gravado: `r6-index`, `v1-index`, `r6-intake`, `r6-program`, `boundary/custody`, `boundary/integration`, `boundary/admission`, `boundary/api` |
| Verificador | `node CoachingCore/scripts/v1-ccpd24-amendment.mjs --check` (`amendment-5-check.txt`) |
| Bundle de produção | `coachinghost.js` `d67b4606938ac494…`, fixado no `BundlePin.swift`; `build.sh --twice` determinístico |
| Camada histórica | **REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-5** (`HISTORICAL_LAYER_RECORD_5.json`, escrito sozinho em `f008160`) |

O teste de integridade foi reapontado para a emenda 5 (o verificador da emenda 4 entra entre os anteriores). O manifesto histórico continua com 53
entradas: nenhum teste anterior de comportamento falha.

## 6. Evidência

Gates em `182f05c8`, refeitos em 01/12 depois da pausa: npm 1975/1975, histórico 53/53, verificador da AMENDMENT-5 91/91, bundle determinístico (`--twice`), pacotes Swift sem falha (CoachingHost 69, 1 teste opt-in de Keychain real pulado, documentado), `sim.sh all` 88/88 no RepMile-C-SwiftUI, guard só com APPROVAL. Tabela final em `gates.txt`. Arquivos:
- primeiro falhando: `failing-first-base.txt`;
- replays: `replay-base.txt`, `replay-amended.txt` e `replay/d24-replay.mjs`;
- `enroll-base.txt`, `loadhints.txt`;
- verificador: `amendment-5-check.txt`;
- suítes: `suite-final.txt`, `historical-run.txt`;
- CoachingHost: `coachinghost-swift-test.txt`, `coachinghost-build.txt`;
- simulador: `sim-all.txt`, `sim-manifest.json`;
- `guard-swift-size.txt`.

## 7. O que continua clínico, humano ou aberto

- Aptidão clínica: CLINICAL_HUMAN_REQUIRED (#87). "Não" nunca é liberação médica; só o motor libera, e só com o plano gravado.
- O texto da orientação continua INTERIM_PENDING_G04.
- **R-1 (SSCTR):** X1 (falta de ar ou palpitação com exercício) não é perguntado em nenhuma das duas vias de prontidão. Não bloqueia.
- **Fila humana:** o SSCTR registra QUEUED_FOR_FUNDED_HUMAN_REVALIDATION (piso estendido ao primeiro plano e fusões) quando revisar este CCP.
- **Revisões pendentes:** Core, SEC, QRE e SSCTR. O fundador aplica `governance:approved` depois das revisões e do último commit.
- **REAL_ATHLETE_READY = NO.**
