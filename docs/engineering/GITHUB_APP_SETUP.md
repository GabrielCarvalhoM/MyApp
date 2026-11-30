# Identidade própria dos agentes: GitHub App (#29)

Decisão do fundador (27/11, #29, opção B): os agentes ganham uma identidade própria, um GitHub App com permissões mínimas, separada
da conta `GabrielCarvalhoM`. Condições: os agentes não aprovam a própria governança, não mexem em proteções para contorná-las e não se
passam pelo fundador; a fila Founder Decision reconhece o fundador pelo **autor autenticado**; nada de credencial migrada nem acesso
antigo removido antes de a identidade nova ser validada.

Este guia lista **tudo o que só o fundador faz**, na ordem. Os agentes não criam o app, não instalam, não mexem em configurações.

| Peça | Onde |
|---|---|
| Manifest (permissões) | `tools/orchestration/github-app/manifest.json` |
| Identificadores não secretos (slug, app id, instalação, bot id) | `tools/orchestration/github-app/app.json` |
| Criação e verificação da instalação (o fundador roda) | `tools/orchestration/github-app/register.mjs` |
| Token de instalação, cache, helper do git, `exec` | `tools/orchestration/lib/app-token.mjs` |
| `gh` como o app | `tools/orchestration/github-app/bin/gh` |
| Fila Founder Decision por autor autenticado | `tools/orchestration/decisions.mjs` |

Até o passo 9, **nada muda** para os agentes: sem `REPMILE_AGENT_IDENTITY=app`, `gh` e `git` usam exatamente as credenciais de hoje.

## 0. Antes de começar: o quadro (Projects v2) precisa de uma decisão sua

O quadro "RepMile — Product & Engineering" é um projeto **da sua conta de usuário**. A documentação atual do GitHub só dá acesso a
projetos a apps e tokens finos quando o projeto é **de uma organização**: a permissão "Projects" existe apenas como permissão de
organização, e as listas oficiais de endpoints disponíveis para token de instalação de app, token de usuário de app e PAT fine-grained
trazem só `/orgs/{org}/projectsV2…`, nunca `/users/{username}/projectsV2…`. Um projeto de usuário só aceita token clássico (PAT
clássico ou o login OAuth do `gh`) com o escopo `project`.

Por isso, a ferramenta já separa: com o app ligado, **issues, comentários, rótulos, PRs e push** saem como o app; **chamadas ao quadro**
(`gh project …` e GraphQL de `projectV2`) continuam no login atual do `gh` até você escolher uma opção:

| Opção | Como | A favor | Contra |
|---|---|---|---|
| 1. Manter o quadro no seu login, por enquanto | nada a fazer; é o comportamento atual da ferramenta | zero configuração | o login completo do `gh` (escopos `repo`, `workflow`) continua na máquina dos agentes: o acesso antigo **não pode** ser removido |
| 2. PAT clássico **só com `project`** | gerar um token clássico com o único escopo `project` (o repositório é público, então não precisa de `repo`), guardar no Keychain; a ferramenta passa a usá-lo só nas chamadas do quadro (≈10 linhas, depois da sua escolha) | permite remover o login completo: o token não comenta, não faz push, não mexe em workflows nem em proteções | mudanças no quadro continuam com o seu nome no histórico do projeto; um token clássico expira só quando você define |
| 3. Mover o quadro para uma organização | criar uma organização (gratuita), recriar o quadro nela (`board.mjs setup --apply`), dar ao app a permissão de organização "Projects: read and write" | tudo sai como o app, inclusive o quadro | contraria "nenhuma permissão de organização" do manifest; o vínculo com um repositório de usuário precisa ser confirmado (talvez exija transferir o repositório); migração dos campos e views |

A recomendação técnica é a **opção 2** (menor mudança que permite remover o acesso antigo), mas a escolha é sua. Responda no #29.

## 1. Permissões do app e por quê

| Permissão | Nível | Para quê | O que **não** permite |
|---|---|---|---|
| Metadata | read | obrigatória em todo app (nomes, branches, colaboradores) | nada além de leitura |
| Contents | write | `git push` das branches de incremento | alterar `.github/workflows/` (exige a permissão Workflows, que o app **não** tem); vencer o ruleset |
| Pull requests | write | abrir PRs, comentar, pedir revisão | aprovar o próprio PR (o GitHub não deixa o autor aprovar) nem contar como code owner |
| Issues | write | comentários de agente, rótulos de estado, abrir/fechar issues | ser lido como fundador pela fila Founder Decision (o autor é `repmile-agents[bot]`, tipo `Bot`) |
| Checks | read | ler o resultado do `CI` nos PRs | criar ou forjar checks |
| Actions | read | ler runs e logs do CI | disparar, cancelar ou editar workflows |

Ausentes de propósito: **Administration** (rulesets, proteções, colaboradores, configurações), **Workflows**, **Secrets**,
**Environments**, qualquer permissão de **organização** ou de **conta**, webhooks e autorização OAuth (`request_oauth_on_install: false`:
o app nunca age "em nome de" você).

Limite que continua: com Issues/Pull requests write o app **consegue aplicar qualquer rótulo**, inclusive `governance:approved`. O
GitHub não restringe rótulos por autor. Por isso o CI só aceita esse rótulo quando quem o aplicou é a sua conta (id 101423069, tipo
`User`); um rótulo aplicado pelo app não aprova nada (`.github/workflows/v1-ci.yml`, passo "Ownership guard").

## 2. Criar o app a partir do manifest

No Mac, num terminal, dentro do repositório:

1. `node tools/orchestration/github-app/register.mjs create`
2. Abra no navegador o endereço que aparece (`http://localhost:<porta>/`) e clique em **Continuar no GitHub**.
3. No GitHub, confira o nome (`repmile-agents`; se já existir, escolha outro, por exemplo `repmile-agents-gcm`) e clique em
   **Create GitHub App for GabrielCarvalhoM**.
4. O navegador mostra "App … criado. Volte ao terminal." O terminal mostra o app id e o client id. A chave privada foi gravada
   direto no Keychain (serviço `repmile-github-app`, conta `private-key`); ela não passa por disco, terminal nem log.
5. O script grava `slug`, `appId` e `clientId` em `tools/orchestration/github-app/app.json` (não são segredos). Deixe o arquivo
   alterado; um agente o leva num PR.

Se o script parar com "permissões além do manifest", nada foi guardado: apague o app (passo 2b, item 4) e recomece.

### 2b. Alternativa manual (se o fluxo do manifest falhar)

1. github.com → foto (canto superior direito) → **Settings** → **Developer settings** (fim da barra lateral) → **GitHub Apps** →
   **New GitHub App**.
2. **GitHub App name** `repmile-agents` · **Homepage URL** `https://github.com/GabrielCarvalhoM/MyApp` · em **Webhook**, desmarque
   **Active** · em **Permissions → Repository permissions**, marque exatamente a tabela do item 1 (todo o resto "No access") · nada em
   **Organization permissions** nem **Account permissions** · **Where can this GitHub App be installed?** → **Only on this account** →
   **Create GitHub App**.
3. Na página do app: anote **App ID** e **Client ID**; em **Private keys** → **Generate a private key** (baixa um `.pem`). Guarde no
   Keychain e apague o arquivo (o comando lê o arquivo; a chave não aparece no terminal nem nos argumentos de processo):

   ```sh
   printf 'add-generic-password -U -s repmile-github-app -a private-key -l repmile-github-app-key -T /usr/bin/security -w %s\n' \
     "$(base64 -i ~/Downloads/NOME-DO-ARQUIVO.pem | tr -d '\n')" | security -i
   rm ~/Downloads/NOME-DO-ARQUIVO.pem
   ```

4. Para apagar um app criado errado: página do app → **Advanced** → **Delete GitHub App**.
5. Preencha `slug`, `appId` e `clientId` em `tools/orchestration/github-app/app.json`.

Alternativa ao Keychain (por exemplo, em outra máquina): arquivo `~/.config/repmile/repmile-agents.pem` com `chmod 600`, e
`REPMILE_GH_APP_KEY_PATH` apontando para ele. A ferramenta recusa caminhos fora de `~/.config/repmile/` e arquivos legíveis por
outros usuários.

## 3. Instalar só neste repositório

1. Abra `https://github.com/apps/<slug>/installations/new` (o terminal do passo 2 mostra o link).
2. Escolha a conta **GabrielCarvalhoM**.
3. Marque **Only select repositories** → selecione **GabrielCarvalhoM/MyApp** (só ele).
4. Confira a lista de permissões (deve ser a do item 1) → **Install**.
5. No terminal: `node tools/orchestration/github-app/register.mjs finish`. Ele confere que há uma instalação, que ela vê só o MyApp e
   que as permissões não passam do manifest; grava `installationId` e `botUserId` em `app.json` e mostra `instalação … ok`.

Não clique em "Authorize" se o GitHub oferecer autorizar o app na sua conta: o app não precisa agir em seu nome, e a fila
Founder Decision recusa comentários feitos pelo app em seu nome.

## 4. CODEOWNERS

`.github/CODEOWNERS` já põe `@GabrielCarvalhoM` como dono de `.github/`, `tools/orchestration/`, `tools/device-lock/`, `CoachingCore/`,
`ios/Packages/IntegrationContracts/`, `ios/Packages/CoachingPresentation/` e da governança. O GitHub usa o CODEOWNERS **da branch de
destino** do PR: confira em `https://github.com/GabrielCarvalhoM/MyApp/blob/claude/v1-ios-integration/.github/CODEOWNERS` que essas
linhas estão lá. Nada a fazer se estiverem.

## 5. Validação, antes de qualquer troca

Com o app instalado e `app.json` preenchido, você (ou um agente, a seu pedido) roda num terminal. Cada item precisa passar.

- [ ] **Token:** `node tools/orchestration/lib/app-token.mjs status` mostra o app, a instalação, a validade e as permissões
      `metadata:read, contents:write, pull_requests:write, issues:write, checks:read, actions:read`. Nenhum token aparece.
- [ ] **Comentário de teste:** crie uma issue descartável pela web (por exemplo "Teste #29 — apagar"). Depois:
      `node tools/orchestration/lib/app-token.mjs exec -- gh issue comment <n> -R GabrielCarvalhoM/MyApp --body "teste do app"`.
      O comentário aparece como **`<slug>[bot]`** com o selo "bot", não como você.
- [ ] **Push de teste:** `git switch -c claude/app-identity-test && git commit --allow-empty -m "teste do app (#29)"` e
      `node tools/orchestration/lib/app-token.mjs exec -- git push origin claude/app-identity-test`. O push passa; em
      `https://github.com/GabrielCarvalhoM/MyApp/activity` o push aparece como do app. Apague o branch pela web depois.
- [ ] **Workflows bloqueados:** num branch descartável, altere uma linha de comentário em `.github/workflows/v1-ci.yml`, faça commit e
      `… exec -- git push`. O GitHub **recusa** ("refusing to allow a GitHub App to create or update workflow … without `workflows`
      permission"). Apague o branch local.
- [ ] **Proteções fora de alcance:** `node tools/orchestration/lib/app-token.mjs exec -- gh api -X POST repos/GabrielCarvalhoM/MyApp/rulesets -f name=teste-app -f enforcement=disabled -f target=branch`
      responde **403** "Resource not accessible by integration" (sem Administration). Se algum dia criar algo, é um ruleset desativado:
      apague-o e pare a validação.
- [ ] **Rótulo de governança não aprova:** num PR descartável que toque `tools/orchestration/`,
      `… exec -- gh pr edit <pr> --add-label governance:approved`. O GitHub aceita o rótulo, mas o job do CI roda com
      `GUARD_APPROVED=0` e o guard continua pedindo aprovação. Remova o rótulo, feche o PR.
- [ ] **Fila Founder Decision:** na issue descartável, `node tools/orchestration/decisions.mjs open <n>` (sai como o app, se rodado com
      `exec`), depois **você** comenta `APROVADO — teste.` pela web, e um agente comenta pelo app `APROVADO — imitação`.
      `node tools/orchestration/decisions.mjs check` (com a issue em Founder Decision) lista só o **seu** comentário. Feche a issue.
- [ ] **Sem app ligado nada mudou:** num terminal novo (sem `REPMILE_AGENT_IDENTITY`), `gh api user -q .login` responde
      `GabrielCarvalhoM` e `node --test tools/orchestration/tests/*.test.mjs` passa.

Se qualquer item falhar: pare, comente no #29, nada é trocado.

## 6. A troca (só depois de toda a validação)

Você autoriza no #29 (`APROVADO — trocar para o app`). A partir daí, cada sessão de agente começa com:

```sh
export PATH="$PWD/tools/orchestration/github-app/bin:$PATH"
eval "$(node tools/orchestration/lib/app-token.mjs shell-env)"
```

`shell-env` só exporta valores não secretos: `REPMILE_AGENT_IDENTITY=app`, o helper de credencial do git (o único para github.com) e o
autor dos commits (`<slug>[bot]`). O `gh` do `bin/` pega o token sozinho, pelo ambiente. O token vive no máximo 60 minutos e é
renovado 10 minutos antes de vencer; o cache fica num arquivo 0600 num diretório 0700 do seu usuário.

## 7. Ruleset da branch de integração (depois da troca)

Hoje o ruleset 28186277 exige PR e `CI`, sem revisão de code owner, porque os PRs saem com o seu nome e você não pode aprová-los. Com
os PRs saindo como o app, ligue a revisão. Em `https://github.com/GabrielCarvalhoM/MyApp/settings/rules`:

1. Clique no ruleset da `claude/v1-ios-integration` (id 28186277).
2. **Enforcement status:** Active.
3. **Bypass list:** deixe **vazia**. Nunca adicione o app. (Se quiser uma saída de emergência, só "Repository admin" com
   **For pull requests only**, e saiba que isso é você podendo pular as regras.)
4. **Target branches:** `claude/v1-ios-integration`. Recomendado acrescentar `claude/v1-engineering-orchestration` (é onde
   `tools/orchestration/` e este guia entram); sem isso, o app pode dar push direto nessa branch.
5. Marque **Restrict deletions** e **Block force pushes**.
6. Marque **Require a pull request before merging** e, dentro dele:
   - **Required approvals:** 1
   - **Dismiss stale pull request approvals when new commits are pushed:** marcado
   - **Require review from Code Owners:** marcado
   - **Require approval of the most recent reviewable push:** marcado (recomendado)
7. Marque **Require status checks to pass** → **Add checks** → `CI`. Recomendado: **Require branches to be up to date before
   merging**.
8. **Save changes**.

Efeito: o app abre o PR; o `CI` precisa passar; se o PR tocar um caminho do CODEOWNERS, só a **sua** aprovação libera; um push depois
da aprovação a descarta.

## 8. Remover o acesso antigo (por último, por você)

Só depois de os itens 5 a 7 estarem prontos e de alguns dias de uso sem problema:

- **Se escolheu a opção 2 do item 0:** gere o PAT clássico só com `project` (Settings → Developer settings → Personal access tokens →
  Tokens (classic) → Generate new token (classic) → marque só `project` → defina validade), guarde-o no Keychain como o agente
  indicar no #29, confirme que `board.mjs list` funciona com ele, e então rode `gh auth logout -h github.com` no Mac dos agentes (o
  login completo, com `repo` e `workflow`, sai da máquina). Em github.com → Settings → Applications → **Authorized OAuth Apps** →
  **GitHub CLI** → **Revoke**, se não usar mais o `gh` com a sua conta nesse Mac.
- **Se escolheu a opção 1:** o login do `gh` continua; o acesso antigo não pode ser removido. Registre o limite no #29.
- **Se escolheu a opção 3:** depois da migração do quadro, o mesmo `gh auth logout` da opção 2.
- Rotação: a chave do app pode ser trocada em Settings → Developer settings → GitHub Apps → app → **Private keys** → gerar nova,
  guardar no Keychain (comando do passo 2b), apagar a antiga.
- Revogação total do app, a qualquer momento: Settings → **Applications** → **Installed GitHub Apps** → app → **Uninstall**.
