# #102 · Plano, treino planejado e adaptações fiéis ao Figma — SPEC (fase A)

**Fonte:** arquivo `90oyvXHxxBQAvr1netov7S`, versão aprovada "V1 alinhamento funcional · 26 nov", páginas 30 (`551:7`), 31 (`551:8`) e
72 (`551:15`). Leitura só pelo MCP (`create_session`, `get_metadata`, `get_design_context` em `805:2`, `843:1631`, `843:1696`, `843:1751`,
`509:115`; `get_screenshot` dos demais). Nada escrito no Figma. **Autoridades:** `specs/v1/PRODUCT_SCOPE.md` "Três autoridades",
`docs/engineering/QUALITY_GATES.md` §2b, matriz `specs/v1/FIGMA_MATRIX.md` (linhas das páginas 30, 31, 72) e
`audits/v1-engineering-orchestration-2026-11-26/results/figma-matrix/fixes.md` (ordem #102).
**Base:** frente C @ `7932c133` (light mode do #94 incluído). **Fora daqui:** `805:410`, `805:492` e os banners de Hoje são do #99.

Caminhos SwiftUI relativos a `ios/Packages/RepMileUI/Sources/RepMileUI/`. "Fidelidade" aqui é estrutura, copy, componentes, estados e
navegação; a conferência visual é do `visual-ux-reviewer` (nenhuma linha vira `MATCH` por este documento).

**Status da correção:** `FEITO` (implementado neste incremento, com frame aprovado e dado de contrato) · `FD` (Founder Decision necessária:
frame pede dado que o contrato não dá, ou falta frame para um estado necessário; nada desenhado no lugar) · `PRÓXIMO` (frame e contrato
existem, a correção fica para um incremento seguinte do #102 por tamanho) · `OCULTO` (`[FUTURO]`: componente completo e oculto, ainda não
existe) · `#99` (fora deste escopo).

## 1. Página 30 · Plano

| Nó (motion) | Estado / variante | SwiftUI | Contratos | Divergências (estrutura · copy · componentes · estados · navegação) | Correção | Status |
|---|---|---|---|---|---|---|
| `509:115` (`633:4034`) | Semana 3, hoje | `Features/Plan/PlanScreen.swift`, `PlanWeekView.swift`, `PlanDayRow.swift`, `PlanWeekSummary.swift` | `plan(week:)` (`today`, `weekIndex`, `week.sessions`), `allWeeks()`, `weekPlan()`, `loggedEntries()`, `presentation().runSession(for:)` | Faltavam: "hoje soma N min" sob a corrida; "N de M min" da força; marca do dia (corrida acima, força abaixo, `509:192`); "Próxima" (etiqueta `509:293`) na próxima sessão; turno à direita ("manhã"); linha da força com o 1º exercício ("agachamento 4 × 5 a 92,5 kg"); faixa "9 a 15 de novembro" (app: "9 nov a 15 nov"); segmentos 31 pt com 4 pt de respiro; setas 16 pt. Selo "Chave" sem campo no contrato. "feita às 7h00" pede hora local do plano. Frase das fases "O volume sobe até a semana 6…" é narrativa. | Leitura da corrida/força, marca do dia, "Próxima", turno, linha da força pelo exercício e carga KNOWN (nunca número sugerido, GAP-10), faixa da semana, segmentos e setas como o frame. | `FEITO`; "Chave" e "feita às" → FD-1, FD-2; frase das fases → FD-7 |
| `592:109` (`633:4763`) | Semana com imprevistos | idem | `loggedEntries()` (`completed`, `unplanned`, `minutes`, `measuredKm`/`declaredKm`, `rpe`) | Só feito/não feito/previsto. Faltavam: "Não feita · conta zero e não é reposta"; "Sem registro · você fez este treino?"; corrida feita "45:10 · 7,02 km · esforço 3"; avulsa "Corrida livre · 25:12 · 3,9 km · avulsa, fora do plano". Sem frame/campo: "Parcial" (3 de 5 exercícios), "Movido para domingo", "veio de sábado", cartão "O longão ficou para hoje", botão "Registrar", "2 de 6 feitas · 1 parcial". | Estados feito / não feita (linha do atleta, `completed == false`) / sem registro (dia passado sem linha, nunca lido como "não feito") / avulsa; detalhe da corrida feita. | `FEITO` (4 estados); parcial, movido, "Registrar" → FD-3, FD-4, FD-5 |
| `592:480` (`633:5520`) | Próxima semana, provisória | idem + `DesignSystem/NoticeCard.swift` | `plan.weekIndex`, `allWeeks()`, `weekPlan()` | Faltavam: "Voltar para esta semana"; aviso "Semana provisória · Ela se confirma na virada, seg 16 · Até lá pode mudar pelo que você registrar nesta semana."; anel "7 sessões previstas"; "206 min previstos · 4 sessões"; "109 min previstos · 3 treinos"; "Tempo de treino previsto 5h15". Segunda frase do aviso ("Na fase específica… limiar 4 × 5") é narrativa; "limiar 4 × 5" idem. | Aviso, pílula de volta, leitura "previstos" e anel previsto para semanas depois da atual (`index > plan.weekIndex`). | `FEITO`; narrativa → FD-7 |
| `592:820` (`633:6204`) | Semana passada, fechada e completa | idem | `history()` (decisões), `loggedEntries()` | Faltavam: "Voltar para esta semana"; "4 de 4 sessões" sob a corrida; rodapé "Semana fechada: os registros ficam no Histórico e não mudam mais por aqui." Cartão "Revisão da semana 2 · Plano mantido · As sete sessões…" pede a revisão semanal por código de motivo. | Pílula, "N de M sessões", rodapé da semana fechada. | `FEITO`; cartão da revisão → FD-7 |
| `592:1176` (`633:6956`) | Semana passada com treino não feito | idem | idem | Mesmas linhas da 592:820 com "Não feita". | Coberto pelos estados acima. | `FEITO` |
| `592:1534` (`633:7698`) | Primeira semana (vista na segunda) | idem | idem | Estrutura igual à semana atual; "Próxima" na primeira sessão. | Coberto. | `FEITO` |
| `592:1873` (`633:8368`) | Semana da prova | idem | `presentation().readings.runCalibration` (confiança), sessões RACE | Cartão "Faixas de ritmo · Confiança baixa…", linha "Prova de 10 km · Largada às 7h · meta 44:30 · janela de 75 min", rodapé "A prova não entra na soma…". Meta (K2) e largada não estão no contrato. | — | `PRÓXIMO` (cartão de confiança e rodapé); meta/largada → FD-6 |
| `596:1403` (`639:4707`) | Mês, novembro em curso | `Features/Plan/PlanMonth.swift`, `PlanMonthModel.swift` | `allWeeks()`, `weekPlan()`, `loggedEntries()` | App: todas as semanas numa grade, sem mês, sem cabeçalho de dias, sem legenda. Frame: "Novembro", "Semanas 1 a 6 · Construção e Específico", setas, "S T Q Q S S D", mês segunda a domingo com dias vizinhos, marcas (corrida acima, força abaixo; cheio feito, contorno previsto), legenda Corrida/Força/Feito/Previsto/Prova. Nota "Semanas 4 a 6 são provisórias…" (narrativa). | Mês de calendário navegável, título, linha de semanas e fases, dias da semana, marcas, legenda. | `FEITO`; nota → FD-7 |
| `596:1812` (`639:5371`) | Mês, dezembro navegado | idem | idem | Faltavam navegação entre meses e "Voltar para novembro"; marca da prova (cor de marco). Cartão "Rumo à prova · Faltam 38 dias · As três últimas semanas…" (corpo narrativo); nota "Domingo 20: prova de 10 km, largada às 7h…" (largada fora do contrato). | Navegação limitada aos meses do plano, pílula de volta, marca da prova. | `FEITO`; cartão e nota → FD-6, FD-7 |
| `596:2125` (`631:3675`) | Fases, plano inteiro | `Features/Plan/PlanPhases.swift` | `weekPlan()` | Cabeçalho "Prova de 10 km · dom 20 dez", "8 semanas, 4 fases. Você está na terceira semana", lista por fase com semanas, descrições de fase e "provisória". Datas do gráfico "26 de out" (app) × "26 out". | Datas do gráfico como o frame. | Datas `FEITO`; lista por fase e cabeçalho `PRÓXIMO`; descrições de fase → FD-7 |
| `593:689` (`632:5400`) | Mover · arrastando | `PlanDayRow.swift` (toque longo) → `Plan/UnavailableDaySheet.swift` | `submit(ReviewRequest.unavailableDays)`, `accept`, `decline` | Arraste com destino escolhido × GAP-09 (o motor propõe). | — | FD (K25, já na fila da matriz) |
| `597:1909` (`632:6174`) | Mover · o que muda | `UnavailableDaySheet.swift` | `presentation().pending` | Diff de força não exposto (GAP-08). | — | FD (K26) |
| `597:2228` (`632:6559`) | Mudar a agenda · o que mudou | — | — | Tela ausente; sem revisão de agenda no contrato. | — | FD (K28) |
| `597:2556` (`632:6938`) | Dia indisponível, escolher | `UnavailableDaySheet.swift` | `ReviewRequest.unavailableDays` | O app parte de um treino; o frame parte de escolher o dia. | — | `PRÓXIMO` (contrato aceita datas) |
| `597:1542` (`632:7293`) | Proposta aguardando | `UnavailableDaySheet.swift` | `presentation().pending`, `EligibilityScreen` | Triagem dentro da folha sem frame (K27); "O que muda" com força (GAP-08); "Corrida na semana 199 → 154 min". | — | FD (K27, K26) |
| `593:1025` (`632:7478`) | Semana com proposta pendente | `PlanWeekView.swift` | `PlanView.pending`, `decision(id:)` | Cartão "Proposta do treinador · aguardando você · Trazer o longão para hoje à noite? · Ver proposta · Agora não" e "proposta: …" nas linhas. Título e linhas são narrativa do diff. | — | FD-8 |
| `593:1385` (`632:8267`) | Proposta aceita | `UnavailableDaySheet.swift` | `accept(decisionId:)` | Cartão "Sua mudança · aceita às 9h43 · Longão hoje à noite…" na semana (narrativa + hora). | — | FD-8 |
| `593:1729` (`632:9040`) | Proposta recusada | — | `decline(decisionId:)` (existe, não usado) | Recusar não existe ("Decidir depois" só fecha). Cartão "Proposta recusada às 9h43 · O plano em vigor continua · …". | — | `PRÓXIMO` (contrato existe; a folha 597:1542 precisa de K27 antes) |
| `597:1642` (`632:9817`) | Oferta do treinador | — | `ReviewRequest.missedSession` | Tela ausente; texto narrativo do motor. | — | FD-8 |
| `597:2854`, `597:1722` (`632:9973`, `632:10356`) | Trocar dias | — | — | Sem revisão de agenda (K28). | — | FD (K28) |
| `597:1836` (`632:10570`) | Proposta substituída | — | — | Ausente. | — | `PRÓXIMO` |
| `598:2040` (`632:12032`) | Mudanças no plano · registro | — | `history()`, `decision(id:)` | Ausente; motivos por código (K14). | — | FD (K14) |
| `598:2161` (`632:12208`) | Ajustes do plano | — | `ReviewRequest.preferences` | Ausente. | — | `PRÓXIMO` (#105 tem treinador/preferências) |
| `593:2077` (`632:12367`) | Versão salva, sem conexão | — | — | Ausente; sem estado de conexão no contrato local. | — | FD-9 |
| `598:2290` (`632:13150`) | Carregando | `States/StateScreen.swift` (`LoadingSkeleton`) | `RootRoute` | Esqueleto da raiz × estado dentro da aba. | — | `PRÓXIMO` (mudar a raiz afeta Hoje/#99) |
| `598:2384` (`632:13385`) | Plano sendo gerado | — | — | Ausente na aba. | — | `PRÓXIMO` |
| `598:2467` (`632:13573`) | Sem plano | `StateScreen.swift` `.onboarding` | `RootRoute` | Tela cheia × estado na aba. | — | `PRÓXIMO` (raiz compartilhada com #99/#101) |
| `598:2533` (`632:13666`) | Plano indisponível (integridade) | `StateScreen.swift` | `RootRoute` | Tela cheia × estado na aba. | — | `PRÓXIMO` |
| `598:2601` (`632:13764`) | O treinador precisa de uma resposta | — | `PlanView.question` (`missingInputs`) | A pergunta e as opções do ASK não estão no contrato (K16). | — | FD (K16) |
| `598:2705` (`632:13899`) | Treino pausado por segurança | `Features/Plan/PlanPaused.swift` | `PlanView.hold` (`guidance.level`), `sports` | App: semana normal só sem contagens. Frame: pista vazia "Sem prescrição · corrida e força retidas", "Treino pausado por segurança", mensagem, "Como voltar · Uma modalidade de cada vez", cartão por modalidade com "Declarar prontidão para correr/força", rodapé. "hoje, às 8h10" pede hora local do plano. | Estado inteiro como o frame; nível URGENT_CARE_ADVISED mostrado como tal (#73); botões abrem a declaração de prontidão (nada pré-respondido). | `FEITO`; hora → FD-2; prontidão por modalidade → nota N-1 |
| `593:2431`, `593:2702` (`631:4274`, `631:4743`) | Outros perfis | `PlanWeekView.swift` | idem | Mesmo componente. | Coberto pelos estados da semana. | `FEITO` (estrutura) |
| `593:2974` (`631:5213`) | Plano só de força | idem | — | Depende de K1 (modalidades). | — | FD (K1) |

## 2. Página 31 · Treino planejado

| Nó (motion) | Estado / variante | SwiftUI | Contratos | Divergências | Correção | Status |
|---|---|---|---|---|---|---|
| `510:202`, `643:45`, `643:317`, `643:588`, `643:888`, `643:1155`, `643:1391` | Corrida (limiar, leve 2º do dia, longão, toque, soltura, caminhada e trote, só esforço) | `Features/Session/SessionDetailView.swift`, `SessionRunDetail.swift` | `presentation().runSession(for:)`, `prescription`, `startability` | Grade, gráfico, etapas e ritmo ✓. Ausentes: selo "Treino-chave", "Dia duplo · 2º", título "3 × 5 min", "Por que este treino" / "Como fazer" (K14), "Coordenação com a força" (sem campo), "Ver o dia / Mover de dia" como seção, navegação "< Plano/Hoje" com compartilhar e mais. | — | "Dia duplo · nº" e título `PRÓXIMO`; o resto FD (K14, FD-1) |
| `644:247`, `644:545`, `644:843`, `644:1095`, `644:1351` | Força | `SessionStrengthDetail.swift` | `prescription.exercises`, `loggedEntries()` | Ausentes: gráfico de séries (principal/acessório), "Séries por grupo · estimativa", "Carga e progressão", "Sessão e equipamentos", convenções por exercício. | — | `PRÓXIMO` (`exercises.role`, `equipment`, `strengthExposure` existem) |
| `645:1683`, `645:667` | Trocar exercício e proposta | — | `ReviewRequest.exerciseSubstitution` | Ausente; alternativas não expostas. | — | FD-10 |
| `645:475` | Dia duplo · ordem do dia | — | — | "Por que nessa ordem?" pede motivo (K14). | — | FD (K14) |
| `644:1531` | Já feito → resumo | `SessionDetailView.swift` | `loggedEntries()` | Leva ao resumo do treino (página 50, #103). | — | `#103` |
| `644:1798` | Parcial (3 de 5) | — | — | Sem campo de parcial. | — | FD-3 |
| `645:807` (`652:5503`) | Não feito | `SessionDetailView.swift`, `DesignSystem/NoticeCard.swift` | `loggedEntries()` (`completed == false`) | Não mostrava o estado. Frame: etiqueta "Não feito"; aviso "NÃO FEITO · Conta zero e não é reposto · Nada mais muda nesta semana. Se você fez e o registro não chegou, corrija por aqui."; sem "Começar". | Etiqueta, aviso sob a grade, sem início nem "Não posso neste dia". | `FEITO` |
| `645:1123` (`652:6191`) | Movido | — | — | Sem campo de origem do treino movido. | — | FD-4 |
| `645:749` (`647:11885`) | Sem prescrição por segurança | `SessionDetailView.swift`, `Session/SessionStates.swift` | `PlanView.hold`, `startability` | App: banner genérico. Frame: etiquetas "<treino>" + "Sem prescrição", título "Retido", cadeado em círculo, "Sem prescrição por segurança", mensagem, "Declarar prontidão para correr", rodapé "Uma modalidade pode voltar…". | Estado como o frame; URGENT_CARE_ADVISED continua com o banner urgente (#73, layout do #99). | `FEITO` |
| `645:1407` (`652:6750`) | Provisória, precisa de resposta | `SessionDetailView.swift` | `PlannedSession.projected`, `startability` (.projected) | App: só a razão sob o botão. Frame: etiqueta "Provisória" e aviso "PROVISÓRIA · O treinador precisa de uma resposta · Até você responder, esta sessão fica provisória e não pode ser iniciada." A pergunta em si é K16. | Etiqueta e aviso. | `FEITO`; pergunta → FD (K16) |

## 3. Página 72 · Adaptações e recuperação

| Nó (motion) | Estado / variante | SwiftUI | Contratos | Divergências | Correção | Status |
|---|---|---|---|---|---|---|
| `805:2` (`844:6634`) | Algo mudou? · entrada | `Features/Adapt/ActionSheets.swift` (`ChangesSheet`) | — (abre fluxos) | App: folha média "Algo mudou na sua semana?", "Não estou 100%" e linha morta "Não posso em um dia". Frame: tela cheia com fechar e data ("Qui, 12 nov"), arte "a semana até agora", "Algo mudou?" + "Conte o que houve…", cartão com 5 entradas (Não estou 100% · Dor ou lesão · Não posso treinar num dia · Mudar meus dias de treino · Vou parar por um tempo) e "O app não avalia sintomas e não faz diagnóstico." | Tela cheia, navegação com data, título, corpo, cartão de entradas com ícone/título/detalhe/chevron, rodapé. Só entram as entradas que têm fluxo ("Não estou 100%"; sob bloqueio, a prontidão). A linha morta saiu. | `FEITO` (estrutura e copy); 4 entradas → FD-11; arte → FD-12 |
| `843:1631` (`844:6880`) | O que está acontecendo? | `Adapt/Presentation/Views/NotFeeling100Flow.swift`, `NotFeeling100ViewModel.swift` | `warningSignSet(condition:)` | App: lista de toques imediatos com copy antiga. Frame: cartões de escolha com título e descrição, marcação, "Continuar"; ordem Cansaço/Indisposição/Doença/Desconforto/Descansar; rodapé; atalho "Dor que muda seu jeito de se mexer? · Ir para Dor ou lesão"; subtítulo "…perguntas de segurança, uma por uma." | Cartões com descrição, nada marcado no início, "Continuar" lê o conjunto da condição marcada, ordem e copy do frame, rodapé. | `FEITO`; atalho → FD (K33); subtítulo → FD-13 |
| `843:1696` (`851:19589`) | Sinais um por tela | `NotFeeling100Flow.swift`, `SafetyComponents.swift` | `warningSignSet`, `submit(.notFeeling100)` | Lista Sim/Não × um sinal por tela com "Voltar ao sinal anterior" e "Se for urgente, não espere". | Rótulos dos sinais com a copy do frame (abaixo). Estrutura um-por-tela não feita: muda quando um sinal urgente pode ser enviado (hoje: na hora) e onde fica a triagem (#72, K27). | FD-13 |
| `843:1751` (`844:7091`) | Conferir as 13 respostas | idem | idem | "Confira as respostas" com micro "13 de 13 respondidos · data · hora", lista, "Ver o resultado", "Toque numa linha para mudar a resposta". Triagem e intenção (sem frame) continuam. | Copy dos 6 rótulos de sinais alterados. | Rótulos `FEITO`; tela → FD-13 |
| `805:354` (`844:7230`) | Nenhum sinal, plano mantido | `NotFeeling100Flow.swift` | `BoundaryAnswer.status = KEEP` | App: banner curto. Frame: micro "13 de 13 respondidos · nenhum sinal", "Seu plano segue como está", corpo, cartão "Não é uma avaliação de saúde", "O que você pode fazer hoje" (Pular / Encurtar ou parar / Declarar uma pausa), "Seguir com o plano". | Tudo menos a lista "O que você pode fazer hoje" (os três fluxos não existem). Micro só quando todo sinal perguntado foi "não". | `FEITO`; lista → FD-14 |
| `805:410`, `805:492` | Algum sinal / urgente | `TodayView`, `UrgentCareBanner.swift` | `hold.guidance` | — | — | `#99` |
| `805:2090` (`844:7675`) | Dor ou lesão · informar | — | `WellbeingDeclaration.region`/`sports` | Ausente. | — | FD (K33) |
| `843:1856`, `843:1923`, `843:1980` | Prontidão em 3 passos | `ReadinessFlow.swift`, `ReadinessViewModel.swift` | `warningSignSet(READINESS)`, `submit(.readiness)` | Folha única × passo 1 por modalidade, passo 2 sinais um por tela, passo 3 conferir com "Como recomeçar (Padrão / Com mais cautela)". | — | Passos 1 e 3 `PRÓXIMO`; passo 2 → FD-13 |
| `843:2115` (`844:8154`) | Declaração enviada, corrida volta, força retida | `TodayView` `StateBanner` | `PlanView.sports` (estado por modalidade) | Genérico × resultado por modalidade com dias e "Volta em 2 passos" (motivos por código, K14). | — | `PRÓXIMO` (estado por modalidade existe); textos de retorno → FD (K14) |
| `805:2526` (`844:8386`) | Força com restrição, falta resposta | `ReadinessFlow.swift` | `SportState.restricted`, ASK | Pergunta de restrição (K16). | — | FD (K16) |
| `805:2595` (`844:8508`) | Cadastro refeito, plano novo pausado | — | `restart` | Sem refazer cadastro. | — | `PRÓXIMO` (#101) |
| `805:2648` (`844:8589`) | Avulso salvo, plano segue pausado | `StrengthLogView`, `RunReportView` | `WriteOutcome.kept` | Sem a tela de resultado. | — | `PRÓXIMO` (#103) |
| `805:2723` (`844:8707`) | Outro aparelho · [FUTURO] | — | — | Componente completo e oculto não existe. | Componente oculto (`Availability.unsupported`). | `OCULTO` (pendente) |
| `806:708`, `806:869` | Viagem, prova antecipada | — | — | Sem contrato de edição (K28). | — | FD (K28) |
| `806:981`, `844:1825`, `806:1245` | Pausa: declarar, 14 dias, 10 dias | — | `ReviewRequest.reportBreak` | Ausente; texto de retorno por código. | — | `PRÓXIMO` (contrato existe; precisa de SSCTR para a copy de retorno) |
| `844:1913` | Revisão da semana 2 | — | `history()` | Ausente (K14). | — | FD (K14) |
| `806:3059` | Progressão pela regra | — | `loggedEntries()` | "Por que subiu" (K14). | — | FD (K14) |
| `806:3137` | Sessão parcial | `TodayView` | — | Sem campo de parcial. | — | FD-3 |
| `806:3176` | Sem registro, o que aconteceu? | — | `ReviewRequest.missedSession` | Ausente. | — | `PRÓXIMO` |
| `806:3345` | Sinais do relógio · sem relógio | — | — | Ausente (válido na V1, sem dados de relógio). | — | `PRÓXIMO` |
| `806:3252`, `806:3406`, `806:3483`, `806:3567` | Sinais do relógio · [FUTURO] | — | — | Componentes completos e ocultos não existem. | Componentes ocultos. | `OCULTO` (pendente) |

**Copy dos sinais (843:1751 / 843:1980).** `palpitationsAtRest` "Coração disparado em repouso"; `injuryFromFallOrImpact` "Lesão por queda ou
pancada"; `gettingWorse` "Está piorando"; `bodyWideAches` "Dor no corpo todo"; `vomitingDiarrhoeaNauseaOrAbdominalPain` "Vômito, diarreia,
enjoo ou dor na barriga"; `severeNoseOrThroat` "Nariz ou garganta muito atacados". Os 4 sinais de exercício do conjunto READINESS não
aparecem no frame de 15 e ficam com a copy anterior.

## 4. Founder Decision necessária

| # | Nó | Lacuna (frame × contrato) | Opções |
|---|---|---|---|
| FD-1 | `509:115` "Chave", 31 "Treino-chave" | Nenhum campo marca sessão-chave; derivar de `role` (QUALITY/LONG) seria regra esportiva em Swift. | A: campo do motor (`key`) via CCP · B: ocultar o selo na V1 · C: mapear por `role` com aprovação SSCTR |
| ~~FD-2~~ | `509:115` "feita às", `598:2705` "hoje, às 8h10" | **Retirada (QRE #131 P3-2):** o #99 já mostra `hold.since` na hora do aparelho; o Plano faz o mesmo ("hoje, às 08:10" quando a retenção é de hoje no aparelho; senão a frase sem hora). "feita às" segue fora (não há hora do relato nas linhas). | — |
| FD-3 | `592:109` "Parcial", `644:1798`, `806:3137` | `LoggedEntry` não tem parcial; deduzir de minutos/exercícios seria regra. | A: campo do motor · B: mostrar como feito com os minutos · C: ocultar |
| FD-4 | `592:109` "Movido…/veio de sábado", `645:1123` | Sem origem da sessão movida no contrato. | A: campo `movedFrom` · B: omitir |
| FD-5 | `592:109` "Registrar" (sem registro) | Não há fluxo de registrar corrida feita (só força, datada de hoje); registrar um dia passado pede data da ocorrência. | A: usar o fluxo do "+" de #99 quando existir · B: ocultar até lá (feito agora) |
| FD-6 | `592:1873`, `596:1812` meta "44:30", largada "7h" | Meta de tempo (K2) e hora da largada não estão em `GoalEvent`. | A: campos no intake · B: omitir |
| FD-7 | narrativas: fases (`509:115`, `596:2125`), aviso provisório (`592:480`), revisão semanal (`592:820`), notas do mês (`596:1403`, `596:1812`) | Frases que explicam o plano precisam de motivo por código e copy revisada (K14). | A: códigos de motivo + copy · B: omitir (feito agora) |
| FD-8 | `593:1025`, `593:1385`, `597:1642` | O cartão da proposta e as linhas "proposta: …" descrevem o diff; o diff de força não é exposto (GAP-08) e o título é narrativa. | A: diff completo no contrato · B: cartão genérico "Uma mudança aguarda você" |
| FD-9 | `593:2077` | Não há estado "sem conexão / versão salva" no contrato local. | A: definir com a frente A · B: não mostrar |
| FD-10 | `645:1683`, `645:667` | Alternativas de troca de exercício não expostas. | A: catálogo do motor · B: ocultar |
| FD-11 | `805:2` entradas Dor ou lesão, Não posso treinar num dia, Mudar meus dias, Vou parar por um tempo | Dor ou lesão: rota não definida (K33). Não posso treinar: o frame parte de escolher o dia (`597:2556`, não implementado). Mudar meus dias: sem contrato (K28). Pausa: `reportBreak` existe, fluxo `806:981` não implementado. Mostrar entradas que não levam a lugar nenhum esconderia a incapacidade. | A: mostrar só as entradas com fluxo (feito agora) · B: mostrar todas, as sem fluxo marcadas indisponíveis (copy a definir) · C: aguardar os fluxos |
| FD-12 | `805:3`/`805:25` arte "a semana até agora" | A arte é a faixa da semana de Hoje (#99), ainda em revisão lá. | A: reutilizar o componente do #99 quando aprovado · B: sem arte |
| FD-13 | `843:1631` subtítulo, `843:1696`, `843:1751`, `843:1923` | Um sinal por tela não tem frame para: (1) um "Sim" a sinal urgente (hoje o envio sai na hora; na sequência esperaria os demais sinais e a triagem); (2) a triagem de elegibilidade obrigatória (#72, K27); (3) a intenção. Decisão de segurança (QRE/SSCTR) e de produto. | A: sequência com envio imediato ao "Sim" urgente · B: sequência completa, depois a triagem · C: manter a lista (feito agora) |
| FD-14 | `805:354` "O que você pode fazer hoje" | Pular, Encurtar/parar e Declarar pausa não têm fluxo aqui. | A: ligar quando os fluxos existirem · B: omitir (feito agora) |

Conflitos já na fila da matriz e confirmados aqui: K1, K14, K16, K25, K26, K27, K28, K33.

## 5. Notas

- N-1 · `598:2705` e `645:749` pedem "Declarar prontidão para correr" e "para força" separados. O contrato tem uma só declaração com as duas
  modalidades (`ReadinessDeclaration`); os dois botões abrem a mesma folha, sem nada respondido. O passo 1 de `843:1856` (por modalidade) é
  `PRÓXIMO`.
- N-2 · "Semana provisória" e "Semana fechada" vêm só da posição da semana contra `plan.weekIndex` (a semana seguinte é decidida na virada,
  `lastDecision.action = GATED_NEXT_STEP`); nenhuma contagem é deduzida disso. `weekPlan.timing` não foi usado: na captura ele está
  defasado (todas AHEAD).
- N-3 · Avulsa de força usa o rótulo do Histórico ("Força avulsa"): o frame só mostra a corrida ("Corrida livre").
- N-4 · Rótulos de acessibilidade das setas do mês ("Mês anterior", "Próximo mês") não têm texto no Figma (só ícones).
- N-5 · EN e ES das chaves novas e das 8 chaves cujo PT mudou estão marcados PENDING_TRANSLATION em `Copy/copy.psv` (bloco "#102").

## 6. Revisão visual do Plano (`-route plan`, NOT_READY em texto grande) e correções

A revisão capturou a frente C sem este incremento. Itens e o que mudou (referência `509:115`; o Figma não tem frame de texto grande para o
Plano: a página 83 só tem `889:489` Hoje e `889:1157` Onboarding, "corpo +30%", e está "A aprovar"):

| Item | Correção |
|---|---|
| P1 · segmentos truncados ("Se…", "Fa…") em accessibility-large e XXXL | Rótulos nunca truncam (`lineLimit(1)`, tamanho próprio). Quando título e segmentos não cabem numa linha, os segmentos descem para baixo do título (`ViewThatFits`); mesmos componentes, sem layout novo. Acima de XXXL (tamanhos de acessibilidade) três segmentos não cabem em 353 pt em nenhum arranjo: o controle cresce até XXXL e, daí em diante, mostra o visualizador de conteúdo grande ao tocar e segurar, como a tab bar já faz (`TabBar.swift`). |
| P1 · centro do anel ("1 de 6 sessões") sobre os blocos da força | O texto do centro fica preso à raia interna (100 × 58 pt) e reduz a escala ali dentro; o anel é um gráfico de tamanho fixo. Quando a leitura não cabe ao lado do anel, ela desce para baixo dele. O mesmo vale para o anel vazio da pausa (`598:2705`). |
| P1 · dia da semana cortado ("SE", "QU / A") e número cortado | A coluna da data tem 36 pt no tamanho padrão e cresce com o texto; o número de hoje fica numa pílula de 30 pt de altura mínima. No mês, o número reduz a escala dentro do círculo (7 colunas fixas). |
| P2 · marca do dia (10 × 46) ausente | Já entrava neste incremento (`DayMark`, `509:192`). |
| P3 · faixa "9 a 15 de novembro" | Já entrava (`Fmt.weekRange`; mês diferente: "26 out a 1 nov"). |
| P3 · sem "Luz · neutra" no Plano | `NeutralGlow` (`509:116`, 620 × 460 a partir de (-113, -270), `luz/neutra`), como Hoje desenha a sua. |
| P3 · data curta "QUI, 12 NOV" | `Fmt.weekdayAndDate` agora é "Qui, 12 nov" (sem "de" nem ponto); em micro fica "QUI, 12 NOV". Usado também em Hoje (prova), Histórico e Progresso. |

FD-15 · **Texto grande no Plano sem frame.** O refluxo acima (segmentos sob o título, leitura sob o anel, coluna da data mais larga,
números que reduzem a escala dentro dos gráficos fixos) evita cortes sem desenhar tela nova. Se o fundador preferir outro comportamento
(por exemplo, um frame "Texto grande / Plano" na página 83), ele precisa ser desenhado e aprovado.

## 7. Revisão QRE do PR #131 (READY_WITH_CONDITIONS) e o que mudou

- Merge da frente C (`-route` do #98, retenção e Hoje do #99, ícone do #127): conflitos em `PlanScreen`, `RepMileShell`, `L.swift` e no
  `project.pbxproj` resolvidos como pedido. `Fmt.weekdayAndDate` ("Qui, 12 nov") vale para Hoje (prova), Histórico e Progresso;
  `Fmt.instant` (#99) continua igual.
- P2-6: `openReadiness` (Plano) e `onReadiness` (sessão) são obrigatórios.
- P2-1: a pausa lista só o que o motor retém (`HoldPanel.heldSports`: BLOCKED ou HELD). As frases da retenção no Plano e na sessão
  seguem o texto próprio dos frames, diferente do `hold.*` do #99: `598:2705` (corpo "Você informou um sinal de alerta hoje, às 8h10.
  Procure avaliação de um profissional de saúde antes de voltar a treinar.", linhas "Corrida · retida, sem prescrição") e `645:749`
  (`645:802` "…; nenhuma sessão é prescrita por enquanto."). Por isso `plan.paused.*` e `session.held.*` ficam.
- P2-2: EN e ES de todas as chaves do #102 e das 8 chaves cujo PT mudou estão `PENDING_TRANSLATION` (convenção do #99: a coluna, com
  fallback para o PT-BR e a lista em `Copy/PENDING_TRANSLATION.txt`). Nenhum EN/ES escrito aqui vai como revisado.
- P2-3: sessão SKIPPED ou não executável nunca é "Próxima" nem "Sem registro"; SKIPPED não soma volume nem sessões (teste com a
  captura `actions-B2-accept-unavailable`). **Consequência (FD-16):** nas capturas do motor, as sessões de dias passados vêm
  `executable: false`, então "Sem registro · você fez este treino?" (`592:109`) não aparece com dados reais. Opções: o motor marcar a
  sessão passada sem relato de outro jeito · aceitar que "Sem registro" fique fora da V1 · outra regra decidida com o QRE.
- P2-4: linha feita sem exercícios no registro mostra só os minutos (nunca as séries do plano).
- P2-5 (decisão do orquestrador): sob retenção, Semana, Mês e Fases mostram a pausa; nenhum volume do plano aparece.
- P3: opções desativadas durante a leitura do conjunto; `session-start` desativado em `needs-input` (teste); `RMGlow` reaproveitado;
  sem índice do plano a semana não vira "provisória" (`timing` desconhecido); "corrija por aqui" (`645:807`) atrás de
  `PendingDecisions.correctPastSessionHere = false` até FD-5.

### 7.1 Re-checagem QRE (MERGE_OK) e ajustes antes da revisão visual
- P3-2: retenção sem modalidade nomeada mostra o único "Declarar que estou pronto" (`hold.declare`), como o painel de Hoje; nunca sem saída.
- P3-1 (até FD-16, #135): dia passado sem registro que não é "Sem registro" fica `elapsed`: esmaecido, sem dose, sem turno, nunca "Próxima".
- P3-3: Mês sem marcas nem leitura do VoiceOver para sessões SKIPPED.
- P3-5: data curta do Figma em pt e es ("Qui, 12 nov", "Jue, 12 nov"); inglês na ordem própria ("Thu, Nov 12"). Vale para Hoje (prova),
  Histórico, Progresso e "Algo mudou?".
- P3-4: EN/ES dos 6 `sign.*` alterados também PENDING_TRANSLATION (13 chaves com PT alterado ao todo).

### 7.2 Honestidade do "não feito" (levantamento do #135, FD-3 provisório)
Um relato não concluído **com minutos** (corrida parada aos 12 min) é parcial para o motor. Até o campo da FD-3 (CCP-PLAN-1, #135): o
Plano e o detalhe mostram "Não feita" / "Não feito" só para relato não concluído **sem minutos**; com minutos, a linha mostra os minutos
registrados, sem rótulo, sem ✓ e sem ✗, e não conta como feita. A regra lê só os campos do registro (`completed`, `minutes`), nunca o
plano. Nenhuma captura do motor tem essa linha, então as capturas não mudam (o teste deriva a linha, ver o comentário).

### 7.3 Revisão visual do PR #131 (NOT_READY, um P1) e o que mudou
- P1 · grade de métricas do treino (`645:1407`, `645:807`): 3 colunas no padrão, 2 em XXXL, 1 nos tamanhos de acessibilidade; valor
  prescrito nunca truncado nem reduzido; rótulo não quebra no meio da palavra. Teste de UI em AccessibilityXXXL.
- P2: leitura "previstos" ao lado do anel no tamanho padrão (`592:480`; embaixo só em acessibilidade); gráfico de esforço com "forte"/
  "leve", eixo de minutos (0, marcas redondas, total) e "Aquec." / parte principal ("3 × 5 min" ou "Contínuo · 35 min") / "Desaq.", sem
  o vão acima; rodapé de início opaco; faixa arredondada na semana atual do Mês (`596:1403`); Fases com o planejado esmaecido e o feito
  (do registro) sólido por cima, sem barra onde o plano não tem número (`592:820`); legenda da pausa abaixo do anel em acessibilidade;
  Sim/Não com 44 pt de área de toque.
- P3: linha do tempo da semana alinhada; título da semana quebra sem o "·"; Fases com todos os nomes inteiros (rolagem) e uma linha
  única por fase; faixa opaca sob a barra de status do Plano; legenda do Mês como o frame e o longão mais alto; "‹ Hoje" / "‹ Plano"
  com rótulo de VoiceOver; data longa "Quinta · 12 nov" (sem "-feira", sem "de"; inglês "Thursday · Nov 12"); etiqueta da modalidade
  neutra sob retenção (`645:749`); dias fora das semanas do plano sem marca; volta com chevron em `805:354`.
- Marcado como o Figma já estava: o disco de escolhido em `843:1631` usa `agora` / `agora/sobre` (branco com check escuro no escuro).
- "Responder" em `645:1407`: não há fluxo para responder a pergunta do motor (o ASK de `eligibility.currentAssessment`; a pergunta em
  si é K16) nem folha de proposta do #99 que sirva aqui. Fica o início desativado e a linha "Prévia…"; registrado em **FD-8** (e K16).
- Rótulo do gráfico: `645:807` escreve "Aquecimento", `645:1407` "Aquec."; o app usa "Aquec." nos dois.

### 7.4 Re-revisão visual (READY_WITH_CONDITIONS)
- Capturas abaixo da dobra com rolagem real (`645:1407`, `645:807`; o teste confirma que a grade saiu da tela) e `843:1631` assentada
  depois da animação. "Por que este treino" e "Coordenação com a força" não existem no app (K14), então não aparecem abaixo da dobra.
- Fases: semanas espalhadas no grupo (sem vão sem data quando o nome da fase é mais largo); rolagem até "Polimento" e "Semana da prova"
  confirmada no teste (o motor dá TAPER e RACE_WEEK separados; "Polimento e prova" é o rótulo do frame).
- Pausado: os dois "Declarar prontidão…" com o mesmo respiro de 16 pt e quebra de linha em texto grande.
- Gráfico: o total do eixo fica a 8 pt da borda em qualquer tamanho.
- Histórico: linha do resultado em "Qua 11 nov" (`531:1630`); Hoje segue "Quinta · 12 nov" (`572:675`).
