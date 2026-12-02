# SSCTR: aviso urgente antes do início (PR #188, frente C)

Agente SSCTR-1.0.0, constituição SSCTR-CONST-1.0.0, 2026-12-02. É uma revisão de software com contexto independente. Não houve revisão humana, nem clínica, nem validação empírica. Autoridade: PROVISIONAL_INTERNAL_DOMAIN_AUTHORITY. O texto clínico continua INTERIM (pendente #87/G04).

**O que foi revisado (somente leitura):** o worktree `myapp-v1-c-i147`, código em `d4afab7a`. O head `9d79fee8` só acrescenta evidência e não muda nada em `ios/`. Arquivos:

- `RunReportView.swift:83-85,121-131,162-172`
- `HistoryDetail.swift:24,73-104`
- `UrgentCareBanner.swift:121-139`
- `SafetyComponents.swift:51-91`
- `HistoryCorrectionViewModel.swift:117-120`
- `Copy/copy.psv`
- `CoachingCore/src/v1-f08.mjs:33-59`

**Literatura:** nenhuma busca foi feita, porque nenhuma conclusão depende de uma afirmação científica nova. A decisão se apoia em duas bases:

- a paridade com o mapa sinal → nível que o motor já usa (`URGENT_SIGNS` = W2 peito, W3 falta de ar em repouso, W4 coração disparado em repouso, W5 desmaio/tontura, X1 sintoma cardiorrespiratório no exercício; `guidanceOf`);
- a regra SSCTR-05: o desconhecido é ASK, não doença presumida.

Não sobe à categoria de urgente quem não marcou um sinal urgente. Também não se rebaixa um sinal urgente que ainda não foi perguntado. Isso é OUT_OF_SCOPE_CLINICAL e segue a opção conservadora.

Esta decisão não tem impacto prescritivo, pois nenhuma dose ou treino muda. Por isso não gera item na fila de revalidação humana.

## Q1: um "Sim" à pergunta ampla deve levar ao aviso urgente? **CHANGES_NEEDED**

A pergunta "Parou ou sentiu algo fora do normal?" (`report.symptomQuestion`) não diz qual sinal houve. Quem parou para amarrar o tênis responde "Sim", e hoje recebe o aviso "Urgente / Pare agora e procure atendimento médico urgente", com anúncio de alta prioridade. Depois do início, o mesmo "Sim" abre "Não estou 100%". Lá o nível urgente só aparece para W2–W5 e X1, e "não" a todos os sinais mantém o plano.

Antes do início, portanto, uma resposta vaga recebe um nível mais alto do que qualquer sinal específico fora da lista urgente, como inchaço ou dor nova. Isso é desproporcional. Também gasta o peso do aviso urgente, que precisa continuar significando algo.

A alternativa (a) sozinha também não serve. Se a mensagem condicional ("se for forte ou não passar…") fosse dada sem perguntar nada, ela rebaixaria quem teve dor no peito ou desmaio no exercício e já melhorou. Esse caso continua sendo de procurar atendimento: é o limite clínico, que não se flexibiliza. Antes do início o app não sabe distinguir os dois casos, então precisa perguntar.

**Condições:**

- **C1. Perguntar no próprio relatório.** Antes do início, com o gate fechado (`!PlanStart.changesOpen`), um "Sim" não mostra o aviso urgente direto. Logo abaixo da pergunta aparecem as linhas sim/não dos 5 sinais de `URGENT_SIGNS`, com o controle `YesNo` e a copy que já existe, na ordem do motor: `sign.chestPainPressureOrTightness`, `sign.breathlessAtRest`, `sign.palpitationsAtRest`, `sign.faintingOrDizziness`, `sign.breathlessChestDizzyOrRacingWithExercise`. Nada de copy nova e nada de subconjunto escolhido pelo app.
  - Qualquer "sim": `PreStartUrgentNotice` exatamente como está hoje (rótulo, texto e anúncio). Esta resposta nunca é enfraquecida.
  - Todos "não": só uma linha neutra, `hold.urgent.title.interim` + `hold.urgent.body.interim` ("Se for forte ou não passar, ligue para o número de emergência local. O app não faz diagnóstico."). Sem o rótulo "Urgente", sem contorno de alerta e sem anúncio.
  - Sem resposta não conta como "não" (#68): "Salvar" fica desligado até as 5 linhas serem respondidas, como já acontece com `report.symptomRequired` e com a elegibilidade.
- **C2. Nada é enviado nem afirmado.** Essas respostas ficam só na tela, porque o motor ainda não as roteia antes do início (#161). O "Sim" amplo continua indo com o relatório, como hoje, e nenhum texto fala do plano. Quando o #161 for integrado e o gate abrir, este ramo é removido e o "Sim" volta a abrir "Não estou 100%".
- **C3. O mesmo vale para a triagem pendente.** O botão "Responder à triagem" (`state.screenRequired.action`), no relatório e no histórico, abre as mesmas 5 linhas antes do início. Ele não pode mostrar o aviso urgente direto, porque o botão promete uma triagem.
- **C4. Corrigir um toque errado.** O aviso acompanha as linhas de sinal, não fica preso a um estado. Hoje `preStartUrgent` nunca volta a `false`. Trocar o "Sim" amplo por "Não" esconde as linhas, mas só quando nenhum sinal urgente foi marcado "sim". Um sinal urgente marcado só some quando o próprio sinal for mudado para "não" (SSCTR #68 C5).
- **C5. Se Product/UX recusar as linhas.** O comportamento de hoje (aviso urgente para todo "Sim") é o fallback aceitável, porque é seguro. Ele fica registrado como restrição temporária excessivamente conservadora (regra 14, classe 5, para quem não teve sinal). A mensagem condicional sem pergunta não é aceitável.

**Bloqueio:** a pendência é de proporcionalidade, não de segurança, porque o estado atual erra para o lado seguro e não bloqueia o merge por segurança. C1–C4 devem estar prontas antes de REAL_ATHLETE_READY. Se entram no #188 ou num PR seguinte, quem decide é o Chief.

## Q2: o banner de avaliação profissional e o aviso urgente juntos (`HistoryDetail.swift:78-82`)? **CHANGES_NEEDED**

`signUndelivered` só fica verdadeiro quando há uma flag de elegibilidade marcada "sim" (dor, lesão, doença…) que não foi entregue (`HistoryCorrectionViewModel.swift:120`). Para esse caso, o nível do motor é avaliação profissional, não urgência. Mostrar os dois cartões traz duas instruções diferentes ao mesmo tempo e sobe o nível acima do que a pessoa respondeu.

- **C6.** O banner de avaliação profissional vence: tire `PreStartUrgentNotice` do ramo `signUndelivered`. Antes do início fica só o banner, sem botão. Depois do início, o botão "Não estou 100%" continua.
- **C7. Regra geral.** Nunca mostrar dois níveis de orientação ao mesmo tempo. O nível mais alto realmente respondido vence: urgente só por um sinal urgente marcado "sim" (C1/C3); senão, o nível do motor ou da flag.

## Q3: outros pontos de segurança. **ACCEPT_WITH_CONDITIONS**

- **C8 (verificação do QRE).** Antes do início, um relatório de corrida não planejada com uma flag de elegibilidade "sim" no formulário do próprio relatório precisa ter rota clínica (`ClinicalRouteBanner`). Se o motor não devolver rota antes do início (#161 C1a ainda não integrado), o relatório deve mostrar o banner de avaliação profissional, igual ao `signUndelivered` do histórico, e não ficar só em "Salvo".
- **Observação (pré-existente, fora do #188).** O texto `state.blocked.body.interim.reportNotKept`, mostrado para uma flag não entregue, diz "Enquanto ele valer, não há treino planejado". Isso afirma um estado do plano que o motor não registrou. Encaminhar para QRE/Product.
- **O que está certo e deve ser mantido:** o relatório continua salvo; nada é enviado por causa do aviso; "Não estou 100%" nunca abre com o gate fechado; o texto usado é o interino existente, sem diagnóstico; o aviso urgente é um cabeçalho de VoiceOver e é anunciado.

## Classificação pela regra 14

| Item | Classe |
|---|---|
| Sinal urgente → atendimento urgente, sem gate aberto para "Não estou 100%" | 1, segurança, não flexível |
| Não presumir "não" sem resposta | 1 |
| Perguntar os 5 sinais em vez de alarmar todo "Sim" | 4, experiência entre alternativas seguras; flexibilização a favor da experiência, segura porque o sinal urgente continua coberto |
| Aviso urgente para todo "Sim" (estado atual) | 5 para quem não teve sinal; aceitável só como fallback temporário (C5) |

**Reavaliar quando:** o #161 for integrado ou o gate abrir; o texto clínico de G04/#87 mudar; `URGENT_SIGNS` mudar; ou houver evento adverso.
