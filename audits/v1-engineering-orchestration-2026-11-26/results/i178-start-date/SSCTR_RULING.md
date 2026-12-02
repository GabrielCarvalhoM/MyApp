# Parecer SSCTR — #178 / PR #187, início escolhido pelo atleta (r1, 2026-12-01)

**Quem revisa.** Agente de software SSCTR-1.0.0, PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. Lançado como subagente; o adaptador nativo não foi confirmado, então é fallback de instância padrão. Sem validação humana, empírica ou clínica. Sem commit e sem edição de Figma.

**Escopo.** O parecer é proporcional. Não muda regra do motor nem aprova dose nova. Usa o mesmo corpo de evidência do parecer do #147 (C1 a C4) e as condições do #151. Não fiz busca nova de literatura, porque a pergunta é sobre a posição no calendário, não sobre a dose.

## Evidência (OBSERVADA no motor real)

Fontes:
- **Replay do implementador:** `myapp-v1-c-i178/MyApp/audits/v1-ios-swiftui-2026-11-26/results/i178-start-date/replay-output.txt` (32/32 ok).
- **Minha cópia de leitura do script:** rodei no meu scratchpad, sem alterar nada. Usa o golden Lucas: corrida seg/qua/sáb/dom, força seg/qua/qui, longão no sábado, `recent` de 200 min por semana e longão de 80 min. Os turnos foram PM/AM e, numa segunda rodada, `""` (#147 B). Comparei as 12 semanas para inícios na segunda (referência), terça (hoje), quarta (dia duplo), quinta, sábado (dia do longão) e domingo.

| Início | Primeiros 7 dias (corrida / séries de força) | Pico de corrida em 7 dias móveis, semanas 1–4 | 1ª qualidade | Força de pernas na véspera de qualidade, com PM/AM | Idem, com turno `""` |
|---|---|---|---|---|---|
| Seg (ref.) | 200 min / 30 | 200 | dia 22 (semana 4) | sim (Inferior seg → limiar ter; o padrão de 35 h) | não |
| Ter | 200 / 30 | 200 | dia 21 (semana 4) | sim, mas é a Full B (5 séries de pernas, contra 10 da Inferior) | não |
| Qua | 200 / 30 | 205 | dia 22 (semana 4); a qualidade vai para quinta | sim (Inferior → qualidade de quinta) | não |
| Qui | 200 / 30 | 205 | dia 26 (semana 4) | não | não |
| Sáb | 200 / 30 | 205 | dia 24 (semana 4) | sim (igual à ref.) | não |
| Dom | 200 / 30 | 205 | dia 23 (semana 4) | sim (igual à ref.) | não |

- As prescrições da semana 1 são idênticas às da referência: corrida fácil de 40 min, longão de 80 min, força em estabelecimento com 2 séries.
- A progressão é a mesma em todas: de 2 para 3 séries na semana 2, longão estável em 80 min, qualidade só na semana 4, depois de 3 semanas fáceis.
- Com turno `""`, todas as variantes têm força de pernas em dias seguidos (a Inferior e a Full B, ambas com RDL). É o mesmo custo já registrado na condição 2 do #147.

## (a) Começar fora da segunda cria algo esportivamente ruim?

**Não. A data de início não cria risco esportivo novo.**

- **Carga da semana 1.** É igual à do Lucas que começa na segunda: 200 min de corrida e 30 séries. O pico em 7 dias móveis fica no máximo 5 min acima (205 contra 200, +2,5%). Essa diferença vem só do encaixe entre o fim da semana 1 e o começo da semana 2. Não é salto de dose.
- **Longão no primeiro dia (início no sábado).** São 80 min, exatamente o longão recente do atleta (`recent.longestRunMinutes` = 80). Não pula etapa. A posição não muda a dose, porque o motor ancora o longão da semana 1 na exposição recente, qualquer que seja o dia. Status: SUPPORTED_WITH_LIMITS. Vale para quem informou exposição recente; os portões do motor para carga desconhecida continuam iguais.
- **Progressão.** Nenhum início pula etapa. O estabelecimento (2 séries) vem antes da progressão em todos. A qualidade entra sempre na semana 4, depois de 3 semanas fáceis. Os portões contam semanas do motor, não dias de calendário.
- **Força de pernas na véspera de qualidade.**
  - O #178 não cria esse padrão. Com PM/AM, ele já existe no plano da segunda: são os 35 h fictícios, padrão C5 do #147. Os inícios em qua, sáb e dom repetem o padrão; o de terça o atenua (Full B); o de quinta o evita.
  - Com turno `""` (#147 B), nenhum início tem força de pernas na véspera de qualidade ou de longão.
  - O que sobra é o custo da força de pernas em dias seguidos, que já está na condição 2 do #147 e é PLAUSIBLE_BUT_UNCERTAIN. Não é limite de segurança.
- **Segurança.** Elegibilidade, sinais de alerta e os limites do motor não mudam: início antes de `asOf` é recusado, e prova a menos de 7 dias também.

**Veredito (a): ACEITO**, com duas condições:
1. A regressão da D2 (#147) precisa rodar com inícios girados (ter, qua, qui, sáb, dom), além da segunda. A escolha de arranjo do motor depende do deslocamento do início.
2. A UI não pode anunciar a semana 1 como "mais leve" nem "mais curta". A dose é a de uma semana inteira.

## (b) Alinhar as semanas ao calendário (CCP) ou manter 7 dias a partir do início?

**Manter 7 dias a partir do início.** Não há ganho esportivo que justifique um CCP.

- **Por que a semana de 7 dias preserva tudo.** A unidade de progressão é "um passo a cada 7 dias", e ela fica preservada. Com isso, a semana 1 tem a dose completa, sem aglomerar sessões, e os portões (estabelecimento, semanas fáceis antes da qualidade, consolidação a cada 4 semanas) contam semanas inteiras.
- **Riscos de uma semana parcial "de hoje a domingo":**
  - Para manter a dose da semana, seria preciso comprimir as sessões em menos dias, o que aumenta a densidade (C1 e C3).
  - A alternativa é cortar sessões. Mas aí uma semana parcial contaria como semana executada nos portões, e a progressão andaria antes de uma exposição completa.
- **Classificação pela regra 14.** Alinhar ao calendário é preferência de experiência (categoria 4), não necessidade esportiva.
- **Se o fundador ainda quiser o alinhamento ao calendário,** o CCP precisa de três condições, revisadas pelo SSCTR:
  - a semana parcial nunca fica mais densa que uma semana cheia;
  - ela não conta como semana executada para estabelecimento, qualidade ou consolidação;
  - o longão e a qualidade dela respeitam as mesmas véspera e intervalos.
- **Texto do Figma.** A promessa "semana mais curta, de hoje a domingo" deve sair; a UX reescreve. Do ponto de vista científico, basta dizer quando começa a primeira semana do atleta. A UI pode mostrar o calendário normal, desde que a semana do plano não seja apresentada como mais curta ou mais leve.

## Registro

- **Revalidação humana.** Não aprovei dose ou regra nova, então não há item na fila. As condições entram na D2 do #147, que terá a dela.
- **Clínico.** Nenhum item é CLINICAL_HUMAN_REQUIRED.
- **Confiança.** MODERADA. O replay usa um único golden e um atleta com exposição conhecida.
- **Revisão de novo.** Na revisão da D2, se surgir um CCP de semana pelo calendário, ou se o motor deixar de ancorar a semana 1 na exposição recente. No máximo até 2027-06-01. Dono: Chief.
