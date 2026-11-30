# SSCTR: menor conjunto de fatos para sair de uma retenção do onboarding (#125 D24-exit), 30/11

Revisor: SSCTR-1.0.0 (constituição SSCTR-CONST-1.0.0), PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. Uma instância, só leitura, sem delegação.
**Não houve revisão humana, clínica nem validação empírica.** Saber se a pessoa está clinicamente apta é **CLINICAL_HUMAN_REQUIRED** (#87, sem
orçamento para revisor humano). Esta decisão é uma especificação para a emenda do Core. Ela não aprova código e não publica Product Truth.

**Fontes lidas.** Decisão do Founder no #125 (comentário 7290226609). `CoachingCore/src/v1-f08.mjs`: `readReadiness`, `READINESS_SIGNS`,
`URGENT_SIGNS`, `guidanceOf` e `restartIntake`. `r6-intake.mjs`: `CLINICAL_KEYS`, `eligibility` e restart/pause. `r6-program.mjs:36-57`: `floorFor`
e a classe RESTART. `r6-clinical.mjs`. `boundary/custody.mjs:198,224-235`. O registro CCP-ONB-2 (worktree i125). O parecer `SSCTR_SCREENING_72.md`.

**Probe read-only (node, 30/11).** Os resultados abaixo saíram do probe.
- Um sinal não urgente marcado "Sim", com o resto em branco, dá CLINICAL com PROFESSIONAL_ASSESSMENT. W6 e W2 juntos dão URGENT_CARE_ADVISED.
- Com só RUN no plano, STRENGTH não é exigido.
- Com 14 dos 15 sinais respondidos, a resposta é ASK. `declaredRecovered:false` também dá ASK.
- A categoria de pausa ILLNESS dá CLINICAL.
- `URGENT_SIGNS` contém W2, W3, W4, W5 e X1.

**Acesso à literatura.** Confirmei busca web e leitura de páginas de editor. Fontes verificadas:
- Smyth, Dillman, Christian e Stern, *POQ* 70(1):66-77, 2006 (doi:10.1093/poq/nfj007). Uma resposta Sim/Não por item gera mais endosso e um
  processamento mais profundo que o formato "marque o que se aplica", que convida a responder no automático.
- Menold, *J Off Stat* 36(4):855-886, 2020. Perguntas de duplo sentido reduzem a validade, porque parte dos respondentes responde a um só dos
  dois elementos. Li só o resumo.
- Kim et al., *JAMA Cardiol* 6(2):219-227, 2021. Dispneia, dor ou aperto no peito, tontura, síncope e palpitações motivam avaliação antes de
  voltar ao exercício, e a síncope é o achado de maior risco. A população é pós-COVID, então a aplicabilidade é limitada.

## 0. Fatos do motor que decidem a resposta

1. **A causa da retenção não está registrada em lugar nenhum.** A custódia não grava nada quando o resultado não é PROPOSED
   (`custody.mjs:234`). O host guarda só `{since}`. Em ONBOARDING_UNCONFIRMED, nem sabemos se houve um sinal clínico. Por isso, **nenhum item
   pode ser condicionado ao motivo original da retenção**. O mesmo vale para quem tem plano: na declaração de prontidão, a causa não é lida de
   novo e todos os 15 sinais são respondidos (C-Q07-4, `v1-f08.mjs:40`). Desconhecido não é o mesmo que não clínico (SSCTR-05).
2. **O motor já trata o sinal clínico primeiro.** Um único "Sim" basta para a rota clínica, mesmo com o resto em branco. Então o formulário pode
   parar e enviar no primeiro "Sim" sem violar o contrato.
3. **Quatro dos itens perguntados mudam o nível de orientação: W2 a W5.** X1 também é urgente, mas não se aplica aqui (ver o item 1). Qualquer
   outro "Sim" mantém a retenção com PROFESSIONAL_ASSESSMENT. Depois que W2 a W5 foram respondidos "Não", nenhum outro item muda o resultado
   além de "retido".
4. **O piso MODERADO tem efeito real num primeiro plano** (`r6-program.mjs:38,54-56`), mas só quando `restart.fromRecord` é verdadeiro:
   - a corrida começa no máximo na classe RESTART, com a entrada fixa `op.return.entryRunMinutes` (WALK_JOG continua WALK_JOG);
   - as cargas de força declaradas são ignoradas;
   - a maratona vira o plano preparatório (`RETURNING_FROM_A_STOP`).

   Com o piso, a corrida em ritmo fácil cai para RESTART, e a exposição recente deixa de poder elevar a dose de partida. Ela só decide entre
   WALK_JOG e RESTART (`r6-program.mjs:46-49`).

## 1. Conjunto mínimo de perguntas

**Regra de fusão.** Uma pergunta só pode valer por mais de uma chave quando as quatro condições abaixo valem juntas.
- **(a) Subconjunto estrito.** O conteúdo da chave B está contido logicamente no da chave A, e o texto de A nomeia B como inclusão. Assim, "Não"
  para A afirma explicitamente "Não" para B: isso é implicação lógica, não presunção.
- **(b) Mesmo resultado.** O ramo "Sim" tem o mesmo desfecho para todas as chaves fundidas: retido, com o mesmo nível de orientação.
- **(c) Urgente separado.** Nenhum item urgente se funde com um não urgente.
- **(d) Um só conceito.** Nunca se fundem conceitos distintos numa lista. Uma lista vira "não para todos", que já é proibido (#114) e que a
  literatura de formato acima desaconselha.

Toda fusão é **alteração de contrato para Core e SEC validarem**: o texto, o mapeamento e a versão. Recomendo que a expansão das chaves fique no
Core, versionada e com proveniência. O host nunca deriva chaves.

| # | Item (conteúdo) | Chaves que preenche | Status | Motivo |
|---|---|---|---|---|
| U1-U4 | W2 dor, pressão ou aperto no peito; W3 falta de ar em repouso; W4 palpitação em repouso; W5 desmaio ou tontura | W2-W5 | **Obrigatório, sempre primeiro** | São os únicos itens que mudam a orientação. É a família de sinais cardiopulmonares que a literatura trata como gatilho de avaliação (Kim 2021). |
| S1 | W1 febre ou calafrios | W1 | Obrigatório | Não está contido em "doença": um leigo pode ter febre e responder que não está doente. |
| S2 | W7 inchaço | W7 | Obrigatório | Não está contido em "lesão" nem em "dor". |
| S3 | W9 algo piorando | W9 | Obrigatório | Fundir com "outra preocupação" seria semântico, não estrito. Fusão **recusada**. |
| S4-S9 | W10 dores no corpo todo; W11 exaustão em repouso; W12 vômito, diarreia, náusea ou dor abdominal; W13 tosse moderada ou forte; W14 dor de cabeça forte; W15 nariz ou garganta muito afetados | W10-W15 | Obrigatório | A causa não está registrada (§0.1). Um "Não" para "doença" não implica "Não" para cada sintoma. |
| **M1** | **Dor agora**, de qualquer tipo, "inclusive dor que continua há dias ou que muda seu jeito de se mover" | `pain`, `persistentPain`, W6 | Obrigatório. **Fusão proposta (contrato)** | Dor persistente e dor que muda o movimento são, ambas, dor. "Sim" mantém a retenção com PROFESSIONAL_ASSESSMENT; nesse caso só `pain=true` é enviado, e as outras duas chaves ficam sem valor, nunca presumidas. |
| **M2** | **Lesão agora**, "inclusive por queda ou pancada" | `injury`, W8 | Obrigatório. **Fusão proposta (contrato)** | A lesão por queda ou pancada está contida em "lesão". "Sim" segue a mesma regra de M1. |
| C1 | Doença | `illness` | Obrigatório | É mais ampla que os sintomas (por exemplo, uma doença diagnosticada sem sintoma da lista). |
| C2 | Limitação funcional | `functionalLimitation` | Obrigatório | Pode existir sem dor, então é um conceito distinto de M1. |
| C3 | Outra preocupação com sua saúde | `clinicalConcern` | Obrigatório, **sempre o último** | Funciona como pergunta final "pega-tudo". |
| R1 | "Me recuperei" (o texto não pode presumir uma causa clínica em ONBOARDING_UNCONFIRMED; a redação é de Produto/UX) | `declaredRecovered` | Obrigatório | É o ato legítimo de declarar o retorno. "Pronto para treinar" não implica "me recuperei", porque existem restrições parciais. |
| R2 | Pronto para voltar, **por modalidade escolhida** | `sports.X.ready` | Condicional: só as modalidades do cadastro atual | Modalidade nunca escolhida: **não se pergunta nem se envia**. **Fusão proposta M4:** com uma única modalidade, R1 e R2 viram um só item conjuntivo ("Me recuperei e estou pronto(a) para voltar a correr"). O "Sim" afirma as duas chaves; qualquer "Não" dá o mesmo desfecho (não libera). |
| R3 | Restrições de força (lista fechada, e "nenhuma" é uma resposta) | `STRENGTH.restrictions` | Condicional: força escolhida e pronta | O padrão nunca é "nenhuma" (RC-08). |
| R4 | A corrida em si tem restrição? | `RUN.runningNotRestricted` | Condicional: corrida pronta **e** AVOID_LOWER_BODY_STRENGTH marcado | O sistema não infere isso (Q07). |
| E1 | Exposição recente de corrida, **atual**: os mesmos campos do cadastro, sem pré-preenchimento; "não sei" é permitido | `recent.run*` | Condicional: corrida pronta. **Valor antigo nunca é reenviado** | Com o piso, a exposição só decide entre WALK_JOG e RESTART. Um valor antigo (de antes da causa clínica) leva a RESTART quem hoje estaria em WALK_JOG. "Não sei" leva ao caminho conservador. |
| E2 | Exposição recente de força | `recent.strengthDaysPerWeek` | Condicional: força pronta. Não carrega segurança | Só gera incerteza (`r6-intake.mjs:194`), e as cargas já são ignoradas pelo piso. Se for perguntado, também sem pré-preenchimento. |
| — | Objetivos, dias, equipamento, experiência e prova | intake | **Reaproveitados** do cadastro retido (são preferências, não estado de saúde). Aparecem como resumo editável | O motor valida de novo a janela da prova. A guarda desse rascunho, que também contém o "Sim" original, é assunto de SEC. |
| — | Bloco de pausa (motivo e semanas) | `athlete.pause` | **Retirado** | A declaração responde pela causa. O piso cobre a duração. Perguntar o motivo traz de volta a armadilha da pausa honesta: ILLNESS dá CLINICAL. |
| — | X1-X4 (resposta ao exercício) | — | **Retirado** (paridade com a prontidão de quem tem plano) | Não há sessão no plano. Ver a lacuna R-1 em §5. |
| — | `returnSpeed` e `hold.{episodeId,eventId}` | — | **Retirados** | Não têm efeito num primeiro plano e não existe hold registrado. |
| — | População especial (gravidez, pós-parto etc.) | `specialPopulation` | **Condicional, aberto para Core/Produto** | É um estado que muda com o tempo. Se o cadastro pergunta, um "não" antigo seria resposta presumida: confirmar de novo. |

**Contagem.** Hoje são 15 sinais + 6 itens de Cuidados = 21 respostas de saúde. Com as fusões M1 e M2, passam a **18 respostas explícitas**
(4 + 9 + 5), sem perder nenhum conteúdo. A segunda pergunta parte, então, de 3 a 7 itens: "Me recuperei" (que, com uma só modalidade, junta-se à
prontidão em M4), mais a prontidão, as restrições e a exposição das modalidades escolhidas. Quem marca um "Sim" responde menos, porque o
formulário para ali. **Nenhuma fusão** junta Cuidados e sinais de alerta além de M1 e M2. O resto do parecer de 27/11 continua valendo.

## 2. Ordem

1. **Explicação breve + "Reavaliar meu retorno".** Não é uma pergunta.
2. **U1-U4 numa tela**, com a orientação urgente estática visível desde o início (843:1923). Em qualquer "Sim": envio imediato e parcial, e a
   orientação devolvida pelo motor aparece em seguida. Fim. Nenhuma etapa depois disso, e C nunca classifica urgência.
3. **S1-S9, M1, M2, C1 e C2**, depois **C3 por último**. Cada item tem Sim/Não, sem pré-seleção nem switch de confirmação. Podem vir em dois
   grupos rotulados numa jornada só. **No primeiro "Sim": enviar e parar.** O desfecho é retido + PROFESSIONAL_ASSESSMENT; os itens restantes não
   mudam o resultado.
4. **R1/R2 (ou M4)**, depois **R3 e R4** se couberem. "Não" significa que a retenção continua, com mensagem neutra e sem repetir a pergunta.
5. **E1/E2** das modalidades prontas + o resumo editável das preferências → **um único envio.**

**Rascunho.** O progresso é guardado. Ao retomar, as respostas de saúde só valem no **mesmo dia local**; depois disso são limpas e as
preferências ficam. Esse prazo é PLAUSIBLE_BUT_UNCERTAIN: sinais descrevem o estado atual. O prazo exato é escolha de Produto/SEC, nunca maior
que o do motor (`eligibility` ≤ 14 dias). Uma nova tentativa, depois de um envio que manteve a retenção, começa em branco.

## 3. Especificação funcional para a emenda do Core

**Entrada.** `enroll` passa a aceitar um bloco opcional `retentionReturn`:

```
{ readiness: { warningSigns, declaredRecovered, sports }, mergedAnswers? }
```

- `mergedAnswers` são as chaves fechadas M1 e M2. O Core as expande com proveniência e versão.
- A elegibilidade fresca (as seis chaves) vem no `intake` do mesmo pedido.
- Esse caminho **rejeita**: `returnSpeed`, `hold`, X1-X4, texto livre e qualquer campo de visita profissional.
- Uma `pause` enviada é examinada como foi enviada; a UI não a pergunta.
- Sem `retentionReturn`, o `enroll` funciona exatamente como hoje (teste de regressão).

**Avaliação.** Uma decisão atômica e idempotente, nesta ordem:
1. Qualquer W2-W5 "Sim" → `CLINICAL_HUMAN_REQUIRED`, `guidance.level=URGENT_CARE_ADVISED`, mesmo com o resto em falta.
2. Qualquer outro "Sim" (sinal, Cuidados ou pausa clínica) → `CLINICAL_HUMAN_REQUIRED`. O nível é o **máximo** de todos os "Sim" do pedido;
   nunca é rebaixado (#124).
3. Item em falta ou fora do vocabulário → `ASK`, listando só o que falta.
4. `declaredRecovered` diferente de verdadeiro, ou nenhuma modalidade escolhida pronta → status próprio (por exemplo `NOT_READY_TO_RETURN`), não
   um ASK em laço. Nada é gravado.
5. Intake com os fatos de recomeço:
   - `notReady` e `strengthRestrictions`;
   - `minimumClass:'MODERATE'`;
   - a triagem da pausa marcada como `READINESS_DECLARED`;
   - **uma marca de origem própria** (por exemplo `fromRetention:true`) que `floorFor` leia. Não reaproveitar `fromRecord:true`, porque não
     existe registro e esse campo afirmaria um fato falso.
6. `generateProgram`.

**Saída.** Igual à do `enroll` atual, com `guidance {level, wordingStatus}` e `warningSigns` (os que tiveram "Sim") quando o resultado é clínico.
Com PROPOSED, a saída traz também `release {basis:'READINESS_DECLARATION', readinessEventId}`.

**Piso MODERADO: aplica-se.** Quem tem plano recebe o mesmo piso depois de qualquer hold clínico (Q07, C-Q08-2). Quem não tem plano não pode ter
um recomeço menos conservador só por não ter plano. Classificação da evidência:
- O princípio do retorno gradual depois de doença ou lesão é **SUPPORTED_WITH_LIMITS**. A base é consenso, com populações específicas (Kim 2021).
- O mapeamento exato para MODERADO/RESTART é **PLAUSIBLE_BUT_UNCERTAIN**. É uma política já revisada, mantida por paridade, reversível e
  FUTURE_G04_REVALIDATION.
- Nunca FASTER. A maratona fica no plano preparatório.
- Para o Core verificar: se `loadHints` pode virar dose quando `returnFloor` está ativo.

**Registro da liberação.** Só com PROPOSED e o plano gravado, no mesmo commit:
- O primeiro registro recebe uma linha `READINESS_DECLARED` selada (append-only, `inputHash`). Ela leva a declaração e uma marca de origem
  fechada (ONBOARDING_RETENTION), **sem causa** (minimização). O formato exato é decisão de Core e SEC.
- O programa leva `restart.readinessEventId`. Assim, recomeços futuros (`restartIntake`, SB-1, SC-2) leem a declaração.
- O host só limpa a retenção com `enrolled:true`. ASK, NOT_READY, CLINICAL, UNSUPPORTED e INVALID_INPUT, assim como qualquer falha, deixam a
  retenção como está.
- ONBOARDING_UNCONFIRMED usa a mesma via, com o instrumento completo (resíduo QRE 0).

## 4. O que nunca pode ser reduzido

1. Cada item de segurança respondido ativamente, Sim ou Não, **nesta volta**. Não pode haver: pré-seleção; resposta trazida do cadastro original
   ou de outro fluxo; "nenhum destes" ou switch coletivo; chave derivada fora das fusões estritas validadas (M1 e M2).
2. W2-W5 primeiro. Qualquer "Sim" leva à orientação urgente imediata, sem etapas depois. Nenhum rebaixamento por um "Sim" não urgente no mesmo
   pedido (#124).
3. O conteúdo dos 15 sinais e dos seis itens de Cuidados, no mesmo envio. Nenhum é condicionado à causa original.
4. "Me recuperei", a prontidão por modalidade e as restrições, todos explícitos. Lista vazia é uma resposta; ausência não é.
5. O piso MODERADO, sem FASTER. Exposição atual, sem valor antigo.
6. A liberação só pelo motor, com o plano gravado. O host e a UI nunca liberam, e nunca declaram aptidão clínica. "Não" não é liberação médica.
   Apagar a conta nunca é apresentado como saída.
7. Sem texto livre e sem campo de visita profissional. O texto da orientação continua INTERIM_PENDING_G04.

## 5. Resíduos, confiança e revisão

- **R-1 (lacuna compartilhada, CLINICAL_HUMAN_REQUIRED).** Nem esta via nem a prontidão de quem tem plano perguntam X1 (falta de ar ou
  palpitação **com exercício**). Kim 2021 trata intolerância ao exercício e palpitações como gatilho. Recomendo avaliar, para as duas vias, X1
  condicionado a "treinou desde a pausa?". **Não bloqueia** esta emenda.
- **Confiança.** Alta nas implicações lógicas de M1, M2 e M4 e no que deve ser preservado. **Baixa na compreensão do texto fundido**: não há
  teste cognitivo e Menold 2020 mostra o risco de o respondente atender a um só elemento. As fusões ficam condicionadas a Core e SEC validarem e
  a uma revisão de texto feita pela equipe de UX. Sem validação, a forma segura de reserva é a separação completa (21 itens), que também é
  aceitável.
- **Fila humana.** Ao revisar a CCP implementada, o SSCTR registra a entrada QUEUED_FOR_FUNDED_HUMAN_REVALIDATION (piso estendido ao primeiro
  plano e fusões M1, M2 e M4). Este parecer, sozinho, não cria entrada nem aprova código.
- **Revisar de novo se:** `CLINICAL_KEYS`, `WARNING_SIGNS` ou `URGENT_SIGNS` mudarem; o texto das fusões mudar; o #124 ou o #68 forem
  decididos; R-1 for adotado; a causa da retenção passar a ser registrada; ou houver um evento adverso.
