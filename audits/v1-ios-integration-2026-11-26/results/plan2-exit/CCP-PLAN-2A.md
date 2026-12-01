# CCP-PLAN-2 fase A — qualidade do plano (#151; #153 corrida, #155 força)

**Autorização:** direção do fundador de 01/12 (chat, relayed pelo orquestrador): satisfação e retenção pesam tanto quanto a fisiologia; corrida
estruturada **semanal** para GENERAL e REGULAR; segurança continua falhando fechada. **Especificação:** parecer SSCTR #151
(`audits/v1-engineering-orchestration-2026-11-26/results/i151-plan-quality/SSCTR_I151_REVIEW.md` e `SSCTR_I151_RECORDS.json`, commit `a49c2318` na
branch de orquestração), registros **SSCTR-I151-RUNQ**, **-RUNVOL** e **-STRDOSE**, todos APPROVE_WITH_CONDITIONS. Matriz de qualidade: adendo do
fundador de 01/12 (`docs/engineering/WORKFLOW.md`, commit `c562ee81`). É o item seguinte da trilha controlada depois da emenda 5; não é um novo ciclo
de congelamento. Fase B (divisões A/B/C, SSCTR-I151-SPLIT, #154) vem depois.

**Não libera REAL_ATHLETE_READY.** Nada clínico muda: sinais de alerta, CLINICAL_HUMAN_REQUIRED, elegibilidade e lesão seguem iguais.

## 1. Problema (uso real do fundador na build `a507102e`; investigação com atletas sintéticos)

- GENERAL/REGULAR: 16 semanas de corrida leve + longão; o portão de qualidade exigia RACE/PERFORMANCE (`r6-program.mjs`, `qualityAllowed`). Longão
  GENERAL 50 / REGULAR 60 min, abaixo do longão atual do atleta: o volume não crescia.
- Quem já treina sem carga atual declarada (FAMILIAR_UNKNOWN_LOAD): semana de estabelecimento 2×5, < 30 min, que também atrasava strides e qualidade.
- Acessórios uma série abaixo do principal; doses iguais para composto e isolado.

## 2. O que muda

Um **PLAN_QUALITY** congelado (`r6-authority.mjs`) aplicado como **visão operacional** (o mesmo mecanismo da extensão de eventos): a política R6 e
o seu hash **não mudam**. A visão só é lida com `planQuality:true` nas opções do motor; **a fachada do CoachingHost (o app) liga a opção** em
`createIntegration`, que a repassa em toda chamada `generateProgram`, `evaluateProgram` e `restartProgram` (plano e revisões nunca misturam visões).

| Regra (registro) | R6 | Fase A | Flex declarado pelo SSCTR |
|---|---|---|---|
| Corrida estruturada (RUNQ) | só RACE/PERFORMANCE | + GENERAL e REGULAR, **semanal**; os outros portões ficam (classe EASY_CURRENT/QUALITY_FAMILIAR, ≥ 3 dias de corrida, 2 semanas leves executadas antes do limiar, ≤ 1 por semana, nunca ao lado do longão, só pistas de esforço) | semanal = escolha do fundador |
| Strides (RUNQ) | após 2 semanas leves executadas | desde a semana 1 para EASY_CURRENT e QUALITY_FAMILIAR | FLEXED FOR EXPERIENCE |
| Longão (RUNVOL) | GENERAL 50, REGULAR 60 | até 75 min, ainda limitado pelos minutos declarados; teto de corrida única, fração 0,45 e um passo por semana **sem flex**; o plano avisa quando os minutos declarados limitam (`LONG_RUN_CAPPED_BY_DECLARED_MINUTES`) | — |
| Doses por papel (STRDOSE) | GENERAL 2×8–12; acessório = séries − 1 | principal 3×8–10; STRENGTH 4×4–6; RUNNING_SUPPORT 3×6–10; HYPERTROPHY 3×8–10 (até 4 séries); composto secundário 3×10–12; isolado/estabilidade 3×12–15; RIR 1–3, nunca falha, máx. 4 séries; MAINTAIN igual | — |
| Quem já treina (STRDOSE) | semana de estabelecimento 2×5 | sem semana de estabelecimento; 1ª exposição com rampa na sessão e as séries padrão com RIR ≥ 3; exposição inferior nova até ~1 dia antes de um longão/qualidade com 1 série a menos | FLEXED FOR EXPERIENCE |
| Iniciante completo (STRDOSE) | prática; depois 2×8 | prática; depois 2×12–15, carga leve, RIR ≥ 4; 2 séries no 1º bloco; padrão (3) depois dele; +1 série só na fronteira seguinte | iniciante não recebe as séries cheias na semana 1 |
| Tempo (STRDOSE) | corta acessórios primeiro | igual, e a sessão diz (`reasonCodes: STRENGTH_TRIMMED_TO_DECLARED_TIME`) | — |

**Fora da fase A:** divisões A/B/C e famílias por número de dias (SPLIT, fase B, #154); variedade (intervalos de 3–4 min depois da escada de
limiar; progressivo e fartlek como apresentações) de RUNQ; histórico do HealthKit (HK: Data/Privacy/Legal primeiro).

## 3. Por que a opção e não o padrão do motor

Com a visão ligada por padrão, ~90 testes ativos falham. Eles fixam de propósito o comportamento R6 (D52, liberação de qualidade por semanas
executadas, bases byte a byte #124 e CCP-D24, fixtures iOS). Migrá-los um a um sem enfraquecer o que protegem não cabe no prazo. Segui o precedente
da CCP-D24 (`retentionMerges`): **o motor sem a opção responde como R6, byte a byte**, e o app liga a opção. Virar o padrão do motor e migrar as
suítes é um item aberto, se o fundador quiser a visão em todo lugar e não só no app.

## 4. Consequências de contrato

- **CoachingHost (frente A).** `facade/entry.mjs` cria a integração com `planQuality:true`. Bundle `coachinghost.js` religado (`af39eb18…`),
  fixado no `BundlePin.swift`.
- **Fixtures compartilhadas.** `capture-fixtures.mjs` captura com `planQuality:true`, como o app faz os planos. 63 de 100 arquivos mudam: só o
  conteúdo do plano (séries, reps, sessões, estruturadas); nenhuma forma de contrato. Pela fachada, `reproduce-fixtures.mjs`: 98/98 iguais;
  `facade-calls.json` regenerado.
- **Planos já gravados.** `replay/plan2-stored-plan.mjs` (`stored-plan-review.txt`): um plano gravado pela integração R6 e revisto na 1ª semana
  pela integração do app (`planQuality:true`), no mesmo armazenamento: a revisão é aceita; a semana 1 fica byte a byte; as fases gravadas ficam (a
  semana de estabelecimento já feita continua); as semanas seguintes passam às doses da fase A. A estruturada só entra depois das semanas leves
  executadas, como manda o portão. Só um caso sintético: a estabilidade do plano em geral fica para o QRE (adendo do fundador).
- **IntegrationContracts e o enum Swift:** sem mudança.

## 5. Nova base

| | |
|---|---|
| Revisão | **REPMILE-COACHINGCORE-V1-CCPPLAN2-AMENDMENT-6** |
| Registro | `CoachingCore/v1/CCPPLAN2_PLAN_QUALITY_V1.json` (escrito uma vez, commit `74c27c4`) |
| Commit do runtime | `1ab9c52` (base `6030aee`) |
| Sucede | REPMILE-COACHINGCORE-V1-CCPD24-AMENDMENT-5 (`36ee961`); a cadeia inteira continua byte a byte |
| Arquivos lidos pelo runtime | os mesmos 91; 3 emendados com o diff gravado: `r6-authority`, `r6-program`, `boundary/integration` |
| Verificador | `node CoachingCore/scripts/v1-ccpplan2-amendment.mjs --check` (`amendment-6-check.txt`) |
| Bundle de produção | `coachinghost.js` `af39eb180021ccaa…`, fixado no `BundlePin.swift` |
| Camada histórica | **REPMILE-COACHINGCORE-V1-TEST-SUITE-SANITIZATION-6** (`HISTORICAL_LAYER_RECORD_6.json`, escrito sozinho em `dbfc78e`) |

O teste de integridade foi reapontado para a emenda 6 (o verificador da emenda 5 entra entre os anteriores). O manifesto histórico continua com 53
entradas.

## 6. Evidência

- **Matriz de qualidade (adendo do fundador):** `plan-quality-matrix.txt` (`replay/plan2-matrix.mjs`): 18 perfis sintéticos (`v1plan2-profiles.mjs`:
  iniciante completo, iniciante na corrida que treina força, intermediário híbrido, experiente em força começando a correr, híbrido consistente,
  condicionamento geral, hipertrofia + corrida, melhorar corrida sem prova, 10 km, meia, 2 a 6 dias, sessões curtas e longas, só peso do corpo,
  halteres em casa, longão limitado pelo tempo, exposição inferior antes do longão), plano inteiro, R6 e fase A lado a lado.
- **Testes novos:** `v1plan2-quality-matrix.test.mjs`, 12 testes: invariantes em todo perfil e toda semana (≤ 4 séries, RIR ≥ 1, ≤ 1 estruturada
  por semana e nunca ao lado do longão, minutos declarados respeitados, hash válido); determinismo; cada regra da tabela; e pela fronteira de
  integração (plano e revisão semanal com a mesma visão; sem a opção, o plano R6).
- **Primeiro falhando:** `failing-first-base.txt`: na base `6030aee7`, 10 dos 12 falham; os 2 guardas (invariantes, determinismo) passam, como
  devem, porque o R6 também os cumpre.
- **Sem a opção, R6 byte a byte:** `r6-digests-base.json` = `r6-digests-amended-off.json` (18 perfis), fixado em `v1plan2-r6-base-digests.json`.
- **Achados da matriz, corrigidos antes do commit:** a redução de 1 série atingia a 2ª exposição na semana (agora só a 1ª); o iniciante saltava de 2
  para 4 séries na 1ª fronteira (agora 2 → 3 → 4, uma por fronteira).
- **Observações da matriz (sem mudança, comportamento R6 existente):** em sessões de corrida de 30 min a estruturada só entra em algumas semanas
  (encaixe de tempo); reps projetadas dos principais ficam em 8 (a projeção não conhece cargas); exercícios de peso do corpo progridem por reps.
- **Gates:** npm 1987/1987, histórico 53/53, verificador da AMENDMENT-6 91/91, bundle determinístico (`--twice`), pacotes Swift sem falha (CoachingHost 69, o teste opt-in de Keychain real pulado, documentado), `sim.sh all` 88/88 no RepMile-C-SwiftUI, guard só com APPROVAL. Duas expectativas Swift atualizadas pela mudança pretendida (1ª semana BUILD; dead-bug 12 reps). Tabela em `gates.txt`.

## 7. O que continua clínico, humano ou aberto

- Aptidão clínica: CLINICAL_HUMAN_REQUIRED (#87). Nada desta fase muda triagem, sinais ou elegibilidade.
- **Revisões pendentes:** recheck independente do SSCTR das condições implementadas (os registros exigem antes de Verified), Core e QRE. O
  fundador aplica `governance:approved` depois das revisões e do último commit.
- **Abertos:** fase B (SPLIT, #154); variedade de RUNQ; HK; virar o padrão do motor; QRE da estabilidade de um plano gravado antes desta build.
- **REAL_ATHLETE_READY = NO.**

## 8. Recheck do SSCTR (`SSCTR_I151_RECHECK_CCP_PLAN2A.md`) — condição → código → teste

RUNVOL **CONFIRMED**; RUNQ e STRDOSE com condições, todas atendidas abaixo. Nova base: **REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7**
(`CoachingCore/v1/CCPPLAN2_RECHECK_V1.json`, commit `0fc9a04`; runtime `e4b6e3b`, base `fcd8316` = a cabeça que o SSCTR revisou; os mesmos 91
arquivos, 3 emendados: `r6-program`, `r6-authority`, `r6-adaptation`; bundle `b6f7510a…`; camada histórica SANITIZATION-7 em `973c018`).
Verificador: `node CoachingCore/scripts/v1-ccpplan2-recheck-amendment.mjs --check` (`amendment-7-check.txt`). Sem a opção, os 18 digests R6
continuam iguais à base `6030aee7`.

| Condição | O que mudou (só com a visão) | Teste (`v1plan2-quality-matrix.test.mjs`) |
|---|---|---|
| RUNQ c6 — cabe nos minutos declarados | `qualityFor` mantém o maior degrau da escada que cabe (`progression.heldForTime`); a estruturada não some e volta | `RECHECK RUNQ c6` (SHORT_SESSIONS, GENERAL_CONDITIONING: depois da 1ª, toda semana tem uma, dentro dos minutos) |
| RUNQ c5 — alternativa leve igual | estruturada GENERAL/REGULAR leva `alternative {role:'EASY', minutes}` e a explicação; corrida de prova não | `RECHECK RUNQ c5` |
| STRDOSE c1 — reps sem carga | acessório sem carga para no topo da faixa (≤ 15) com a nota "a dose se mantém" | `RECHECK STRDOSE c1` (18 perfis, toda semana) |
| STRDOSE (b) D1 — aviso único | a revisão que replaneja pela 1ª vez um plano R6 com a visão adiciona `PLAN_RULES_UPDATED` (não bloqueante); a seguinte o retira | `RECHECK D1` (plano R6 gravado → revisão → nota 1 vez; semana em curso igual; plano novo sem nota) |
| S1 — paridade de segurança | nenhum código novo: prova | `RECHECK S1` (dor, dor persistente, preocupação clínica, elegibilidade desconhecida, não confirmada; volta da retenção D24: pronto, não recuperado, sinal; restart sem e com dor; walk/jog byte a byte) |
| P1 (Core/QRE) — visão no plano | o plano grava `ruleView: 'CCP-PLAN-2A'`; quem chama sem a opção revisa pela visão gravada (`viewOptions`); opção explícita decide; plano R6 continua R6 | `RECHECK P1` |

`stored-plan-review.txt` (refeito): a revisão de um plano R6 gravado agora traz o aviso. Fora do escopo, sem objeção do SSCTR: RUNQ c3 (variedade),
STRDOSE c3 (captura D01), "progresso = carga" na apresentação.

**Gates da correção (em `973c018`):** npm 1993/1993, histórico 53/53, verificador da AMENDMENT-7 91/91, `build.sh --twice`, pacotes Swift como antes
(CoachingHost 69, 1 skip documentado). **Simulador NÃO passou ainda:** duas execuções sob disputa de UI (outras suítes no Mac) terminaram só com
travamentos do executor (signal kill/term), sem nenhuma asserção falhando (51/55 e 137/143). Precisa de uma nova execução em janela livre.

**Pendente:** simulador em janela livre; novo recheck do SSCTR nos commits da correção; Core e QRE; rebase da pilha #117→#150→#166 sobre a integração
(CCP-ONB-1), agendado pelo orquestrador.
