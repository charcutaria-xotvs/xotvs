# Atualização da rede comunidade para a versão 2.2.2

Os nós mantidos pela charcutaria passaram para a 2.2.2, um de cada vez. A rede não parou, a
cadeia não foi reiniciada e nós de versão anterior continuam na mesma rede. Única regra mais rígida: bloco com data
impossível ou adiantada mais de 10 minutos é recusado.

| Nó | Religado em (horário de Brasília) | Fora do ar | Altura antes | Altura ao confirmar |
|---|---|---|---|---|
| nó 1 | 2026-12-25 23:47 | 2 s | 15398 | 15400 |
| nó 2 | 2026-12-26 00:03 | 18 s | 15411 | 15415 |
| nó 3 | 2026-12-26 00:12 | 21 s | 15422 | 15424 |
| nó 4 | 2026-12-26 00:24 | 25 s | 15429 | 15431 |
| nó 5 | 2026-12-26 00:38 | 22 s | 15437 | 15439 |
| nó 6 | 2026-12-26 00:56 | 24 s | 15450 | 15452 |
| nó público | 2026-12-26 01:09 | 25 s | 15466 | 15469 |

Antes de cada troca foram copiados o banco e os programas. Um nó só contou como atualizado depois de
responder na versão nova, ter o mesmo bloco que outro nó numa altura comum e continuar recebendo ou
minerando blocos. O primeiro ficou em observação antes dos demais.
