# Desbloqueio de merge: execuções anteriores ao `governance:approved` (01/12)

**Autorização:** fundador, 01/12, opção 1 ("Delete old runs") com as condições 1–6, sem nova Founder Decision.

## Problema

O ruleset `V1 integration: PR + CI required` (28186277) exige o check `CI`. O GitHub considera **todas** as execuções de `CI` no
commit do head (GraphQL `isRequired`: as 5 do #80 contam), não só a mais recente. O guard vincula a aprovação ao evento `labeled`
(QUALITY_GATES §1), então as execuções de `push`/`synchronize` no mesmo commit, anteriores ao rótulo, falham para sempre e
bloqueiam o merge, mesmo depois que a execução do rótulo passa. Todo PR que toca governança cai nisso.

## Execuções do rótulo (mantidas): todos os jobs passaram no mesmo HEAD

| PR | head | execução | evento | jobs |
|---|---|---|---|---|
| #80 | `4572fd5c` | 46504397740 | pull_request (labeled, 30/11 20:16Z) | repo, CoachingCore, Swift, CI = success |
| #116 | `7d31792b` | 46504451313 | pull_request (labeled, 30/11 20:17Z) | repo, CoachingCore, Swift, CI = success |
| #121 | `8858c067` | 46504465493 | pull_request (labeled, 30/11 20:17Z) | repo, CoachingCore, Swift, CI = success |

Rótulo aplicado por `GabrielCarvalhoM` (id 101423069) via `chatgpt-codex-connector` (conta como decisão do fundador, regra de 30/11).

## Execuções antigas: classificação

Logs dos jobs que falharam: `logs/run-<id>-failed.log` (`gh run view --log-failed`, preservados antes de qualquer exclusão).

| execução | PR / branch | evento | falha | veredito do guard | decisão |
|---|---|---|---|---|---|
| 46060604445 | #80 · `claude/v1-ios-integration-agents` | push | só `Ownership guard` → `CI` | 9 exigem aprovação · 0 proibidos | **excluir** |
| 46060611403 | #80 | pull_request | só `Ownership guard` → `CI` | 9 exigem aprovação · 0 proibidos | **excluir** |
| 46063744597 | #116 · `claude/v1-ios-integration-i112-mission` | push | só `Ownership guard` → `CI` | 10 exigem aprovação · 0 proibidos | **excluir** |
| 46063765437 | #116 | pull_request | só `Ownership guard` → `CI` | 10 exigem aprovação · 0 proibidos | **excluir** |
| 46084180270 | #121 · `claude/v1-ios-integration-i109-ccp-onb` | push | só `Ownership guard` → `CI` | 33 exigem aprovação · 0 proibidos | **excluir** |
| 46084184369 | #121 | pull_request | só `Ownership guard` → `CI` | 33 exigem aprovação · 0 proibidos | **excluir** |
| 46059941225 | PR #30 · `claude/v1-engineering-orchestration` (mesmo commit `4572fd5c`) | push | guard **FORBIDDEN** (papel ORCH não escreve governança) + CoachingCore cancelado | 0 exigem aprovação · 9 proibidos | **manter** (não é falta de aprovação) |
| 46059949574 | PR #30 (base `065178fa`) | pull_request | idem | 0 exigem aprovação · 9 proibidos | **manter** |

Nas 6 excluídas, os outros jobs (CoachingCore, Swift packages) passaram; o único erro é `Process completed with exit code 1` do guard
e, por consequência, o `All required gates passed` do job `CI`. Nenhuma falha funcional, de segurança nem execução bem-sucedida é excluída.

## Integração

- #116 contém os commits do #80 (`4572fd5c` é ancestral de `7d31792b`); o rótulo do #116 cobre o diff inteiro (inclui os 9 caminhos do #80).
  As duas execuções do PR #30 continuam bloqueando o #80 isolado, então o #80 entra pelo merge do #116, sem bypass e sem mexer em proteção.
- Ordem: #116, depois #121 (sem caminhos em comum).

## Resultado

- Excluídas (01/12, `DELETE /actions/runs/<id>`): 46060604445, 46060611403, 46063744597, 46063765437, 46084180270, 46084184369.
- Depois da exclusão: #116 e #121 `CLEAN` (check `CI` exigido = só a execução do rótulo, SUCCESS); #80 `BLOCKED` só pelas 2 execuções do PR #30.
- Merge sem bypass: **#116 → `0dbe52d6`** (fecha também o #80, MERGED no mesmo commit) · **#121 → `a507102e`**.
- Correção permanente (condição 5): branch `claude/v1-ios-integration-ci-approval`, PR draft com revisão independente; aprovação vinculada
  ao commit continua exigindo novo rótulo a cada commit.
