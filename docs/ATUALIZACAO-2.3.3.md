# Atualização da rede comunidade para a versão 2.3.3

Os nós mantidos pela charcutaria passaram para a 2.3.3, um de cada vez. A rede não parou, a
cadeia não foi reiniciada e, até o bloco 56 000, nós de versão anterior continuam na mesma rede. Novidade: se a chave do selo
vazar e for trocada, o nó volta sozinho ao ramo certo (docs/INCIDENTES.md). As regras de validação não mudaram.
**A partir do bloco 56 000** valem a taxa e as condições de gasto: quem está numa versão anterior à 2.3.1 precisa atualizar
antes dele, e recomendamos a 2.3.3 a todos.

| Nó | Religado em (horário de Brasília) | Fora do ar | Altura antes | Altura ao confirmar |
|---|---|---|---|---|
| nó 1 | 2026-12-26 12:22 | 1 s | 16049 | 16051 |
| nó 2 | 2026-12-26 12:35 | 17 s | 16068 | 16074 |
| nó 3 | 2026-12-26 12:46 | 21 s | 16082 | 16090 |
| nó 4 | 2026-12-26 12:55 | 20 s | 16100 | 16103 |
| nó 5 | 2026-12-26 13:07 | 20 s | 16111 | 16113 |
| nó 6 | 2026-12-26 13:19 | 21 s | 16118 | 16121 |
| nó público | 2026-12-26 13:33 | 20 s | 16133 | 16137 |

Antes de cada troca foram copiados o banco e os programas. Um nó só contou como atualizado depois de
responder na versão nova, ter o mesmo bloco que outro nó numa altura comum e continuar recebendo ou
minerando blocos. O primeiro ficou em observação antes dos demais.
