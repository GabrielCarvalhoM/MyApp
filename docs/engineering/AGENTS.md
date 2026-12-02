# Agentes especializados do RepMile

As definições ficam versionadas em [`.claude/agents/`](../../.claude/agents/), no próprio repositório, e funcionam em qualquer worktree
que as tenha no checkout. O sistema global do Windows citado em registros antigos não existe neste Mac e deixou de ser dependência.
O orquestrador é a sessão principal: escolhe o especialista, escreve o briefing (issue, worktree, simulador, critério de pronto) e
integra o resultado. Quem implementa nunca aprova a própria entrega; quem revisa não edita o que avalia.

| Agente | Papel | Escreve? | Quando |
|---|---|---|---|
| `ios-engineer` | implementação SwiftUI, MVVM + Clean, ViewModels, casos de uso, repositórios, serviços, injeção de dependência; os testes do próprio incremento | sim | todo incremento de código iOS (frente C, ou A/B quando a issue for de A/B) |
| `ios-test-engineer` | XCTest, XCUITest, fixtures, mocks, jornadas no simulador, testes contra o motor real | sim (só testes e fixtures) | jornadas ponta a ponta (#18), testes instáveis, cobertura que falta |
| `integration-engineer` | contratos A/B/C, composição, merges, PRs, CI, validação ponta a ponta | sim | sync entre frentes, composição (`ios/App/Composition`), CI |
| `quality-reliability-engineer` (QRE) | revisão independente: bugs, concorrência, persistência, segurança, privacidade, regressões, mapeamento de segurança falha fechada na UI | **não**¹ | todo incremento funcional, antes do merge |
| `ios-architecture-reviewer` | camadas, modularidade, testabilidade, limite de 350 linhas | **não**¹ | refatorações, módulos novos ou mudanças de estrutura; dispensável em correção pequena |
| `visual-ux-reviewer` | Figma × screenshots reais do simulador, acessibilidade, fidelidade | **não**¹ (Figma só leitura) | telas novas ou alteradas |
| `ui-design-explorer` | explorações visuais no Figma para Founder Decision (página `EXPLORAÇÃO — #… — …`), só com o design system; nunca toca frames canônicos | só a página de exploração no Figma | lacuna de design ou incompatibilidade real que muda a experiência (WORKFLOW §8) |
| `sports-science-concurrent-training-reviewer` (SSCTR) | ciência do treino; autoridade provisória e limites em `governance/agents/sports-science-reviewer/` | só os próprios registros de revisão; ferramentas herdadas pela constituição; nunca edita o que revisa | qualquer regra que mude o treino prescrito, prontidão, carga, recuperação ou progressão; equilibra ciência e experiência (regra 14). Clínico continua CLINICAL_HUMAN_REQUIRED |

¹ Os revisores têm lista fechada de ferramentas (Read, Grep, Glob, Bash; o visual também tem leitura do Figma), sem Edit/Write nem MCP
de escrita. O Bash é o resíduo: serve só para ler e rodar checagens, por instrução. Depois de cada revisão o orquestrador confere
`git status --porcelain` limpo e HEAD inalterado na worktree revisada. Estados do quadro (por exemplo "Ready to Integrate") são aplicados
pelo orquestrador, não pelo revisor.

## Regras que todos seguem (fontes, não cópias)

1. **CoachingCore congelado;** IntegrationContracts, CoachingPresentation e `tools/device-lock` só mudam pelo processo CCP. O guard faz
   valer: `node tools/orchestration/guard.mjs`.
2. **Specs e aceite:** `specs/v1/` ([INDEX](../../specs/v1/INDEX.md)); a issue é o escopo.
3. **Ownership de branches e worktrees:** [WORKFLOW.md](WORKFLOW.md), [INTEGRATION_PROTOCOL.md](INTEGRATION_PROTOCOL.md). Trabalhar só na
   worktree e no simulador do briefing; sem force push, sem amend de commit publicado, sem merge.
4. **Arquitetura e tamanho:** [CODE_AND_ARCHITECTURE.md](../../specs/v1/quality/CODE_AND_ARCHITECTURE.md); 350 linhas por arquivo Swift
   (aviso em 300), `node tools/orchestration/swift-size.mjs`.
5. **Testes e revisão:** [TESTING_AND_REVIEW.md](../../specs/v1/quality/TESTING_AND_REVIEW.md), [QUALITY_GATES.md](QUALITY_GATES.md).
   Simulador por padrão; iPhone só nos checkpoints de hardware. Teste não executado nunca conta como aprovado.
   **Um simulador por agente** (o orquestrador atribui; o `sim.sh` encerra os outros apps do simulador, inclusive o runner de outra
   suíte) e no máximo **cinco** suítes de UI ao mesmo tempo no Mac (fundador, 01/12: era duas; `pgrep -fl "xcodebuild.*test"` antes de começar). Desde 02/12 o próprio `sim.sh` impõe a vez: build e testes pegam uma de `SIM_SLOTS` vagas da máquina (padrão 3; o Mac tem 16 GB e cinco suítes juntas travavam os simuladores por horas), toda espera no simulador tem prazo, e um runner que não começa é refeito uma vez com o simulador reiniciado. Teste focado: `sim.sh test --only RepMileUITests/Classe` (repetível); testes de pacote (ex. RepMileUI unit): `sim.sh test --package ios/Packages/RepMileUI`; nunca rode `xcodebuild test` direto, nem com `-only-testing`. Use sempre o `sim.sh` do branch de orquestração pelo caminho absoluto até a próxima sincronização das frentes; desligue (`simctl shutdown`) o simulador que não estiver usando.
   O simulador `RepMile-Fundador` é reservado ao fundador: nenhum agente o usa.
6. **Figma é a especificação de UI/UX** (PRODUCT_SCOPE, "Três autoridades"): nenhuma tela, pergunta, fluxo ou texto fora do Figma
   aprovado; toda mudança visual cita o nó; falta de campo no motor não autoriza redesenhar — pare e relate. Gate: QUALITY_GATES §2b.
   Mudança de experiência só por exploração + Founder Decision ([WORKFLOW §8](WORKFLOW.md#8-founder-decision-decisões-do-fundador-assíncronas-pelo-github)); agentes nunca registram aprovação nem comentam numa
   issue em Founder Decision fora de `decisions.mjs`.
7. **Segurança esportiva falha fechada:** nil ≠ false, nada pré-respondido, ASK quando falta dado. Nunca inventar métricas, limites ou
   prescrições: elas vêm do motor ou de decisão registrada.
8. **Privacidade:** [SECURITY_PRIVACY.md](../../specs/v1/quality/SECURITY_PRIVACY.md). Repositório público: nada de segredo nem de dado
   real de saúde em código, fixture, log ou screenshot.
9. **Pausa e retomada:** [WORKFLOW.md §7](WORKFLOW.md#7-pausa-segura-e-retomada). Ao ouvir "PAUSAR", parar num ponto seguro e fazer
   commit de WIP publicado.
10. **Independência ≠ aprovação humana:** os agentes usam a identidade GitHub do fundador (#29). A revisão de um agente é revisão de
   contexto independente, nunca aprovação humana ou de code owner.
11. **Uso consciente de tokens (fundador, 30/11; plano Max 5x).** O objetivo é que todo agente e toda tarefa iniciados terminem sem
   serem interrompidos pelo limite de 5 horas, sem perder qualidade. Paralelismo é permitido quando foi pensado, nunca por padrão.
   - **Teto de concorrência:** no máximo **3 agentes de trabalho** (implementação, integração, Figma) mais **1 revisor** ao mesmo
     tempo. Um agente novo só começa quando outro terminou.
   - **Antes de lançar,** estimar o custo e ver o que já está rodando. Se não houver folga para concluir, enfileirar no quadro em vez
     de lançar.
   - **Preferir retomar** um agente que já tem o contexto (SendMessage) a abrir um novo. Preferir ferramenta determinística (scripts,
     `git`, `node`) a agente quando der.
   - **Briefs curtos e de escopo fechado.** Revisor recebe só o delta e o que precisa conferir. Revisões independentes continuam
     obrigatórias (gates de qualidade), mas proporcionais ao risco, sem re-verificação redundante.
   - **Relatórios curtos:** resultado, evidência (caminhos) e pendências, sem repetir o que já foi relatado.
   - **Chamadas ao GitHub poucas e agrupadas.** Logs e transcrições inteiras não entram no contexto.
   - **Perto do limite:** não iniciar nada novo, deixar os agentes em andamento chegarem a um ponto seguro e gravar o checkpoint
     ([WORKFLOW §7](WORKFLOW.md#7-pausa-segura-e-retomada)).
   - Economizar tokens nunca justifica pular teste, revisão, evidência ou gate.
   - **Disco (fundador, 01/12):** o repositório guarda o histórico; a máquina não. Antes de build ou suíte de UI, `df -h /System/Volumes/Data`
     e parar se houver menos de 8 GB livres. Evidência que importa vai para `audits/` (reduzida, com SHA256SUMS); xcresult, DerivedData
     (`ios/.build/DD-*`) e exports de scratch são apagados depois do commit. Worktree de trabalho integrado é removida (branch fica no GitHub).

12. **Verificado = funcionando no app (fundador, 01/12; permanente).** Nenhuma issue com comportamento no app vai para `Verified` sem
   o app buildado do commit integrado no simulador do Xcode, navegado como um usuário pelo cenário da issue, com a **composição real**
   (motor e portas reais, instalação nova, sem `-scenario`/fixture), comportamento observado e registrado (screenshot de cada passo,
   relançar quando a issue fala de persistência) e, se há tela, conferido com o Figma. Unitário, pacote, replay, contrato e XCUITest com
   fixture são apoio, nunca bastam. FAIL volta para correção (WORKFLOW §2a). O `board.mjs` recusa `Verified` em Simulador/iPhone sem o
   run observado nas Evidências.

13. **Idioma com o fundador: português (fundador, 01/12; permanente).** Tudo o que é dirigido ao fundador é escrito em português do
   Brasil: respostas e resumos do orquestrador, perguntas, cards de Founder Decision, comentários em issues e PRs para ele, relatórios de
   checkpoint e de pausa. Vale mesmo quando a mensagem dele ou o relato de um agente chegou em outra língua. Código, identificadores e
   mensagens de commit podem continuar em inglês (convenção do repositório).

14. **Ciência × experiência (fundador, 01/12; permanente).** O SSCTR é a consciência científica do projeto: evita que a prescrição fuja
   do que é adequado, mas **não é veto sobre a experiência**. Nas escolhas de prescrição (famílias e divisões de força, séries×repetições,
   variedade de sessões de corrida, duração, ritmo de progressão, quão rápido um usuário novo chega ao volume normal) ele flexibiliza dentro
   de uma faixa razoável de evidência para entregar uma experiência pelo menos tão satisfatória quanto a dos concorrentes (Hevy, BeFit,
   Runna, TrainingPeaks), declarando cada flexibilização. **Não flexibiliza:** segurança falha fechada, sinais de alerta e urgência,
   limites clínicos (CLINICAL_HUMAN_REQUIRED) e portões de elegibilidade/lesão. Satisfação e retenção do usuário pesam tanto quanto a
   fisiologia.
   Em cada revisão de prescrição o SSCTR separa: (1) restrições de segurança/elegibilidade inegociáveis; (2) decisões com evidência forte;
   (3) áreas com várias alternativas válidas; (4) preferências de experiência que escolhem entre alternativas seguras; (5) políticas
   conservadoras demais sem risco real que as justifique. Considera também a **estabilidade do plano** (sem replanejar sem motivo
   esportivo) e a **qualidade percebida** (o atleta entende, sente progresso e valor). Doses comuns (4×8, 3×10, 3×12) são referência,
   não regra universal: o motor escolhe para o indivíduo e explica quando a sessão sai mais curta ou conservadora.

## Verificar que os agentes estão disponíveis

```bash
node tools/orchestration/agents.mjs              # frontmatter válido, nome = arquivo, revisores com lista fechada de leitura, registro, sem caminho de máquina
node tools/orchestration/agents.mjs --discover   # abre uma sessão nova do Claude Code neste checkout e confere que ela descobre todos
```

O teste estático também roda no CI (`tools/orchestration/tests/agents.test.mjs`). Uma sessão só enxerga as definições do próprio
checkout, lidas quando a sessão começa: depois de criar ou mudar uma definição, **abra uma sessão nova** antes de confiar nela (uma
sessão longa pode continuar com a versão antiga, inclusive as ferramentas de um revisor).
Adaptador do Codex (`.codex/agents/`) existe só para o SSCTR; os demais papéis são do Claude Code.
