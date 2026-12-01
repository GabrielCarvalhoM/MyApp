# Quality gates

Três camadas, cada uma dizendo o que prova e o que não prova.

## 1. CI portátil — GitHub Actions (`.github/workflows/v1-ci.yml`)

Roda em todo push para `claude/v1-**` e em todo PR. Check obrigatório único: o **status de commit `CI`**, publicado pelo job agregador `CI gates`
no head do PR (só em execuções `pull_request`; push e execução manual reportam pelo job). Um status guarda só o valor mais recente; um check run não serviria, porque
o GitHub exige que **todos** os check runs com o nome exigido no commit passem, e as execuções anteriores ao rótulo nunca passariam.

| Job | Runner | O que roda | Por quê |
|---|---|---|---|
| Repository integrity and ownership | ubuntu | actionlint · tag da fundação no lugar (`065178f`) · testes de `tools/orchestration` · `guard.mjs` (contrato §10) · gitleaks nos commits novos | estrutura, ownership, segredos |
| CoachingCore (npm test) | ubuntu | `npm ci --ignore-scripts` + `npm test` com **histórico completo** (`fetch-depth: 0`) | a suíte oficial (1952 ativos + 53 históricos contabilizados); a prova de "escrito uma vez" do registro histórico exige o histórico inteiro (HISTORICAL_TEST_POLICY §4) |
| Swift packages (macOS) | macos-latest | `swift test` de IntegrationContracts e CoachingPresentation com **0 testes pulados**; pacotes das frentes: `swift build --build-tests`, ou `xcodebuild build` para o simulador genérico quando o pacote é só iOS (ex.: RepMileUI); detecção do app shell | contratos compartilhados; os testes chamam `node` e dariam `XCTSkip` sem ele — sem Node o `swift test` termina com exit 0 e 2 testes pulados (provado em 26/11), por isso o gate falha em qualquer skip |

Nada é condicional por caminho: os três jobs são baratos (repositório público: minutos gratuitos) e cada push deve provar o CoachingCore.

**Segurança do CI:** token `contents: read` (o job `CI gates` tem só `statuses: write` + `pull-requests: read`, sem checkout),
`persist-credentials: false`, actions fixadas por SHA, ferramentas com checksum, nenhum
segredo, nenhum Keychain, nenhuma assinatura, nunca `pull_request_target`. **Nenhum runner self-hosted**: o repositório é público e
um PR de fork executaria código no Mac mini, que tem o iPhone, o Keychain e dados reais de saúde.

**O guard (contrato §10)** — endurecido pela revisão independente R1:
- Em PR, o guard roda **a partir do commit base** do PR (o PR não reescreve as regras pelas quais é julgado) e mede o **head do PR**, não o merge com o alvo.
- A base do diff é a tag mais nova de uma **lista fechada** (`BASE_TAGS` em `lib/ownership.mjs`); criar outra tag `v1-abc-*` não muda a base.
- Diff com `-z` e `core.quotePath=false`: caminhos com acento são classificados como os outros.
- **Falha fechada:** branch sem papel na matriz, ou PR de fork (nome de branch não confiável), precisa de aprovação para tocar qualquer caminho que o contrato atribui e para mudar qualquer arquivo existente; só pode acrescentar arquivos novos fora da matriz. Instruções e infraestrutura de agentes (`.claude/`, `.agents/`, `tools/agent-runtime/`) contam como governança. Audits existentes (diretórios e arquivos de `audits/`) não aceitam mudança nem arquivo novo.
- **Aprovação** (`governance:approved`) vale só na execução disparada pela aplicação do rótulo, e só para o **commit head** daquele
  momento (o status vai para esse SHA); um commit novo exige reaplicar o rótulo depois dele. Aprovar = aplicar o rótulo **por último**,
  após a decisão (contrato §11 ou emenda).
- **Revogação:** toda execução que roda os gates começa pondo `CI` em `pending` no head (job `CI pending`, só `statuses: write`, sem
  checkout, com 5 tentativas); assim uma execução que revoga e é cancelada, não termina ou não consegue publicar o resultado deixa o PR
  bloqueado. Resíduo: se nem o `pending` conseguir ser publicado (API do GitHub fora nas 5 tentativas), o job falha e nada é publicado,
  então o valor anterior de `CI` permanece; confira o job `CI pending` antes de um merge depois de remover o rótulo. Rodam os gates (e revogam, por rodar sem o rótulo): push de commit, abrir/reabrir, sair de rascunho, remover o rótulo e
  trocar a base do PR (`edited` com mudança de base). Não rodam nada nem cancelam a execução em curso: eventos de **outros** rótulos e
  edição de título/corpo. Exceção exata: re-executar a execução original do rótulo, no mesmo SHA e com o rótulo ainda no PR, volta a
  publicar sucesso (conteúdo idêntico ao aprovado); sem o rótulo ou com o head mudado, a re-execução publica falha (conferência pela
  API antes de qualquer sucesso).
- Sem o rótulo, o guard classifica o resultado (`tools/orchestration/ci-gate.mjs`, sobre o `--json` do guard da base): só-APPROVAL
  deixa os outros gates rodarem e o status falha com "Needs governance:approved…"; FORBIDDEN, erro do guard ou saída ilegível falham o
  job (fechado). Fork não pode aplicar rótulo nem publicar status (token só leitura), e PR cuja origem não é este repositório conta
  como fork. PRs abertos antes desta mudança ainda carregam check runs `CI` antigos no head; um commit novo (merge da integração) os
  libera.
- **O que o GitHub impõe de fato (auditoria de 01/12; repositório público de conta pessoal, GitHub Free):** ruleset de branch com PR +
  check `CI` exigido (hoje `CI@any`, origem não fixada), sem force-push/exclusão. **Não** existe ruleset de push por caminho de arquivo
  neste plano (é recurso de repositórios privados/internos em planos pagos). Os agentes usam a identidade do fundador (token com `repo` e
  `workflow`): **tecnicamente** podem aplicar o rótulo, publicar um workflow e postar status; hoje isso é barrado só pelas regras dos
  agentes, não pelo GitHub.
- **Passos do fundador** (não feitos por agente), nesta ordem:
  1. **Antes do merge deste PR:** fixar a origem do check `CI` exigido no app GitHub Actions (`integration_id` 15368). Sem isso, um status
     `CI` postado com token pessoal satisfaria o ruleset. Teste negativo depois de fixar: um `CI`=success postado com token pessoal não
     libera o merge.
  2. **Identidade própria dos agentes (#29, PR #133):** GitHub App **sem** permissão `workflows` nem `administration`. É a mitigação no
     plano Free para o que o ruleset de push faria: o app não consegue criar nem alterar `.github/workflows/**`, então não consegue fabricar
     um `CI` pelo Actions; e o rótulo aplicado pelo app deixa de valer como o do fundador.
  3. Depois do 2: exigir revisão de code owner na integração (com identidade compartilhada é impossível: o autor do PR não aprova o próprio).
- **Risco residual até o passo 2:** quem tem o token do fundador (inclusive os agentes) consegue contornar o rótulo e o `CI`. Não há
  equivalência fingida: o controle hoje é comportamental.
- Limite que o repositório não resolve sozinho: o arquivo do workflow vem do próprio PR (comportamento do GitHub). A defesa é a revisão exigida de code owner (`.github/CODEOWNERS`) no ruleset da branch de integração (§4).

## 2. Gate nativo — Mac mini (Xcode do Mac mini, simulador)

O Xcode dos runners hospedados não é o do Mac mini (Xcode 27.2 / iOS 27.2 aqui); o build do app e os testes de UI rodam localmente.

```bash
tools/orchestration/swift-packages.sh --fronts=test   # inclui os testes dos pacotes das frentes
tools/orchestration/sim.sh doctor                     # projeto, schemes, simulador, sem mudar nada
tools/orchestration/sim.sh all [--sim "iPhone 18 Pro"] [--locale en_US] [--appearance dark] [--content-size extra-extra-extra-large]
```

`sim.sh` descobre o projeto (`ios/*.xcworkspace`, senão `ios/App/RepMile.xcodeproj`) e o scheme, escolhe um simulador disponível, usa
`ios/.build/DerivedData-<A|B|C|INT>`, constrói, instala, abre, confere que o app continua vivo, captura log e screenshot, roda
XCTest/XCUITest num `.xcresult` e resume as falhas. O bundle id vem do `Info.plist` construído, nunca é suposto. Evidência em
`ios/.build/sim-runs/<data>/manifest.json` (`target: simulator`, commit, simulador, runtime, Xcode, hash de cada screenshot). Sem app
shell: `WAITING_FOR_APP_SHELL`, exit 3, nada é construído. Para guardar evidência num relatório, copie a pasta para o `results/` da
sua frente.

## 2b. Fidelidade ao Figma (gate visual obrigatório, fundador 27/11)

Compilar, passar nos testes e integrar não tornam uma tela concluída. Estados independentes no quadro: Status (implementado / em revisão /
integrado), Validação (onde o comportamento foi observado), **Figma** (`NOT_VERIFIED · MATCH · MISMATCH · APPROVED_DEVIATION`) e
**Produto** (só o fundador aprova). Uma issue visual só vira Verified com Figma = MATCH ou APPROVED_DEVIATION (o `board.mjs` recusa).
`APPROVED_DEVIATION` exige aprovação explícita do fundador registrada na issue. Matriz única: [specs/v1/FIGMA_MATRIX.md](../../specs/v1/FIGMA_MATRIX.md).

**Antes de implementar uma tela:** nó exato do Figma · variante/estado esperado · spec funcional · contratos de dados · critérios de
aceite visual · estados de carregamento, erro, vazio e bloqueio · dependências indisponíveis identificadas. Sem isso a tarefa não é Ready.

**Depois de implementar:** build no simulador · tela executada no estado da referência (`sim.sh run --arg -scenario … --arg -route …`)
· screenshot real · comparação com o nó (`visual.mjs`) · diferenças registradas · correção · revisão independente pelo `visual-ux-reviewer`
(compara a tela renderizada, não o código) · revalidação · evidência na issue. Nada de screenshot fabricada ou mockup no lugar da captura;
sem referência confiável, `NOT_VERIFIED`. Vale retroativamente para tudo que a frente C já entregou.

## 3. iPhone físico

**Simulador é o padrão** (decisão do fundador, 26/11): build, unit, XCUITest, validação visual e integração rodam no iOS Simulator. O iPhone
físico só entra em **checkpoints de hardware agrupados**, pedidos ao fundador nesse momento (lista viva: `specs/v1/CONTINUITY.md` →
"Checkpoint de hardware"). Teste de aparelho não executado nunca conta como aprovado: o campo Validação fica em "Simulador".


Só por `tools/device-lock/with-device.sh <coachinghost|healthkit|swiftui|integration> [--wait] -- <comando>` (exit 75 = em uso). Os
scripts de orquestração nunca falam com o aparelho. Evidência do aparelho é marcada `target: device` e nunca somada à do simulador.
Dados reais de saúde: só contagens em log, nada no repositório.

## 4. Proteções no GitHub

Ativas (reversíveis, sem checks exigidos): rulesets que **bloqueiam force-push e exclusão** em `claude/v1-*` e nas tags `v1-*`
(preservam o histórico que o registro histórico do CoachingCore e a tag da fundação pressupõem). Recomendadas, não ativadas:

| Branch | Recomendação | Quando |
|---|---|---|
| `claude/v1-ios-integration` | **ativo desde 26/11** (ruleset 28186277): PR + check `CI` exigidos, sem force-push/exclusão. Revisão de code owner **não** exigida enquanto #29 (mesma identidade) estiver aberto | — |
| release (`release/v1*`) | exigir `CI`, PR e revisão; bloquear push direto | ao criar a primeira release |
| branch padrão | decidir com o fundador (hoje é `r7/decision-authority-closure-base`; não existe `main`) | issue O1 |

## 5. O que nenhum gate prova

CI verde não prova fidelidade visual ([VISUAL_VALIDATION.md](VISUAL_VALIDATION.md)), nem comportamento no iPhone, nem prontidão para
atletas reais (`REAL_ATHLETE_READY = NO`). `npm test` não prova os testes históricos nas suas versões (`npm run test:historical`).

## 6. Lacunas conhecidas

- `tools/agent-runtime`: 74/75 na base (falha "a hook planted in the repository…"); fora do CI até a issue O2.
- O runner `macos-latest` muda de imagem com o tempo; o job imprime `xcodebuild -version`. Fixe a imagem se uma mudança quebrar o build.
