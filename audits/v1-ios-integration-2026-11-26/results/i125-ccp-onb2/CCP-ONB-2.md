# CCP-ONB-2 · Retenção clínica, janela da prova e rascunho do relato (#125)

**Origem:** #125 (PR #119 / #101; #113 D04 A e D24 A; #114 A6 opção B, condição técnica obrigatória). **Processo:** contrato §11, aditivo,
na branch `claude/v1-ios-integration-i125-ccp-onb2`, empilhada sobre o PR #121 (CCP-ONB-1). **CoachingCore: nenhum byte alterado.**
**Versões:** RM-ABC-CONTRACT-2 → **3**; RM-APP-PROJECTIONS-2 → **3** (`raceWindow`). Bundle de A reconstruído; 108/108 fixtures reproduzidas.

**Interação com #79/#123 (PR #117, ainda não integrado):** o PR #117 faz o motor responder UNSUPPORTED a um código de população especial
desconhecido. Esta CCP parte do que está integrado (motor que ignora o código). Nada aqui depende disso: a retenção D24 guarda o resultado
CLINICAL_HUMAN_REQUIRED, que o motor dá antes de olhar escopo, e o `hold` da CCP-ONB-1 continua retendo o item combinado. Quando #117 entrar,
um código combinado enviado por engano passa a dar UNSUPPORTED em vez de plano; a retenção D24 não muda.

## D24 · Retenção clínica no onboarding

| Ponto | Implementação | Prova |
|---|---|---|
| O motor | Onboarding com sinal clínico → `CLINICAL_HUMAN_REQUIRED`, `enrolled:false`; a custódia não grava nada fora de `PROPOSED` (`custody.mjs:234`) | `testClinicalOnboardingIsRetainedAcrossRelaunchUntilAccountErasure` |
| O estado no host | `HostSignals.onboardingRetention {since}` no arquivo de sinais do atleta: escrita atômica sob o lock do atleta, leitura que falha fechada (arquivo ilegível = nada é enviado), sobrevive ao relançamento, apagado com a conta | mesmo teste (reabre o host; `eraseAccount` remove o arquivo); `testAnUnreadableSignalsFileSendsNothing` |
| Leitura para "Hoje · retido por segurança" (1491:8646) | `CoachingReading.onboardingRetention() -> OnboardingRetention?` (`status`, `since`, `releasedBy`) | idem |
| Nada de matrícula falsa | `plan` continua `NOT_ENROLLED`; a retenção é um estado do host, nunca do motor | idem |
| Durabilidade (QRE P2-1) | Antes de enviar, sob o lock do atleta, a marca durável `onboardingInFlight` vai ao disco (sem ela nada é enviado), como o `pendingIntake` do restart (QRE-A-02); a resposta a resolve: CLINICAL sem matrícula vira a retenção, qualquer outra a limpa. Se a escrita da retenção falha, a resposta é PERSISTENCE_FAILURE (nunca "salvo") e a marca que ficou no disco segura a retenção. Ao abrir, marca sem registro = retida (`ONBOARDING_UNCONFIRMED`, `since` nulo, falha fechada); marca com registro (a matrícula aconteceu) = limpa | `testTheRetentionSurvivesAFailedWriteAndAProcessDeath` (marca não escrita; retenção não escrita e app morto; morte logo após a marca; marca ao lado de um registro) |
| Nenhum reenvio (SSCTR C4; Figma 838:3756) | Com a retenção de pé, `onboard` não envia nada e responde `CLINICAL_RETENTION` (estado BLOCKED), seja o mesmo rascunho, seja outro | idem (o mesmo rascunho e um sem o sinal: os dois recusados, nada chega ao motor) |
| Saída: "declarar prontidão" (843:1856) | **Sem caminho no motor para quem não tem registro.** A declaração de prontidão é uma revisão (`READINESS_DECLARATION`) que a custódia só aceita com registro (`custody.mjs:198`, NOT_ENROLLED); `readReadiness` e o recomeço conservador (`v1-f08.mjs restartIntake`, piso MODERATE) leem o registro; um intake não pode carregar prontidão (SEC-V1CPI-01). Por isso a retenção hoje só sai com o apagamento da conta (`releasedBy: ["ACCOUNT_ERASURE"]`) e nada foi inventado | — |

**Decisão necessária (D24-exit):** (a) emenda do motor: um primeiro plano que receba a prontidão declarada e aplique o recomeço conservador;
(b) produto: para quem não tem registro, a saída é um novo cadastro com a triagem respondida de novo, sem o piso conservador (a cópia
"O plano recomeça de forma conservadora" deixa de valer, e 838:3756 "refazer o cadastro não libera" muda); (c) manter só o apagamento da conta.
Dono: Founder + SSCTR (+ Core em (a)). Até lá, C mostra "Declarar" como indisponível para quem não tem registro (nunca uma saída que não existe).

## D04 · Janela de datas da prova

| Ponto | Implementação | Prova |
|---|---|---|
| Fonte | `Facade/app-projections.mjs raceWindow({kind,startDate})` **pergunta ao leitor congelado** (`r6-intake.mjs canonicalizeIntake`): que durações aceita (erro `weeks.4/8/12/16`, :85) e, para cada uma, que distâncias em dias não recusa com `event.withinHorizonAndNotImmediate` (:122). Nenhum número do motor é copiado | `projections.test.mjs` (cada limite: o dia aceito matricula na fronteira real, o dia seguinte e o anterior dão INVALID_INPUT) |
| Porta | `CoachingReading.raceWindow(kind:startDate:) -> RaceWindow` (`planWeeks`, `byWeeks[{weeks,minDays,maxDays,earliestDate,latestDate}]`, `minDays`, `maxDays`, `earliestDate`, `latestDate`, `limited`, `supported`) | `OnboardingHostStateTests` (host: 10K de 2026-11-16 → 7…111 dias, [4,8,12,16]; o último dia matricula, 2027-03-08 e 2026-11-22 recusados pelo motor) |
| Resultado hoje | 10K, meia e 5K: 7 dias até `semanas×7−1`; maratona: `limited:false`, sem bordas (`minDays`/`maxDays`/datas nulos por duração, QRE P3-4); ULTRA e desconhecido: `supported:false`. A sondagem fica em cache por tipo e data de início | idem |

C escolhe `weeks` como a menor entrada de `byWeeks` cuja janela contém a data (D03) e não repete a regra de 7 dias nem a de 16 semanas.

## #114 A6 · Rascunho do relato

**Antes desta CCP o CoachingHost não guardava rascunho nenhum** (só a contagem de escritas em voo). Implementado:

| Ponto | Implementação | Prova |
|---|---|---|
| Guardar | `CoachingWriting.saveReportDraft(ReportDraft)` → `.success` só com o arquivo no disco; `drafts-<tag>.json`, escrita atômica, sob o lock do atleta, mesma proteção de arquivo do registro, fora do backup | `OnboardingHostStateTests.testReportDraftSurvivesTheClinicalRouteTheUrgentCaseAndARelaunch` |
| Recuperar | `CoachingReading.reportDrafts()` devolve o `payload` byte a byte (o host nunca lê, envia ou reinterpreta o conteúdo) | idem (byte a byte após relançar) |
| Sair pela navegação | ‹ não chama nada: o rascunho fica | idem |
| Caso urgente | Rascunho das respostas da rota com sinal urgente (dor no peito) guardado, saída, relançamento, recuperado; enviado depois → BLOCKED, `URGENT_CARE_ADVISED`. Com a pausa de pé, um novo rascunho continua sendo guardado e sobrevive a outro relançamento (guardar nunca é bloqueado por uma pausa) | idem |
| Quando descartar | Só quando o relato é mantido (`WriteOutcome.kept`), quando uma revisão sem relato (as respostas da rota) é respondida `ok`, ou quando a pessoa descarta. Réplica do motor: o relato com parada por sintoma é **mantido** já no primeiro envio (`kept` não vazio) e abre a rota (`warningSignScreen REQUIRED`) — os fatos da sessão não se perdem; o que pode ficar sem envio são as respostas da rota | idem |
| Sem perda silenciosa | 32 rascunhos no máximo: o 33º é recusado (LIMIT_EXCEEDED), nenhum outro é descartado; mesma chave substitui; payload > 64 KiB e chave inválida recusados; escrita que falha responde PERSISTENCE_FAILURE e o arquivo fica como estava; arquivo ilegível nunca é lido como "sem rascunhos" nem sobrescrito | `testDraftLimitsAndAnUnreadableFileLoseNothing` |
| Apagamento da conta | Apagado com a conta (`completeErasure`, inclusive temporários órfãos) | teste A6, passo 5 |
| Apagamento de fatos de saúde (SEC, #125) | `eraseHealthFacts` apaga **todos** os rascunhos: o conteúdo é opaco para o host, então não dá para separar os que têm respostas de saúde (sinais, triagem, condições). Ordem durável, como a da conta: (1) se há arquivo de rascunhos (verificado sob o lock do atleta; sem arquivo não há o que apagar), a marca `draftsErasurePending` vai ao disco na mesma escrita do sinal da triagem pós-apagamento — sem marca durável, nada é enviado; (2) o arquivo de rascunhos é removido; (3) a marca é liberada só depois que o arquivo sumiu; (4) o apagamento vai ao motor. Enquanto a marca vale, nenhum rascunho é lido nem escrito; o próximo acesso (ou o próximo processo) termina o apagamento antes de qualquer coisa. Sinais ilegíveis: nada é lido e nada é removido (falha fechada, sem apagar por engano). Os rascunhos saem mesmo que o motor recuse o apagamento (ato de apagar da pessoa; privacidade primeiro). Temporários órfãos `.drafts-*.tmp` também são removidos, e um apagamento pendente é concluído ao abrir o host (QRE P3-3); a leitura roda sob o lock do atleta (QRE P3-2) | `testEraseHealthFactsErasesEveryReportDraft`, `testARefusedErasureStillTakesTheDrafts` (motor responde NOT_FOUND, rascunhos removidos), `testAFailureBetweenTheErasureStepsNeverLeavesADraftReadable` (remoção falha depois da marca; morte do processo logo após a marca) |

## Contrato (aditivo)

- `OnboardingHostState.swift`: `RaceWindow`, `RaceWindowForWeeks`, `OnboardingRetention`, `ReportDraft`; requisitos novos em `CoachingReading`
  (`raceWindow`, `onboardingRetention`, `reportDrafts`) e `CoachingWriting` (`saveReportDraft`, `discardReportDraft`) com implementação padrão
  NOT_SUPPORTED, então o provedor de fixtures de C compila sem mudança e nunca inventa um valor (`testDefaultsAnswerNotSupported`).
- Fachada: `raceWindow`; host: função `raceWindow` em `facade/entry.mjs`, `HostOnboardingState.swift`, sinal novo em `HostSignals.swift`,
  arquivo lateral novo em `HostErasure.swift`, duas linhas em `Ports.onboard`.
- Fixtures: só a versão das projeções mudou (14 arquivos). Nenhuma fixture nova para C nesta CCP (as portas novas têm testes próprios).

## Entrega para C

- Hoje: `onboardingRetention()` não nulo → "Hoje · retido por segurança". **Até a decisão do Founder sobre a saída D24 (#125):** C não
  promete a saída "Declarar" para quem não tem registro e **nunca** sugere apagar a conta como forma de sair da retenção.
- Onboarding: `CLINICAL_RETENTION` nunca aparece como falha genérica: é o estado retido.
- Data da prova: `raceWindow` alimenta a roda e o erro de 04; `weeks` vem de `byWeeks`.
- Relato (A6 opção B): guardar o rascunho antes de enviar e a cada mudança; ‹ sai sem perguntar; descartar só pelas regras acima.
- **Rascunho da rota não enviado = ainda não há pausa** (o motor só decide quando recebe as respostas). Por isso C mantém a orientação urgente
  estática em toda tela de sinais (843:1923), mesmo antes do envio, e mostra em Hoje um aviso para retomar um relato não enviado.
- **Retenção no app (QRE P1-1, front C):** `CLINICAL_RETENTION` (e `ONBOARDING_UNCONFIRMED`) leva ao desfecho clínico ("Hoje · retido"),
  nunca a "Tentar de novo"; ao abrir o app, C lê `onboardingRetention()` e mostra "Hoje · retido" em vez do formulário; um teste de UI cobre.
- **Depois de `eraseHealthFacts`:** C descarta também o rascunho que tiver em memória (o host já apagou os do disco).
- **C nunca classifica urgência:** o nível (`URGENT_CARE_ADVISED` / `PROFESSIONAL_ASSESSMENT`) vem só da resposta do motor (`plan.hold.guidance`).

## Revisão SSCTR (PR #137 @ d83b5cb2): APPROVE_WITH_CONDITIONS

A saída da D24 virou Founder Decision no #125: nenhuma saída é construída aqui. Condições aplicadas: comentário de `raceWindow` (5K é limitado),
teste da janela para todos os tipos contra a matrícula real (5K, 10K, meia, maratona, ULTRA, desconhecido), teste A6 com plano e nível da pausa
inalterados depois de cada `saveReportDraft` e do relançamento, e sem pausa antes do envio; entrega para C acima.

## Evidência

`coachingpresentation-swift-test.txt`, `coachinghost-swift-test.txt` (linhas `CHRESULT ccp-onb-2-*`), `swift-packages.txt`,
`repmileui-unit-sim.txt`, `gates.txt`.

## Revisão QRE (PR #137 @ 29f81846): READY_WITH_CONDITIONS

Aplicado: P2-1 (marca durável do onboarding em voo, acima), P3-1 (recusa por retenção dentro do lock do atleta, logo antes do envio), P3-2
(leitura dos rascunhos sob o lock), P3-3 (temporários `.drafts-*.tmp` e conclusão ao abrir; entrega para C), P3-4 (janelas sem limite sem
bordas; cache), P3-5 (apagamento recusado pelo motor com rascunhos), P3-6 (resíduos abaixo). `Ports.swift` em 348 linhas (≤ 350).

**Re-verificação QRE (@ 1074a069, P2):** a marca de onboarding em voo agora é tudo ou nada (`SignalStore.updateOrDiscard`): se não chega ao
disco, sai da memória também e nunca é reaplicada depois (antes, `flush` a regravava sem que nada tivesse sido enviado, e a pessoa ficava
retida como ONBOARDING_UNCONFIRMED para sempre). A escrita da retenção que termina em PERSISTENCE_FAILURE continua reaplicável. Teste (a)
estendido: com as escritas de volta, nenhuma retenção e um cadastro novo matricula (falha no código anterior: verificado). Também: o
temporário órfão `.drafts-<tag>.json.1.X.tmp` é apagado no apagamento e ao abrir (conferido antes de qualquer leitura); a conclusão ao abrir
roda sob o lock dos rascunhos; o teste do cache conta as sondagens (uma por chave) e exige objeto igual e distinto.

**Resíduos registrados:** (0) **Retenção após queda numa resposta que não matricula (para decisão Founder/SSCTR):** se o processo morre entre
a resposta do motor e a limpeza da marca numa resposta ASK, OUTSIDE_V1_SCOPE ou INVALID_INPUT, a marca fica sem registro e a pessoa é retida
como ONBOARDING_UNCONFIRMED (falha fechada; o host não sabe qual foi a resposta). Só o apagamento da conta libera. Raro (janela de uma
escrita), mas bloqueia o cadastro; decidir se a saída da D24 também cobre esse caso. (1) reinstalar o app apaga o contêiner e, com ele, a retenção D24 e os rascunhos (o registro do motor também não
existe para quem não se matriculou); a retenção por conta depende do backend (#28). (2) A contagem do guard (35 caminhos SHARED) inclui os
caminhos do PR #121, em que este PR está empilhado.
