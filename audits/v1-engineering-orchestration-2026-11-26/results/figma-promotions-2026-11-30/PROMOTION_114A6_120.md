# Promoção #114 A6 (B) e #120 (itens 1–13), 30/11

Aprovações: #114 comentário 7230740130 e #120 comentário 7230738460. As páginas de exploração 1128:512 e 1594:23 foram mantidas.
Restauração: `saveVersionHistoryAsync` não é suportado, então foram criadas páginas de backup: **1650:8509** (#114-A6, clones 1650:8510 e
1650:8603) e **1650:8801** (#120, 36 clones `… · backup de <id>`). Nenhuma variável mudou.

**A6 B (página 40):** o bloco `Ação` de 1499:2922 foi trocado por 1650:12695 ("Salvar relato" principal + a frase), e o de 1499:3079
por 1650:12699 ("Salvar relato" secundário + a frase). Não há botão de saída. A nota de Dev Mode registra a condição do rascunho
no CoachingHost.

**#120 (página 10), nós para o SwiftUI:**
| Item | Nó |
|---|---|
| 1 · tela 12 B | 867:2289 [867:2358] |
| 2 · tela 25 A | 838:1187 [838:1238] |
| 3 · tela 27 A ("Fica neste iPhone.") | 836:3299, 838:3616, 838:4148, 1491:8556 |
| 4 · tela 31 maratona B | 838:1568 (abertura 838:1602, nota 838:1642, ações 1652:2719/1652:2720) |
| 5 · tela 29 retido B | **1652:2723** ("Revisar resposta" 1652:2790) |
| 6 · tela 30 B | 838:4011 (pergunta 838:4041, "Responder agora" 1652:2713) |
| 7 · fora da versão por idade A | **1651:2613** |
| 8 · tela 07 B | 835:2400 |
| 9 · telas 26/31 A | 836:3194 [836:3298]; título 837:1144 [837:1237]; 838:1700 → 838:1643 |
| 10 · Teste B | tela 23 836:2994 [836:3024], 1491:8444; tela 24 com Teste **1652:2809** |
| 11 · Calor / Subida A | linha 836:3121 → **1652:2795** |
| 12 · empate (CONDICIONAL) A | **1652:2625** |
| 13 · gestação ou parto A | 838:4053 [838:4097, 838:4099]; 1103:2299 |

**Escritos pelo executor, para revisão:** a nota do item 4 (a regra de 7 dias como política do plano, INTERIM #87) e a linha de 838:1700.
**Não ligado no protótipo:** os destinos de "Revisar resposta", "Responder agora" e das duas ações da maratona estão nas notas de Dev
Mode. **Fora deste escopo:** o padrão A6 no relato avulso, na força (41) e na correção (50), e o EN/ES.

## Verificação independente (visual-ux-reviewer), 30/11: READY_WITH_CONDITIONS
- Sem P0 nem P1, e nenhuma opção não aprovada vazou. A6, a maratona, os estados novos e as telas 07, 12, 25, 26 e 27 estão OK.
- **P2 · tela 24, Calor/Subida (1652:2795):** o controle está desenhado como escolha única, mas a opção A aprovada permite Calor e Subida
  juntos ("Normais" exclui os outros). **Corrigir** antes da implementação: chips de seleção múltipla com "Normais" exclusivo, mais um estado
  com Calor e Subida marcados.
- **As duas frases do executor foram conferidas no motor pelo orquestrador:**
  - nota de 838:1642: `r6-program.mjs:171` diz "If you take part anyway, do not train for 7 days after it, and report those days as a
    break". É verdadeira.
  - 838:1700 "com repetições sobrando": o piso de repetições em reserva é ≥ 2 em toda prescrição (`r6-program.mjs:986`). É verdadeira.
- **P3 para o SwiftUI:** área de toque de 44 pt em "Revisar resposta" e nas duas ações da maratona; a grafia "Repmile" × "RepMile" deve ser
  conferida na página da marca; a repetição da frase em 1499:2937 e 1499:3095 é opcional.

## Promoção #126 (copy) + Calor/Subida com seleção múltipla, 30/11
Aprovação: #126, comentário 7280256543. Backup na página **1653:3140** (10 clones).
- **06:** Força em 835:2349 [851:2413] e Motion 851:10805; Hipertrofia em 1491:8511 [1491:8537]. Geral e Manutenção estão só na tabela de
  Dev Mode de 835:2349, porque não há frame com eles selecionados.
- **Nota da 24 (texto exato do fundador):** 836:3049 [836:3127], 851:13590 [851:13652] e 1652:2809 [1652:2874].
- **23, sem resultado:** a frase sobre registrar depois foi removida em 838:1143 [838:1186] e 851:16062.
- **28:** só uma nota de Dev Mode (o "Teste" não aparece como fonte de ritmo), em 836:3372 e 851:14087.
- **Condições da 24 com seleção múltipla** ("Normais" exclusivo): linhas 1654:2678 / 1654:2697 / 1654:2716; estado novo com Calor e
  Subida marcados: **1654:2735**.

## Correção da frase da tela 23 (regra do #126: a menor redação condicional verdadeira), 30/11
O QRE rodou o motor real e mostrou que a frase da tela 23 era falsa em três casos: resultado feito com dor, resultado com mais de ~3 meses
e maratona. Nova frase: "Com uma prova ou pista recente, feita sem dor, o plano pode começar com faixas de ritmo ao lado do esforço."
Nós alterados: 836:3024, 1491:8460 e 851:13457. Backup na página **1658:2706**. A nota de Dev Mode cita os motivos do motor; "idade" ali é a
idade do resultado.
