# Auditoria Figma × app composto (01/12, `d20c169f` = PR #157, sync C 4)

Revisor: visual-ux-reviewer (contexto independente), RepMile-C-2, tamanho padrão, Figma `90oyvXHxxBQAvr1netov7S`. Veredito: **NOT_READY**, 9 bloqueios.
Capturas de onboarding: `audits/v1-ios-integration-2026-11-26/results/sync-c4/live-onboarding/` (motor real); Plano: `i102-plan/captures/`; demais telas capturadas na hora (scratch, regeneráveis).

## BLOQUEIO
1. Onboarding 04/08/31/33 (835:2245, 835:2475, 837:1144, 851:9600): "8 semanas" para prova a 35 dias; plano passa da prova → #159 (+ decisão de contrato K4: 4/8/12/16).
2. Turnos de treino (#147, decisão de 17/11): onboarding 09 (Manhã/Tarde/Noite), Hoje ("pela manhã", "PRÓXIMA · MANHÃ"), linhas do Plano, detalhe da sessão, sessão retida, semana bloqueada → frente C; Figma ainda tem turnos (reconciliar #147).
3. Hoje hero sem foco de dia (575:2151, #146): sem "Voltar para hoje", sem selecionar outro dia, sem título/CTA do dia escolhido → frente C.
4. Folha "Algo mudou?" (805:2): só "Não estou 100%"; faltam Dor ou lesão, Não posso treinar num dia, Mudar meus dias, Vou parar por um tempo e o link de dor (843:1631) → contrato (K33 rota de dor com SSCTR, K28, #134).
5. Perfil (512:985): faltam Objetivos, Cuidados, Plano (Rotina/Treinador/Volume/Dificuldade), Você, App, Integrações, Assinatura, Ajuda, Sair; consentimentos mostram Dar e Retirar sem estado; texto de desenvolvedor "quando houver na V1" → frente C (+ contrato K3/K28).
6. Execução da corrida (510:473, 879:3062): sem linha do tempo de etapas, título/data, escala de esforço, totais, "A seguir / Pular etapa", Voz/Bloquear; pausa cinza → frente C (ritmo "na faixa" = conflito K29).
7. Progresso (728:68): faltam abas Geral/Corrida/Força, período, cartões, grade de constância, "Planejado e feito", divisão de tempo, cargas; extra fora do frame: "Se você seguir o plano" + tabela 5k–maratona → frente C + decisão sobre o extra.

## IMPORTANTE
8. Histórico (687:2298): sem busca, filtros (Tudo/Corrida/Força/Planejada/Avulsa), salto de data, resumo; linhas não agrupadas por dia → frente C.
9. Onboarding 34 (837:1239): falta "Três decisões do treinador" (D26/K14, contrato); "Mudar dias ou horários" inerte → esconder.
10. Onboarding 31 (837:1144): faltam capacidade × objetivo e cargas de força (D07/D01, contrato).
11. Onboarding 32 (837:1323): Apple/Google/e-mail desabilitados "Indisponível nesta versão" → decisão de design (sem backend, #28).
12. Hoje com mudança esperando (575:1671): banner "Ver a proposta" em vez do cartão antes/depois com Aceitar/Manter/Ver outras opções → frente C (força K26).
13. Hoje véspera da semana 1 (576:2363): falta "Amanhã · primeiro treino" e "Ver o treino de amanhã" → frente C.
14. Hoje bloqueado/urgente (805:410, 805:492): falta "Você informou: …" e o cartão "Como voltar" antes dos CTAs → frente C (ou contrato se o motivo não vier).
15. Folha "+" (544:1797): sem "Iniciar treino de força"; registro passado só de força; sem cabeçalho e fechar → contrato K32.
16. Tab bar e CTAs flutuantes (#145): cápsula opaca em vez de Liquid Glass nativo; ícone de Hoje não é `house` → frente C.
17. Erro de versão desatualizada (577:2074): tela cheia só com "Tentar de novo"; falta "Ver o plano salvo" e tab bar → frente C.

## ACABAMENTO
18. Hoje: rótulos de fase em duas linhas, "Construção" repetido. 19. Hoje claro: "Ver o treino" com contraste baixo. 20. Hoje rolado: conteúdo sob a barra de status. 21. Onboarding 04 com linhas "—"; onboarding 10 sem ponto do longão; detalhes de sessão sem ações de compartilhar/"…".

## Decisão de design pendente
Plano "Toque e segure para mudar o dia" → #143 precisa de exploração no Figma antes.

## CONFERE (MATCH)
Onboarding 01, 02, 03, 05, 06, 11, 12, 13, 14, 16, 17, 18, 19, 20, 21 (variante sem Saúde 838:969), 22, 25, 27, 28, 29; Plano Semana (509:115), Mês (596:1403), Pausado (598:2705); sessão retida (645:749) e lista "Não estou 100%" (843:1631) fora o turno e o link de dor; zonas de FC estimadas (760:1484); estado de dados antigos dentro do Hoje.

## Não verificado
Execução de força (41), conclusão e relato (50, A6), corpo do detalhe de força, declaração de prontidão, onboarding claro (Figma só escuro), onboarding 23, Hoje com dois treinos e só força, gestos (#146, #143), EN/ES e Dynamic Type.
