# Parecer SSCTR — #147 B, frases de ordem e intervalo (r1, 2026-12-01)

**O que é.** Parecer proporcional sobre texto de interface. Não é emenda do motor, não aprova dose nem regra e não publica Product Truth. Entrada: [`ORDER_PHRASES.md`](ORDER_PHRASES.md) (16 linhas, propostas INTERIM do explorador de UI) e a decisão do fundador no comentário 7328651234 do #147 (opção B).

**Quem revisa.** Agente de software SSCTR-1.0.0, constituição SSCTR-CONST-1.0.0, autoridade PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. Foi lançado pelo Chief como subagente, com a constituição e o skill carregados. O tipo de adaptador nativo não foi confirmado, então este é um fallback explícito de instância padrão. Não há credencial humana nem validação humana, empírica ou clínica. Não fechei portão e não editei o Figma. Não houve commit.

**Acesso à literatura.** Usei a API REST do Europe PMC por linha de comando e li os resumos, não o texto completo, de cinco fontes:

| Fonte | Resumo do que diz |
|---|---|
| Doma, Deakin e Bentley 2017, *Sports Med* (PMID 28702901), revisão narrativa | Uma sessão de força deixa fadiga residual que pode piorar a sessão de endurance seguinte por horas a dias. |
| Schumann et al. 2022, *Sports Med* (PMID 34757594, PMC8891239), revisão sistemática com meta-análise, 43 estudos | Treinar os dois não compromete força máxima nem hipertrofia. A força explosiva cai, e cai mais quando os dois são feitos na mesma sessão do que com ≥3 h de separação. |
| Eddens, van Someren e Howatson 2018, *Sports Med* (PMID 28917030), meta-análise | A força antes da corrida favorece a força dinâmica de membros inferiores. A ordem não muda o VO2max. |
| Murlasits, Kneffel e Thalib 2018, *J Sports Sci* (PMID 28783467), meta-análise | Força antes favorece o 1RM de membros inferiores. A ordem não afeta a capacidade aeróbia. |
| Robineau et al. 2016, *J Strength Cond Res* (PMID 25546450), ECR com jogadores amadores de rugby, 0, 6 ou 24 h entre as sessões | Separar mais preserva mais as adaptações. |

Também usei as regras do motor e os pareceres anteriores:

- **Motor (OBSERVADO).** `CoachingCore/r6/PROGRAM_POLICY_R6.json` → `operational.hybrid` e `hybridSemantics`.
- **Parecer anterior.** `SSCTR_I151_REVIEW.md` (#151), itens 4 (SPLIT) e checklist 4.

## Evidência usada (cada afirmação com status)

| ID | Afirmação | Status | Limites |
|---|---|---|---|
| C1 | Força pesada de pernas pode piorar a qualidade de uma corrida feita depois, por horas a dias. | SUPPORTED_WITH_LIMITS | Vem de uma revisão narrativa de estudos agudos pequenos, com mais homens. A ligação com a adaptação crônica não está estabelecida. |
| C2 | A ordem na mesma sessão não muda a capacidade aeróbia. A força antes favorece a força de pernas. | SUPPORTED_WITH_LIMITS | O desfecho é VO2max ou 1RM, não desempenho de corrida. A população é majoritariamente não treinada ou moderadamente ativa. |
| C3 | Separar as duas modalidades por horas reduz a interferência em relação a fazê-las juntas. | SUPPORTED_WITH_LIMITS | As janelas de 3 h (Schumann) e de 6 h (Robineau) são protocolos de estudo, não um mínimo universal. Por isso **o texto não leva número**. |
| C4 | Corrida leve e força no mesmo dia não têm interferência que justifique ordem ou intervalo obrigatórios. | SUPPORTED_WITH_LIMITS | É coerente com Schumann 2022 e com o custo LOW do motor (`anyRunBeforeLowerStrengthSameSession`). O estudo não usou corrida em esforço de conversa como desfecho. |
| C5 | O limiar no dia seguinte à força de pernas existe "para você chegar mais inteiro". | **Rejeitada.** Contradiz C1 e a condição do #151 (sem força moderada ou pesada de pernas na véspera de corrida de qualidade quando há alternativa). | O "35h" antigo vinha de turnos fictícios (AM 7, PM 18). |

**Confiança: MODERADA** para estas decisões de texto, que são limitadas. **BAIXA** para qualquer janela numérica; por isso nenhuma foi aprovada.

## Regra 14: separação aplicada

1. **Segurança e elegibilidade inegociáveis.** Nenhuma das 16 frases toca sinal de alerta, elegibilidade, lesão ou fronteira clínica. Nada foi flexibilizado nessa categoria.
2. **Evidência forte o bastante para manter.**
   - Em dia com corrida-chave (qualidade ou longão) e força moderada ou pesada de pernas, a orientação de proteger a corrida-chave fica: chegar a ela com as pernas descansadas e separar as sessões o quanto der (C1, C3).
   - Guiar-se pelo esforço, não pelo ritmo, quando as pernas estão cansadas.
   - Não apresentar a véspera de força de pernas como vantagem (C5).
3. **Várias alternativas válidas.** A ordem no mesmo dia: corrida primeiro, força primeiro ou separar. O que muda é a prioridade, e o desfecho aeróbio não depende da ordem (C2). **Decisão do atleta.**
4. **Preferências de experiência entre opções seguras** (todas marcadas `FLEXIBILIZADO PELA EXPERIÊNCIA`).
   - Tirar os ordinais (1º/2º).
   - Linguagem neutra ("na ordem que for melhor para você").
   - Não mostrar dica em dia de corrida leve com força.
5. **Política conservadora demais, sem risco que a justifique** (removida).
   - Ordem prescrita e intervalo fixo em dia de corrida leve com força.
   - Folha "Ordem do dia" em todo dia duplo.
   - Precisão horária de "35h / 12h".

**Estabilidade e qualidade percebida.** Nada aqui replaneja o atleta. A dica aparece só quando importa, para não virar ruído nem impor ordem.

## Textos-base aprovados (usados na tabela final)

- **T1 — corrida de qualidade e força de pernas no mesmo dia.** Mostrar só se o motor sinalizar; ver D1.
  - Texto: "Limiar e força de pernas no mesmo dia: o limiar rende mais com as pernas descansadas. Se puder, faça o limiar antes ou deixe algumas horas entre os dois."
  - Para outra sessão de qualidade, trocar "limiar" pelo nome dela.
  - É informação condicional com duas saídas válidas. Não pede, não infere e não impõe ordem nem hora.
- **T2 — longão e força de pernas no mesmo dia.** Mostrar só se o motor sinalizar; ver D1.
  - Texto: "Longão e força de pernas no mesmo dia: o longão rende mais com as pernas descansadas. Se puder, faça o longão antes ou deixe algumas horas entre os dois. Mantenha o esforço de conversa."
- **T3 — depois da execução real.** Opcional (categoria 4). Usa o horário real de execução, não um horário fictício.
  - Texto: "Força de pernas feita. No limiar, guie-se pelo esforço: as pernas podem estar mais pesadas hoje."
- **T4 — véspera de força de pernas.** Divulga o custo quando o motor colocou a força de pernas no dia anterior à qualidade e sinaliza esse custo.
  - Texto: "Ontem foi força de pernas. Se as pernas pesarem nos blocos fortes, guie-se pelo esforço, não pelo ritmo."
- **T5 — um dia livre entre força de pernas e qualidade.**
  - Texto: "O treino de pernas foi anteontem; o dia livre entre os dois ajuda você a chegar mais inteiro aos blocos fortes."

**Mínimo obrigatório, se a UX quiser encurtar T1 ou T2.** O texto precisa manter as duas ideias: (a) a corrida-chave rende mais com as pernas descansadas; (b) separar o quanto der. Uma alternativa aceita é "Se fizer os dois hoje, deixe o maior intervalo que puder e chegue ao limiar com as pernas descansadas."

**Rejeitada:** "deixe a força pesada longe do treino de qualidade". "Longe" é ambíguo (outro dia? horas?) e "treino de qualidade" é jargão.

## Linha a linha

| # | Veredito | Perde orientação de interferência? | Observação |
|---|---|---|---|
| 1 | ok | Não. Força com corrida leve é C4. "Vale o esforço" já protege. | — |
| 1b | ok | Não | — |
| 2 | ok com outro texto, e o botão fica condicional | Sim, se virar genérico. | O botão "Como encaixar os dois?" aparece **só** em dia que leva T1 ou T2, e abre T1 ou T2. Nos outros dias duplos, remover o botão (categoria 5). |
| 3 | ok | Não | Sem ordinal. "Hoje" até concluir, depois "Feita". |
| 4 | ok com outro texto | **Sim.** A proposta afirma C5, que foi rejeitada. | Usar T4 se a força de pernas foi ontem, ou T5 se houve um dia livre. A escolha vem do motor (D2). |
| 5 | ok | Não. A dica mora no detalhe e no Hoje, não na linha do plano. | — |
| 6 | ok | Não, pelo mesmo motivo da linha 5. | — |
| 7 | ok | Não | — |
| 8 | ok | Não. Dia de corrida leve. | — |
| 9 | ok com outro texto | **Sim, em dia de qualidade.** | Dia leve: texto da linha 8. Dia de qualidade com força de pernas: T1, que substitui a frase vaga do explorador. |
| 10 | ok | Não | Sem objeção científica. O polimento ("Hoje também tem corrida leve de 45 min.") é da UX. |
| 11 | ok (ou remover) | Não | Remover também é aceitável. |
| 12 | ok | Depende do que entra. | Se o que entra for corrida de qualidade ou longão em dia de força de pernas, acrescentar T1 ou T2. |
| 13 | **remover a folha** | Sim, só na semana 4. | Vira dica contextual: T1 na semana 4. Ver a resposta à pergunta 1. |
| 14 | ok, mais T2 condicional | Sim, se a força tiver pernas moderadas ou pesadas. | Base: a condição do #151 diz que não deve haver força pesada de pernas no dia do longão. |
| 15 | ok com outro texto | **Sim.** A proposta afirma C5. | Ver a resposta à pergunta 2. Texto: T4 ou T5, conforme o motor (D2). |
| 15b | ok com outro texto (adendo, pedido do coordenador) | **Sim.** O frame do treino de Inferior perdeu C5 e ficou sem frase. A véspera precisa avisar o custo para amanhã. | Mesmo conteúdo de T4, dito do ponto de vista do dia de pernas. Aparece só quando o motor coloca força de pernas na véspera do limiar e sinaliza esse custo (D1, D2). Não muda a sessão de hoje: reduzir a dose seria regra do motor, não texto. "Ainda" deixa claro que é fadiga que sobra de hoje. |
| 16 | ok com outro texto | Não, se usar T3. | O texto atual elogia a obediência a uma ordem prescrita e cita "noite". Substituir; ver a tabela final. |

## As duas perguntas

**1. A folha "Ordem do dia" (linha 13) ainda deve existir?**

Não. Basta uma dica contextual, mostrada só quando o dia tem corrida-chave (qualidade **ou longão**) e força com demanda de pernas moderada ou pesada. O texto da dica é T1 ou T2.

- Nos demais dias duplos, a dica é desnecessária (C4). Uma folha dedicada só repetiria "você escolhe" (categoria 5, `FLEXIBILIZADO PELA EXPERIÊNCIA`).
- A frase "Sem intervalo obrigatório" sai. Em dia leve ela não acrescenta nada. Em dia de qualidade, ela engana, porque nada é obrigatório, mas separar é recomendado.

**2. Os arcos "35h / 12h de intervalo" (linha 15) devem virar dias ou sumir?**

As horas devem sumir. Eram aritmética de turnos fictícios (AM 7, PM 18): 35 h é pernas às 7h e limiar no dia seguinte às 18h. Sem turnos, nenhuma contagem de horas é honesta.

Se a UX quiser manter a relação visual, ela vira dias de calendário. Só pode aparecer quando o motor a fornecer, e com significado correto:
- "1 dia livre entre pernas e limiar" só quando houver de fato um dia entre os dois.
- Força de pernas na véspera da qualidade não se apresenta como proteção: usa T4.
- O arco de "12h" não tem equivalente em dias. Removê-lo.

## Dependências do motor (sinalizadas, não decididas aqui)

- **D1 — Quando mostrar a dica.** A UI não pode calcular isso (decisão do fundador: "não inventar mecanismo prescritivo no iOS"). O motor precisa expor que o dia tem corrida-chave e força com demanda de pernas moderada ou pesada.
  - Fonte natural: a regra existente `hybridSemantics.disclosure`, que divulga custo MODERATE ou maior, e a classe de demanda de pernas exigida no #151 SPLIT.
  - Para atleta com prioridade de força, qual sessão proteger e se a dica muda é regra de prioridade do motor. Não decidi isso.
- **D2 — Adjacência sem turnos.** `sameSessionGapHours` 6, `nextDayGapHours` 30 e `twoDayGapHours` 54 são calculados a partir de `turnHours` AM 7 / PM 18.
  - Sem turnos, o CCP mínimo autorizado pelo fundador precisa reescrever essas regras em dias, com revisão SSCTR e QRE.
  - Ponto de atenção para esse CCP: um par em dias de calendário consecutivos não pode mais ser presumido como ≥30 h. A colocação que antes passava por "35h" (força de pernas na véspera do limiar) precisa ser reavaliada pela condição do #151.
  - Os textos T4 e T5 dependem do resultado.
- **D3 — Alternativas da divulgação.** `hybridSemantics.disclosure` oferece "swap shifts" como alternativa. Essa opção deixa de existir. Ficam manter e mover uma sessão para outro dia escolhido.
- **D4 — Gatilho de T3 (opcional).** Depende de saber qual sessão foi concluída e com que classe. É estado real de execução, não regra nova.

## Fora do escopo e registro

- **Revalidação humana.** Não aprovei dose, regra ou gatilho, então não gerei item QUEUED_FOR_FUNDED_HUMAN_REVALIDATION. O gatilho (D1) e a adjacência em dias (D2) entram na fila quando forem revisados no CCP.
- **Clínico.** Nenhum item é CLINICAL_HUMAN_REQUIRED.
- **Revisão de novo.** Na revisão do CCP de D1 e D2, ou numa nova meta-análise sobre ordem ou intervalo em corredores. Também se um texto aprovado for usado fora da condição definida aqui. No máximo até 2027-06-01. Dono: Chief.

## Turno vazio (replay) — adendo de 2026-12-01

**O que foi revisado.** O app envia `runTurn` e `strengthTurn` como `""`, e o motor congelado lê isso como null (`r6-intake.mjs:143`), sem CCP. A evidência é o replay em `.../myapp-v1-c-i147/MyApp/audits/v1-ios-swiftui-2026-11-26/results/i147-i174-day-based/engine-replay.txt`, que só mostra a semana 1. Para ver as 8 semanas, rodei uma cópia de leitura do mesmo script no meu scratchpad, sem alterar nada. O atleta é sintético (golden Lucas: meta 10K em 20/12, força STRENGTH). As variantes comparadas foram PM/AM e `""`.

**O que o motor fez (OBSERVADO).** A tabela usa a contagem do coordenador: semana 1 = índice 0.

| | Semanas 2 a 7, com PM/AM | Semanas 2 a 7, com `""` |
|---|---|---|
| Segunda | Inferior (agachamento goblet 3×5, RDL 3×5, RIR 3) | Superior |
| Terça | Limiar ou 10K específico, da semana 4 à 7 | igual |
| Quarta | Superior | **Inferior** |
| Quinta (dia duplo) | Full B (inclui RDL 3×5) e corrida **leve** de 40 a 45 min | Full B e corrida **leve**, com `b2b=1` (força primeiro) |
| Sábado | Longão | igual |

- Contagem de sessões, minutos, famílias, taper e semana 8 ficam iguais. Na semana 8, quarta e quinta de força ficam REST_BY_DESIGN.
- `costs` vem vazio nas duas variantes.
- Aparecem duas negociações não bloqueantes: `SHARED_DAY_TURN_UNKNOWN` ("Which shift…?") e `BACK_TO_BACK_CONFIRMATION` ("confirmation required").

**(a) Violação?**

- **A condição do #151 não é violada, e o plano melhora.** O dia duplo da véspera é sempre **corrida leve** com Full B; nunca é qualidade nem longão. A condição do #151 cobre só a véspera de qualidade e de longão.
  - O plano com PM/AM é que colocava Inferior na segunda, **véspera do limiar** de terça. Isso dependia dos 35 h fictícios: o padrão C5.
  - Sem turno, o motor conta 1 dia (<30 h) e move a Inferior para quarta, **depois** da qualidade.
  - O longão de sábado continua a 2 dias da última força com pernas.
- **Nenhum limite de segurança é tocado.** Não há aumento de volume, elegibilidade e taper ficam iguais, e o intervalo antes da prova se mantém.
- **Custo residual (não é segurança).** A Inferior de quarta e a Full B de quinta repetem o RDL 3×5 em dias seguidos, a RIR 3.
  - Isso pode tirar um pouco da qualidade da Full B de quinta e deixar a corrida leve dela um pouco mais pesada.
  - Status: PLAUSIBLE_BUT_UNCERTAIN.
  - Não fere `heavyLowerRepeatGapHours`, porque o motor não classificou as sessões como pesadas.
- **Corrida leve depois da força no mesmo dia:** custo LOW (C4). O `b2b=1` é só a ordem sugerida na tela; o atleta escolhe.

**(b) Veredito: ACEITO como estado intermediário até a emenda D2.** É reversível, cumpre o #151 melhor que o plano com turnos e não precisa de CCP agora.

Condições que entram na D2:
1. **Adjacência em dias.** Reescrever a adjacência em dias, para que a proteção de véspera de qualidade e de longão seja explícita. Hoje ela é um efeito colateral da aritmética com null.
2. **Força de pernas em dias seguidos.** Checar força de pernas em dias consecutivos (o padrão Inferior → Full B). Opções: rodar o padrão de dobradiça (hinge) ou divulgar o custo. A D2 decide.
3. **Negociações.** `SHARED_DAY_TURN_UNKNOWN` e `BACK_TO_BACK_CONFIRMATION` não podem virar pergunta na UI (decisão do fundador). A D2 remove "confirmation required" e trata o `b2b` só como ordem de exibição.
4. **Testes de regressão.** Com este golden: nunca força de pernas na véspera de qualidade ou de longão quando houver alternativa.
5. **Mudança de plano.** O plano com turno vazio difere do plano com PM/AM. Para quem já tem plano, a troca é só daqui para frente, sem reescrever o histórico.

**Adendo — `race29` (prova em 05/01), apontado pela QRE.** Fontes: `ios/Packages/RepMileUI/Captures/race29-sessions.json` no worktree `myapp-v1-c-i147` e a mesma captura em `origin/claude/v1-ios-swiftui`. Li as duas.

*Semana de 28/12, a véspera da prova (OBSERVADO):*

| | Com PM/AM | Com turno `""` |
|---|---|---|
| Segunda, 28/12 | Inferior, 10 séries de pernas | Superior |
| Terça, 29/12 | Limiar | Limiar |
| Quarta, 30/12 | Manutenção superior | Manutenção inferior: goblet 1×5 + RDL 1×5 |
| Força de pernas na véspera do limiar | sim (o padrão de 35 h, C5) | não |
| Última força de pernas antes da prova | 8 dias antes | 6 dias antes (cumpre `preRaceStrengthGapHours` 72) |

*Duas semanas antes da prova:* foram 25 séries de pernas com PM/AM e passam a ser 17.

**Veredito: ACEITÁVEL como estado intermediário. Não bloqueia o merge.**
- A semana fica melhor pelo #151: some a força de pernas na véspera do limiar.
- Na semana anterior à prova, 1 série por exercício mantendo a intensidade basta para manter a força. Fonte: Spiering et al. 2021, *J Strength Cond Res*, PMID 33629972, resumo lido. Status: SUPPORTED_WITH_LIMITS, porque os dados são da população geral e não de atletas.
- Não há perda de força esperada em uma semana.

**Condição nova para a D2 (não bloqueia o merge).** A captura também mostra o retorno pós-prova:
- Com PM/AM, havia manutenção inferior em 11/01.
- Com turno vazio, essa manutenção vira superior. A primeira força de pernas volta só em 20/01, com 4×5 de agachamento goblet e RDL, e a Full B de 21/01 repete o RDL 4×5 no dia seguinte.
- São cerca de 3 semanas sem força de pernas, seguidas de duas sessões cheias em dias seguidos. O risco é dor muscular tardia e uma qualidade pior da Full B. Status: PLAUSIBLE_BUT_UNCERTAIN. Não é limite de segurança.
- A D2 deve revisar a volta da força de pernas depois desse intervalo pós-prova (primeira sessão de pernas e dias seguidos), junto com a condição 2.

**Efeito na linha 15b.** Para este atleta, o motor sem turno não gera mais o frame "Inferior na véspera do limiar". A 15b continua condicional (D1, D2), e o frame pode ficar sem frase.

## Tabela final (linha → texto aprovado)

| # | Texto aprovado |
|---|---|
| 1 | "Hoje tem força e corrida leve, na ordem que for melhor para você. A corrida leve tem 45 min em esforço de conversa: se o ritmo e o esforço discordarem, vale o esforço." |
| 1b | "Corpo inteiro e 45 min de corrida leve em esforço de conversa." |
| 2 | Botão "Como encaixar os dois?" **só** em dia com T1 ou T2, abrindo T1 ou T2. Nos outros dias, sem botão. |
| 3 | Sem ordinal: as duas sessões mostram "Hoje" até serem concluídas, depois "Feita". |
| 4 | Se a força de pernas foi ontem: T4, "Ontem foi força de pernas. Se as pernas pesarem nos blocos fortes, guie-se pelo esforço, não pelo ritmo." Com um dia livre entre os dois: T5, "O treino de pernas foi anteontem; o dia livre entre os dois ajuda você a chegar mais inteiro aos blocos fortes." (D2) |
| 5 | "O longão de 80 min passou para hoje, no mesmo dia da força." |
| 6 | "Hoje ficam o longão de 80 min e a força, na ordem que for melhor para você. Sábado fica livre." |
| 7 | Título "Força e corrida no mesmo dia"; arco "2 sessões / no dia". |
| 8 | "Hoje tem força e corrida leve. Você escolhe a hora e a ordem; mantenha a corrida no esforço de conversa." |
| 9 | Dia leve: igual à linha 8. Dia de qualidade com força de pernas: T1, "Limiar e força de pernas no mesmo dia: o limiar rende mais com as pernas descansadas. Se puder, faça o limiar antes ou deixe algumas horas entre os dois." |
| 10 | "Uma das duas sessões de hoje; a corrida leve também é hoje." Sem objeção; a UX pode encurtar para "Hoje também tem corrida leve de 45 min." |
| 11 | "dia duplo / com força no mesmo dia", ou remover. |
| 12 | "Dia duplo"; "Entra no mesmo dia da força, no lugar da corrida leve de 45 min." Se o que entra for corrida de qualidade ou longão em dia de força de pernas, acrescentar T1 ou T2. |
| 13 | Folha removida. No lugar, dica contextual só em dia com corrida-chave e força de pernas moderada ou pesada (D1). Na semana 4, com o limiar na quinta: T1. |
| 14 | "O longão veio para o mesmo dia da força. Você escolhe a hora e a ordem; mantenha o longão no esforço de conversa." Se a força tiver pernas moderadas ou pesadas, usar T2 no lugar. |
| 15 | Arcos de horas removidos. Arco em dias só quando o motor fornecer e com o sentido correto ("1 dia livre entre pernas e limiar"); o arco de 12h sai. Texto: T4 ou T5, conforme a colocação real (D2). |
| 15b | Frame do treino de Inferior, véspera do limiar: "Amanhã tem limiar. Se as pernas ainda pesarem nos blocos fortes, guie-se pelo esforço, não pelo ritmo." Só quando o motor colocar força de pernas na véspera do limiar (D1, D2); caso contrário, o frame fica sem frase. |
| 16 | "Força feita. A corrida leve de 45 min continua para hoje." Se a força foi de pernas e o que falta é corrida de qualidade: T3, "Força de pernas feita. No limiar, guie-se pelo esforço: as pernas podem estar mais pesadas hoje." |
