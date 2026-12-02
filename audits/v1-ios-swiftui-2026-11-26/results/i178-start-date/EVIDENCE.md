# i178-start-date — #178 (11b Quando começar) e #175 A (antes do início), frente C

Gates após as correções da QRE do #187 (código `3df90790`), simulador RepMile-C-3 (iOS 27.2), 02/12:
- RepMileUI unit: 378/378 (`OnboardingStartTests` 15, `TodayPlanStartTests` 9).
- `sim.sh all --sim RepMile-C-3` (caminho absoluto, com vaga da máquina): build + launch + testes 124/124 (`sim-manifest.json`,
  `test-summary.json`), incl. `StartDateUITests` (11 → 11b → 29 → 31 → 34 → Hoje para Hoje, Próxima segunda-feira e Escolher data),
  o #160 antes da semana 1 atrás do `PreStartSafetyGate` e o caso lesão = sim.
- Antes: `c30e97a1` 123/123 (01/12); `11a27cad` StartDateUITests 3/3 (texto da próxima segunda).
- `copy.psv` sincronizado com as tabelas publicadas (29 chaves `privacy.*`/`profile.*` que faltavam; 14 `profile.*` aposentadas pelo #183
  retiradas) e regenerado com `gen_strings.py`: as três `Localizable.strings` têm as mesmas 1131 chaves com os mesmos valores (só a ordem
  mudou), e `PendingTranslation` é o mesmo conjunto.
- `guard.mjs --base origin/claude/v1-ios-swiftui`: 0 exigem aprovação · 0 proibidos. `swift-size.mjs`: 0 acima do limite.
- Composição de fixture da frente C (capturas do motor real); a jornada com a composição real fica para a passagem pós-integração (regra 12).

## Motor real (somente leitura)
`scratch/i178-start-date-replay.mjs` (saída em `replay-output.txt`, 32/32):
- O motor data cada sessão em `startDate + semana×7 + day`: `day` conta a partir do início, não de segunda. Sem tradução, um início
  na terça colocaria as corridas de terça/quinta em quarta/sexta. O app envia os dias da semana do atleta contados a partir do início
  (`OnboardingDraft.engineDay`; segunda = identidade, nada muda para quem começa na segunda).
- Com a tradução: hoje (terça), quarta (dia duplo), quinta, sábado (dia do longão), domingo, +28, virada de mês e de ano, fusos UTC−10,
  UTC−3 e UTC+9: semana 1 começa no dia escolhido, nenhuma sessão antes do início, as 7 sessões nos dias da semana escolhidos, prescrição
  da semana 1 idêntica à de um início na segunda (só a ordem A/B/C dos modelos de força acompanha os dias).
- A semana 1 é sempre uma semana cheia de 7 dias a partir do início: o motor não faz "semana mais curta, de hoje a domingo".
- Limites do motor mantidos no app: `startDate >= asOf`; 5/10 km e meia a pelo menos 7 dias e dentro de `weeks×7`; nunca no dia da prova.

Capturas do motor real: `ios/Packages/RepMileUI/Captures/i178-today-*` (Hoje, terça 1 dez) e `i178-thu-*` (quinta 3 dez escolhida na terça).

## Screenshots (`screenshots/`, meia resolução, SHA256SUMS; nó canônico no nome)
11 836-546 · 11b 1789-2706 nada escolhido · 1789-2814 Hoje / Próxima segunda · 1789-3124 calendário no mês do limite · 1789-2920 dia
escolhido · 31 1789-3328 / 837-1144 · 34 1789-3429 / 837-1239 · Hoje 1791-5105 começou hoje · 1791-4888 antes do início (segunda,
quinta, sem "Algo mudou" com o gate fechado) · treino antes do início sem começar nem mudar · atrás do gate: 1791-7728 relato não guardado
(sem sinal, com sinal) e lesão = sim (nunca "nenhum sinal").
O texto do erro de carregamento (577-2074) é provado por teste unitário (pt-BR, en, es sem "conexão/servidor").
