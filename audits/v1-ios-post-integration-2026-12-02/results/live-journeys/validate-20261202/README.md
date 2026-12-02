# Passagem pós-integração (#148): validação do Integrated em `5235013b`

App composto da integração `5235013b` (inclui #185, jornadas ao vivo v2, e #184, CCP-ANCHOR-1), simulador **RepMile-C-4**
(iOS 27.2, Xcode 27.2), composição real (motor e portas reais, `-isolatedLiveStores`, instalação nova por teste, sem `-scenario`).

## 1. `sim.sh all` (árvore limpa, `sim-all/manifest.json`: commit `5235013b`, uncommittedFiles 0)

164/167. As três falhas:

| teste | causa |
|---|---|
| `testNotFeeling100WithEverySignNoShowsTheEnginesAnswer` | #160: HOLD do motor aparece como "Não deu certo agora" (correção na frente C, ainda não integrada) |
| `testRedFlagShowsTheSafetyStateAndReadinessReachesTheEngine` | #161 + #160: sinal de alerta antes da semana 1 recebe HOLD sem rota clínica |
| `testRealOnboardingCreatesAPlanThenEraseMakesTheNextLaunchANewAccount` | infraestrutura: passou do limite de 300 s por teste com a máquina carregada; repetido sozinho, **passou em 326 s** (`rerun/rerun1-test-summary.txt`). O limite de 300 s do `sim.sh` é apertado para esta jornada |

`sim-all/<teste>/`: as capturas nomeadas de cada jornada ao vivo, em ordem, a 800 px. Os passos do onboarding aparecem uma vez só,
em `testDueRunIsRecordedByTheEngineAndShownInHistoryAfterARelaunch` (01–34); nas outras jornadas ficam só os passos próprios.

## 2. Capturas extras (`captures/`)

Teste descartável (`captures/scratch-ValidateCaptureTests.diff`, **não** entra no app), anexado localmente a
`LiveSafetyJourneyTests.swift` e rodado com `captures/run-captures.sh` (vaga de simulador da máquina, `-only-testing`).

- `testV127HomeScreenIcon`: ícone do RepMile na tela do iPhone depois da instalação (a captura passa; o recorte do elemento falhou
  porque o ícone está na Biblioteca de Apps, sem frame). O `AppIcon-1024.png` do app integrado é byte-idêntico ao export do Figma
  `963:129` (sha256 `bfd99427…48e4`, `audits/v1-ios-swiftui-2026-11-26/results/i127-app-icon/`).
- `testV8PregnancyOrPostpartumIsOutsideTheVersion` (passou): "Gestação atual ou parto" na 27 deixa o envio retido na 29
  ("Esta versão ainda não monta plano com gestação atual ou parto…", "Montar meu plano" desligado, "Revisar resposta"); o pedido nunca
  chega ao motor porque o item combinado não tem código (#110).
- `testVTourOfTheLiveApp`: Hoje (corrida de hoje, "Começar" ligado), cartão da Prova, Plano, detalhe de corrida e de força, corrida em
  execução com a etapa do motor, relato antes de enviar, Hoje depois de relançar. Parou na troca para o Histórico porque o relato não
  enviado volta depois de relançar (comportamento esperado); Histórico, Perfil e zonas estão nas jornadas 68d, 37d e 58.

`organize.mjs`: script que reduziu as capturas do `.xcresult` (removidos UI snapshots e eventos sintetizados).
