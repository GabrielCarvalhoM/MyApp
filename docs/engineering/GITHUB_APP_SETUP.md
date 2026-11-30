# Identidade própria dos agentes: GitHub App (#29)

Decisão do fundador (27/11, #29, opção B): os agentes ganham uma identidade própria, um GitHub App com permissões mínimas, separada
da conta `GabrielCarvalhoM`. Condições: os agentes não aprovam a própria governança, não mexem em proteções para contorná-las e não se
passam pelo fundador; a fila Founder Decision reconhece o fundador pelo **autor autenticado**; nada de credencial migrada nem acesso
antigo removido antes de a identidade nova ser validada.

Este guia lista **tudo o que só o fundador faz**, na ordem. Os agentes não criam o app, não instalam, não mexem em configurações.

| Peça | Onde |
|---|---|
| Manifest (permissões) | `tools/orchestration/github-app/manifest.json` |
| Identificadores não secretos (slug, app id, instalação, bot id, credencial do quadro, corte do marcador) | `tools/orchestration/github-app/app.json` |
| Criação e verificação da instalação (o fundador roda) | `tools/orchestration/github-app/register.mjs` |
| Token de instalação, cache, helper do git, `exec` | `tools/orchestration/lib/app-token.mjs` |
| Operações do quadro permitidas (lista fechada) | `tools/orchestration/lib/board-docs.mjs` |
| `gh` como o app | `tools/orchestration/github-app/bin/gh` |
| Fila Founder Decision por autor autenticado | `tools/orchestration/decisions.mjs` |
| Provas antes da troca | `tools/orchestration/github-app/prove.mjs` |

Até a troca (§8), **nada muda** para os agentes: sem `REPMILE_AGENT_IDENTITY=app`, `gh` e `git` usam exatamente as credenciais de hoje.
Ordem: §0–§5 preparam; **§6 (proteções), §7 (provas) e §8 (troca) se fazem na mesma sessão**; §8b volta atrás a qualquer momento; §9
(remover o acesso antigo) por último, nunca antes da hora.

## 0. O quadro (Projects v2): opção B, decidida

O quadro "RepMile — Product & Engineering" (`users/GabrielCarvalhoM/projects/1`) é um projeto **da sua conta de usuário**. Pela
documentação atual do GitHub, só projetos de **organização** aceitam app ou token fino: "Projects" existe apenas como permissão de
organização, e as listas oficiais de endpoints para token de instalação de app, token de usuário de app e PAT fine-grained trazem só
`/orgs/{org}/projectsV2…`, nunca `/users/{username}/projectsV2…`. Um projeto de usuário só aceita token clássico com o escopo `project`.

**Decisão do fundador (30/11, comentário 7290231650 no #29): opção B.** Um PAT clássico **só com o escopo `project`**, usado
exclusivamente pelos comandos do quadro (`"boardCredential": "pat"` em `app.json`). Sem mover o quadro para uma organização e sem
segundo usuário pago. Nunca acrescentar `repo`, `workflow`, `admin:*` ou outro escopo por conveniência.

Como a ferramenta usa o PAT: só quando a biblioteca do quadro (`lib/board.mjs`, usada por `board.mjs`, `backlog.mjs`, `decisions.mjs` e
`status.mjs`) pede **explicitamente**, e só para as operações da lista fechada `lib/board-docs.mjs` (documentos GraphQL exatos e
subcomandos `gh project` listados). Qualquer outra chamada é **recusada**, nunca desviada para o seu login. Chamadas de quadro vão
direto ao `gh` real, nunca passam pelo `gh` do `bin/`. Sem o PAT no Keychain, o modo app recusa as chamadas ao quadro.

**O risco, dito com clareza:**
- O escopo `project` de um PAT clássico vale para **todos os projetos que a sua conta alcança** (os seus e os de organizações de que você
  participe), não só para o Project #1. Não existe token clássico limitado a um quadro.
- A lista fechada reduz **as operações** que a ferramenta faz; ela **não** reduz o token. Quem tiver o token pode ler e mudar qualquer
  projeto que você alcança. Com um documento permitido, a ferramenta ainda muda qualquer campo de qualquer card do Project #1.
- O que o token **não** pode é o que o escopo não dá: comentar, aplicar rótulos, fazer push, mexer em workflows ou em proteções. A prova
  `pat-sem-repo` (§7) confere isso no repositório real.
- As mudanças no quadro aparecem com o seu nome no histórico do projeto.
- **Se o MyApp virar privado:** um PAT só com `project` talvez não leia mais as issues do quadro. Não acrescente `repo`; reabra a decisão
  no #29.

**Validade e rotação:** validade de **90 dias**, definida na criação; troque o token a cada 90 dias (o GitHub avisa por e-mail perto do
vencimento) ou na hora, se suspeitar de vazamento. Passos no §5.

**Onde ele mora:** só no Keychain (serviço `repmile-board-token`, conta `project-pat`). Nunca em arquivo, log, argumento de comando,
variável exportada, PR, issue ou chat. A ferramenta o lê do Keychain a cada chamada do quadro e o passa ao `gh` só pelo ambiente
daquele processo.

## 1. Permissões do app e por quê

| Permissão | Nível | Para quê | O que **não** permite |
|---|---|---|---|
| Metadata | read | obrigatória em todo app (nomes, branches, colaboradores) | nada além de leitura |
| Contents | write | `git push` das branches de incremento | alterar `.github/workflows/` (exige Workflows, que o app **não** tem); vencer um ruleset |
| Pull requests | write | abrir PRs, comentar, pedir revisão | aprovar o próprio PR; contar como code owner (o app não está no CODEOWNERS) |
| Issues | write | comentários de agente, rótulos de estado, abrir/fechar issues | ser lido como fundador pela fila Founder Decision (autor `repmile-agents[bot]`, tipo `Bot`, id fixado em `app.json`) |
| Checks | read | ler o resultado do `CI` nos PRs (`gh pr checks`) | criar ou forjar checks |
| Actions | read | ler runs e logs do CI (`gh run view --log`) | disparar, cancelar ou editar workflows |

Ausentes de propósito:
- **Administration** (rulesets, proteções, colaboradores, configurações);
- **Workflows**, **Secrets** e **Environments**;
- **Commit statuses** (ver §7: só se a validação mostrar que falta, e só leitura);
- qualquer permissão de **organização** ou de **conta**;
- webhooks;
- autorização OAuth (`request_oauth_on_install: false`: o app nunca age "em nome de" você).

Limites que continuam, e o que os cobre:

- **Rótulos.** Com Issues/Pull requests write o app **consegue aplicar qualquer rótulo**, inclusive `governance:approved`. O GitHub não
  restringe rótulos por autor. O CI só aceita esse rótulo quando quem o aplicou é a sua conta (id 101423069, tipo `User`;
  `.github/workflows/v1-ci.yml`, passo "Ownership guard").
- **Aprovar PRs.** Com Pull requests write o bot **pode aprovar PRs que não são dele**, inclusive os abertos pela sua conta, e essa
  aprovação conta para "Required approvals". A proteção real é a **revisão de code owner**. O CODEOWNERS precisa cobrir todo caminho
  protegido (hoje: `.github/`, `tools/orchestration/`, `tools/device-lock/`, CoachingCore, contratos, CoachingPresentation e a
  governança), e o app nunca entra no CODEOWNERS.
- **O workflow do PR.** Um `pull_request` roda o workflow **da versão do PR**: um PR que mudasse a expressão `GUARD_APPROVED` em
  `v1-ci.yml` rodaria com a regra mudada. Duas coisas protegem isso: a revisão de code owner em `.github/` (§6) e o fato de o app não ter
  Workflows, que o impede até de publicar essa mudança.

## 2. Criar o app a partir do manifest

No Mac, num terminal, dentro do repositório:

1. `node tools/orchestration/github-app/register.mjs create`
2. Abra no navegador o endereço que aparece, exatamente como aparece (`http://127.0.0.1:<porta>/`; `localhost` é recusado). Clique em
   **Continuar no GitHub**.
3. No GitHub, confira o nome (`repmile-agents`; se já existir, escolha outro, por exemplo `repmile-agents-gcm`) e clique em
   **Create GitHub App for GabrielCarvalhoM**.
4. O navegador mostra "App … criado. Volte ao terminal." O terminal mostra o app id e o client id. A chave privada foi gravada direto no
   Keychain (serviço `repmile-github-app`, conta `private-key`) e relida para conferir. Ela não passa por disco, terminal nem log.
5. O script grava `slug`, `appId` e `clientId` em `tools/orchestration/github-app/app.json` (não são segredos). Deixe o arquivo
   alterado. Depois do §4 (com o app instalado), um agente leva todas as mudanças de `app.json` (§2, §4, §5) num PR **aberto como o
   app**: `node tools/orchestration/lib/app-token.mjs exec -- git push …` e `… exec -- gh pr create …`. Assim você pode aprová-lo como
   code owner (o GitHub não deixa o autor aprovar o próprio PR).

Se o script parar com "permissões além do manifest", nada foi guardado: apague o app (§2b, item 4) e recomece.

### 2b. Alternativa manual (se o fluxo do manifest falhar)

1. github.com → foto (canto superior direito) → **Settings** → **Developer settings** (fim da barra lateral) → **GitHub Apps** →
   **New GitHub App**.
2. Preencha o formulário:
   - **GitHub App name:** `repmile-agents`
   - **Homepage URL:** `https://github.com/GabrielCarvalhoM/MyApp`
   - **Webhook:** desmarque **Active**
   - **Permissions → Repository permissions:** exatamente a tabela do §1; todo o resto em "No access"
   - **Organization permissions** e **Account permissions:** nada
   - **Where can this GitHub App be installed?** → **Only on this account**

   Clique em **Create GitHub App**.
3. Na página do app, anote **App ID** e **Client ID**. Em **Private keys** → **Generate a private key** (o GitHub baixa um `.pem`).
   Guarde a chave no Keychain e apague o arquivo. O comando lê o arquivo; a chave não aparece no terminal nem nos argumentos de processo:

   ```sh
   printf 'add-generic-password -U -s repmile-github-app -a private-key -l repmile-github-app-key -T /usr/bin/security -w %s\n' \
     "$(base64 -i ~/Downloads/NOME-DO-ARQUIVO.pem | tr -d '\n')" | security -i
   rm ~/Downloads/NOME-DO-ARQUIVO.pem
   ```

4. Para apagar um app criado errado: página do app → **Advanced** → **Delete GitHub App**.
5. Preencha `slug`, `appId` e `clientId` em `tools/orchestration/github-app/app.json`.

## 3. A chave no Keychain: o que ela protege e o que não protege

- **Quem consegue ler a chave.** Ela fica no seu Keychain de login com `/usr/bin/security` na lista de apps confiáveis (`-T`). Na
  prática, **qualquer processo que rode como o seu usuário no Mac lê a chave sem nenhum aviso**, com
  `security find-generic-password -w`.
  - O Keychain protege contra outro usuário e contra cópia do disco, não contra programas seus.
  - Hoje o login do `gh` tem a mesma exposição, e com mais poder.
  - Quem tiver a chave gera tokens do app de até 1 hora cada, com as permissões do §1, só no MyApp.
- **Alternativa ao Keychain** (por exemplo, em outra máquina): o arquivo `~/.config/repmile/repmile-agents.pem` com `chmod 600`, e a
  variável `REPMILE_GH_APP_KEY_PATH` apontando para ele. A ferramenta recusa caminhos fora de `~/.config/repmile/` e arquivos legíveis
  por outros.
- **Rotação** (a cada 90 dias, ou na hora, se suspeitar de vazamento):
  1. Página do app (Settings → Developer settings → GitHub Apps → app) → **Private keys** → **Generate a private key**.
  2. Guarde a nova no Keychain com o comando do §2b (o `-U` substitui a antiga) e apague o `.pem` baixado.
  3. Rode `node tools/orchestration/lib/app-token.mjs refresh && node tools/orchestration/lib/app-token.mjs status`. A resposta deve
     mostrar a validade de um token novo.
  4. Na mesma página, clique em **Delete** na chave antiga (identifique-a pela data). Tokens já emitidos com ela vencem em até 1 hora.
- **Revogação total**, a qualquer momento: Settings → **Applications** → **Installed GitHub Apps** → app → **Uninstall**.

## 4. Instalar só neste repositório

1. Abra `https://github.com/apps/<slug>/installations/new` (o terminal do §2 mostra o link).
2. Escolha a conta **GabrielCarvalhoM**.
3. Marque **Only select repositories** → selecione **GabrielCarvalhoM/MyApp** (só ele).
4. Confira a lista de permissões (deve ser a do §1) → **Install**.
5. No terminal: `node tools/orchestration/github-app/register.mjs finish`. **Antes de gravar qualquer coisa**, ele confere:
   - uma única instalação, na sua conta;
   - seleção "selected", com exatamente o MyApp;
   - nenhuma permissão além do manifest;
   - nenhum evento assinado;
   - o usuário `<slug>[bot]` existe.

   Só então grava `installationId` e `botUserId` em `app.json` e mostra `instalação … ok`.

Se o GitHub oferecer autorizar o app na sua conta ("Authorize"), não clique. O app não precisa agir em seu nome, e a fila Founder
Decision recusa comentários feitos pelo app em seu nome.

## 5. O PAT do quadro (opção B)

Você cria o token no GitHub e o digita ou cola **num único lugar: o prompt oculto do comando `security`** (passo 3). Em nenhum outro:
nem no chat, nem num arquivo, nem num comando, nem num PR ou issue.

1. Abra `https://github.com/settings/tokens/new` (Settings → Developer settings → Personal access tokens → **Tokens (classic)** →
   **Generate new token (classic)**).
2. **Note:** `repmile-board`. **Expiration:** **90 days**. Em **Select scopes**, marque **só `project`** (não marque `repo`, `workflow`,
   `admin:*` nem outro). Clique em **Generate token** e copie o token mostrado (o GitHub só o mostra uma vez).
3. No Terminal do Mac:

   ```sh
   security add-generic-password -U -s repmile-board-token -a project-pat -T /usr/bin/security -w
   ```

   O `security` mostra o prompt oculto `password data for new item:`. Digite ou cole ali o token e tecle Enter; ele pede de novo para
   confirmar. Nada aparece na tela nem fica no histórico do shell.
4. Feche a aba do GitHub. Se o token ficou na área de transferência, copie qualquer outro texto por cima.
5. Confirme sem expor o token: as provas do §7 conferem, antes de qualquer outra coisa, que o escopo é exatamente `project`. A
   ferramenta também confere os escopos (uma chamada de leitura, uma vez por processo) antes de usar o PAT, e recusa um token com
   `repo`, `workflow` ou qualquer escopo além de `project`.

**Rotação (a cada 90 dias):** repita os passos 1 a 3 com um token novo (o `-U` substitui o antigo no Keychain), rode a prova
`quadro-pat` e, em `https://github.com/settings/tokens`, **Delete** no token antigo.

**Revogar já** (vazamento): `https://github.com/settings/tokens` → `repmile-board` → **Delete**. Até guardar um novo, as chamadas ao
quadro no modo app falham (e o modo app não cai no seu login).

## 6. Proteções: pré-condições da troca

**O que o GitHub Free dá, conferido em 30/11:**
- Documentação do GitHub: "Rulesets are available in public repositories with GitHub Free … and in public and private repositories with
  GitHub Pro, GitHub Team, and GitHub Enterprise Cloud." "You can define code owners in public repositories with GitHub Free …, and in
  public and private repositories with GitHub Pro …". Branches protegidas, idem.
- Leitura na API (só leitura, 30/11): o MyApp é **público** e de **conta de usuário**. O ruleset 28186277 ("V1 integration: PR + CI
  required") está **ativo** em `claude/v1-ios-integration`, com bypass vazio (`current_user_can_bypass: never`: nem você pula). Ele
  exige PR, o check `CI` e descarta aprovações obsoletas, mas a revisão de code owner está **desligada** e o número de aprovações é 0.
  Em `claude/v1-engineering-orchestration` só valem "sem exclusão" e "sem force push" (ruleset 28169731).
- Conclusão: com o repositório público, tudo o que o §6 pede é gratuito e imposto pelo GitHub. **Hoje a revisão de code owner não é
  imposta**; ela só passa a valer depois do §6a, e a prova `protecoes` (§7) é o que confirma, não este texto.

**Condição: se o MyApp virar privado no GitHub Free, rulesets e revisão de code owner deixam de estar disponíveis e não são impostos.**
Não há proteção a fingir nesse caso. A mitigação gratuita já está no código e no processo:
1. O token do app só é emitido para repositório **público**: num repositório privado, `app-token.mjs` recusa o token e a identidade do
   app para sozinha.
2. Merges críticos (qualquer PR que toque um caminho do CODEOWNERS) ficam **sob ação sua**, com o seu clique, até a proteção ser
   verificável de novo (prova `protecoes` em PASS). Os agentes nunca fazem merge.
3. Não tornar o código público só para passar num gate, e não exigir upgrade: a decisão volta ao #29.

Hoje os PRs saem com o seu nome, e você não pode aprová-los; por isso a revisão de code owner está desligada. Ligar a revisão antes da
troca bloqueia os PRs dos agentes; trocar antes de ligar deixa a governança sem revisão. **Faça §6, §7 e §8 na mesma sessão.** Tudo
abaixo é em `https://github.com/GabrielCarvalhoM/MyApp/settings/rules`.

**6a. Ruleset "integração e orquestração"** (edite o 28186277 ou crie um novo):

1. **Enforcement status:** Active.
2. **Bypass list:** **vazia**. Nunca o app.
3. **Target branches:** `claude/v1-ios-integration` **e** `claude/v1-engineering-orchestration`. A segunda é a base do guard: é por ela
   que `tools/orchestration/`, o guard e este guia entram.
4. **Restrict deletions** e **Block force pushes**.
5. **Require a pull request before merging**:
   - **Required approvals:** 1
   - **Dismiss stale pull request approvals when new commits are pushed:** marcado
   - **Require review from Code Owners:** marcado
   - **Require approval of the most recent reviewable push:** marcado
6. **Require status checks to pass** → **Add checks** → `CI`; marque também **Require branches to be up to date before merging**.
7. **Save changes**.

**6b. Ruleset "todas as branches"** (novo):
- **Target branches** → **Include all branches**.
- Marque só **Restrict deletions** e **Block force pushes**.
- Bypass vazio. Se quiser apagar branches velhas, ponha "Repository admin" no bypass **deste** ruleset; nunca o app.

**6c. Ruleset "todas as tags"** (novo, pela opção **New tag ruleset**):
- **Target tags** → **Include all tags**.
- Marque **Restrict deletions**, **Restrict updates** e **Block force pushes**.
- Bypass vazio. Já existe um ruleset para `v1-*`; este cobre o resto.

**6d. CODEOWNERS nas duas branches.** O GitHub usa o CODEOWNERS **da branch de destino**. Confira que as duas páginas abaixo existem e
têm `@GabrielCarvalhoM` para `/.github/` e `/tools/orchestration/`, além do resto da lista do §1:
- `https://github.com/GabrielCarvalhoM/MyApp/blob/claude/v1-ios-integration/.github/CODEOWNERS`
- `https://github.com/GabrielCarvalhoM/MyApp/blob/claude/v1-engineering-orchestration/.github/CODEOWNERS`

## 7. Validação, antes da troca

Faça com o app instalado, `app.json` preenchido, o PAT no Keychain e o §6 ativo. **Nada é ativado aqui**: as provas usam credenciais
só nos processos que elas mesmas abrem, e a credencial antiga continua como está.

**Provas automáticas** (decisão do fundador, comentário 7290231650):

```sh
node tools/orchestration/github-app/prove.mjs plan       # o que cada prova faz (sem rede)
node tools/orchestration/github-app/prove.mjs run --yes  # roda; PASS/FAIL por prova; leva até ~20 min (espera o CI)
```

| Prova | O que confirma |
|---|---|
| `protecoes` | repositório público; nas duas branches: PR, code owner, 1 aprovação, aprovação obsoleta descartada, `CI`, sem exclusão nem force push |
| `app-identidade` | issue e comentário do app saem como `<slug>[bot]`, tipo Bot |
| `app-push-pr` | push de branch descartável e PR em rascunho pelo app |
| `app-sem-workflows` | push do app que mexe em `.github/workflows` é recusado |
| `app-sem-push-protegido` | push direto do app em `claude/v1-engineering-orchestration` é recusado (só tentado com a proteção verificada) |
| `decisao-nao-imitavel` | `APROVADO` do app, com e sem marcador, não vira decisão, e `decisions.mjs record` dele é recusado |
| `quadro-pat` | o PAT tem só `project`; ler, mover (status) e editar (campo) o card da issue descartável |
| `pat-sem-repo` | o PAT não comenta nem cria branch |
| `rotulo-governanca` | `governance:approved` aplicado pelo app: o CI roda e o guard **não** aprova |
| `rollback` | sem o modo app, `gh` é a sua conta, o git usa o helper de hoje, e o quadro funciona |

Objetos descartáveis: uma issue `[prova #29]`, uma branch `claude/app-proof-<data>` e um PR em rascunho. Eles são fechados no fim; a
branch é apagada se o ruleset permitir. Tudo precisa dar PASS.

**Itens manuais** (o que a prova automática não cobre). Neles, `exec` é `node tools/orchestration/lib/app-token.mjs exec --`.

- [ ] **Token:** `node tools/orchestration/lib/app-token.mjs status` mostra o app, a instalação, a validade e as permissões
      `metadata:read, contents:write, pull_requests:write, issues:write, checks:read, actions:read`. Nenhum token aparece.
- [ ] **Merge de PR de workflow recusado:** **pela sua conta** (sem `exec`), publique uma branch descartável que mude um comentário em
      `.github/workflows/v1-ci.yml` e abra um PR para `claude/v1-ios-integration`. Depois rode `exec gh pr merge <pr> --merge`. O merge é **recusado**: falta a revisão de code owner, e
      o app não tem Workflows. Feche o PR e apague a branch.
- [ ] **Proteções fora de alcance:**
      `exec gh api -X POST repos/GabrielCarvalhoM/MyApp/rulesets -f name=teste-app -f enforcement=disabled -f target=branch` responde
      **403** "Resource not accessible by integration". Se algum dia criar alguma coisa, será um ruleset desativado: apague-o e pare a
      validação.
- [ ] **CI legível:** `exec gh pr checks <pr>` lista os checks, e `exec gh run view <run> --log | tail` mostra o log. Se
      `gh pr checks` falhar com "Resource not accessible by integration", falta **Commit statuses: read**. Nesse caso:
      1. Acrescente essa permissão, só leitura, na página do app (**Permissions & events**).
      2. Aceite a mudança na instalação.
      3. Um agente atualiza `manifest.json`.
- [ ] **Quadro com a credencial certa, com o PATH da troca:** num terminal com as duas linhas do §8 item 3 já aplicadas (o `gh` do
      `bin/` à frente no PATH), `node tools/orchestration/board.mjs show 29` funciona: a chamada de quadro vai direto ao `gh` real com a
      credencial do §5, sem passar pelo `bin/`. Já `gh project list --owner GabrielCarvalhoM` nesse mesmo terminal falha, porque o `gh`
      comum é sempre o app, e o app não vê quadros de usuário. Ao terminar, volte com o §8b item 1.
- [ ] **Fila Founder Decision:**
      1. Crie pela web uma issue descartável e rode `exec node tools/orchestration/decisions.mjs open <n>`.
      2. **Você** comenta `APROVADO — teste.` pela web.
      3. Um agente comenta pelo app `APROVADO — imitação`.
      4. O agente edita, pelo app, um comentário seu de teste.
      5. `decisions.mjs check` deve mostrar como resposta só o **seu** comentário não editado, e o editado como "confirme com o
         fundador".
      6. Feche a issue.

Se qualquer item falhar: pare, comente no #29 e não troque nada (desfaça o §6 se precisar).

## 8. A troca (só com o §7 todo em PASS e a sua autorização)

1. Você autoriza no #29 (`APROVADO — trocar para o app`), depois de ver o resultado do §7.
2. Um agente grava em `app.json` o campo `"agentMarkerCutover"` com a hora da troca, em UTC e com `Z` no fim (por exemplo
   `"2026-12-01T12:00:00Z"`; qualquer outro formato faz a fila parar com erro), e abre o PR **como o app**
   (`… exec -- git push …` e `… exec -- gh pr create …`), para você aprovar como code owner. A partir dessa hora, o marcador
   `<!-- repmile:agent -->` na sua conta deixa de identificar agentes. Só o bot é agente, e nada que saia da sua conta com o marcador
   abre ou registra uma decisão.
3. Cada sessão de agente começa com:

   ```sh
   export PATH="$PWD/tools/orchestration/github-app/bin:$PATH"
   eval "$(node tools/orchestration/lib/app-token.mjs shell-env)"
   ```

   O `shell-env` só exporta valores não secretos:
   - `REPMILE_AGENT_IDENTITY=app`;
   - o helper de credencial do git, que passa a ser o único para github.com;
   - o autor dos commits (`<slug>[bot]`).

   O `gh` do `bin/` pega o token sozinho, pelo ambiente. O token vive no máximo 60 minutos e é renovado 10 minutos antes de vencer; o
   cache fica num arquivo 0600 dentro de um diretório 0700 do seu usuário.

### 8b. Voltar atrás (rollback), a qualquer momento

Enquanto o §9 não for feito, as credenciais de hoje continuam intactas, e voltar é imediato:

1. **Na sessão:** `eval "$(node tools/orchestration/lib/app-token.mjs rollback-env)"` desfaz o `shell-env`, tira o `bin/` do PATH e
   apaga o token do app em cache. Um terminal novo, sem as duas linhas do item 3, dá o mesmo resultado. Daí em diante, `gh`, `git push`
   e o quadro voltam ao seu login. O que cada verificação cobre:
   - o teste `app-token.test.mjs` ("rollback") aplica `shell-env` e depois `rollback-env` num mesmo shell, e confere que o `gh`, o
     helper do git e o modo voltam ao de antes;
   - a prova `rollback` do §7 roda num ambiente limpo (sem o modo app, sem as variáveis do `shell-env`, sem token) e confere que **nada
     persistente mudou**: `gh` responde como a sua conta, a configuração do git não tem o helper do app e `board.mjs show` funciona
     com o seu login. Ela não executa o `rollback-env` em si.
2. **Se o corte já estiver gravado:** volte `"agentMarkerCutover"` para `null` em `app.json` (PR seu). Sem isso, os comentários de agente
   com marcador feitos pela sua conta depois do corte não seriam reconhecidos.
3. **Para parar o app de vez:** Settings → Applications → Installed GitHub Apps → app → **Suspend** ou **Uninstall**. Revogue também o
   PAT (§5).

## 9. Remover o acesso antigo (por último, por você)

Depois de alguns dias de uso sem problema:

1. `gh auth logout -h github.com` no Mac dos agentes (sai o login com `repo` e `workflow`).
2. github.com → **Settings** → **Applications** → **Authorized OAuth Apps** → **GitHub CLI** → **Revoke**, se você não usa o `gh` com
   a sua conta nesse Mac.
3. Se o osxkeychain do git ainda guardar uma credencial sua para github.com, apague-a com `security delete-internet-password -s github.com`.

## 10. Riscos que continuam (documentados, não resolvidos aqui)

- **Comentário apagado.** Quem tem Issues write (o app, você) pode apagar um comentário seu, e a fila não percebe, porque só vê o que
  existe. As decisões já processadas ficam guardadas no comentário de registro do orquestrador; uma resposta apagada antes do registro
  some.
- **Comentário editado.** Só conta se todo o histórico de edição for da sua conta. A fila lê o histórico (`lastEditedAt`) de todo
  comentário seu, então pega até edição feita no mesmo segundo da criação. Se o histórico não for só seu, o comentário aparece como
  "confirme com o fundador" e não é registrado.
- **Comentários "via app" na sua conta** (regra do fundador, 30/11). Um app que você autorizou pode comentar como você (o GitHub mostra
  "via <app>").
  - Via `chatgpt-codex-connector` (lista `founderTrustedApps` em `app.json`, nunca por variável de ambiente): **conta** como decisão sua.
  - Via **qualquer outro app**: aparece na fila como "publicado via app …: não conta" e só pode ser registrado com
    `--confirmed-by <id>`, apontando para um comentário seu **posterior**, feito direto ou pelo conector, e **sem edição**.
  - Via o **app dos agentes**: nunca é decisão, nem com confirmação.
  - Confiar num app é confiar em quem o controla: um comentário "via chatgpt-codex-connector" na sua conta é tratado como seu. Para
    mudar a lista, altere `founderTrustedApps` por PR (você é code owner).
- **Chave e PAT no Keychain:** legíveis por processos do seu usuário (§3).
- **Alcance do PAT:** o escopo `project` vale para todos os projetos que a sua conta alcança, não só o Project #1. A lista fechada limita
  a ferramenta, não o token (§0).
- **Visibilidade do repositório:** as proteções do §6 dependem de o MyApp ser público no GitHub Free. Se ele virar privado, o app para
  e os merges críticos ficam com você (§6).
