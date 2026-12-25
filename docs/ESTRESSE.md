# Testes de estresse: o que acharam e o que mudou na 2.2.1

Dezembro de 2026. Todos os testes rodaram numa rede isolada, dentro de uma máquina só; nenhum tocou a
rede comunidade. Os de leitura, escrita hostil e separação usaram uma cópia da cadeia real (cerca de
15 000 blocos). Nos dois primeiros o nó ficou limitado a 60% de um processador.

## Resultado

| Prova | Até a 2.2.0 | 2.2.1 |
|---|---|---|
| Rede separada por 3 blocos, até todos convergirem | 52 s | 3 s |
| Rede separada por 14 blocos | não convergiu em 85 s | 3 s |
| Rede separada por 200 blocos | não medido | 8 s |
| `/utxos` de um endereço com 12 900 saídas | 29 s | 0,65 s |
| O mesmo, 16 clientes ao mesmo tempo | nenhuma resposta, 675 MB de memória | sem erros, 153 MB |
| 64 clientes em rotas leves | 40 respostas/s | 65 respostas/s |
| Fila de escrita após 25 s de lixo de muitos IPs | não esvaziou em 45 s | vazia em 5 s |
| Erro interno no trabalho do nó | nó respondia, mas parava de minerar | processo encerra e o serviço o religa |

Um nó 2.1.1 na mesma rede recebe e valida tudo, mas processa a fila bem mais devagar.

Carga de transações na 2.2.1, em três nós: 440 transações de uma vez, 40 delas tentando gastar de novo
a mesma saída por outro nó, com um nó morto à força três vezes. Todas as 400 saídas foram pagas em cerca
de 1 minuto, cada par conflitante pagou uma vez só, os três nós terminaram na mesma cadeia e a soma dos
saldos ficou igual à emissão.

## O que mudou

As regras que decidem se um bloco ou uma transação valem **não mudaram**. Mudou como o nó trabalha:

- Trocar de ramo desfaz só os blocos do ramo antigo. Antes refazia a cadeia desde a gênese, um custo
  que crescia a cada bloco. O caminho completo continua lá, para quando faltam dados.
- Ao sincronizar, o nó recua 20, 40, 80... blocos até achar o ponto comum. Antes recuava 10 e depois
  recomeçava da gênese com teto de 10 000 blocos, menos que a cadeia atual.
- `/blocos` tem teto de bytes, e quem baixa pede lotes de 4 MB.
- A mempool tem um índice das saídas que gasta. A transação que perde um gasto duplo sai dela.
- O candidato a bloco é remontado a cada 5 s, e não a cada 10 mil tentativas.
- Transações são repassadas em lote, um envio por vizinho, e parte da mempool é repassada de novo a cada
  minuto. Antes, um repasse que falhava não se repetia.
- O item recebido só sai da fila depois de aplicado. Antes, uma queda no meio perdia a transação que o
  nó já tinha respondido como recebida (aconteceu com 1 de 400 num dos testes).

## O que estes testes não provam

- Não simulam milhares de máquinas, nem a internet entre elas.
- Não cobrem quem tenha mais da metade da mineração. Contra isso só há mais mineradores independentes e
  os [pontos de controle](../PROTOCOLO.md).
- Um ataque de banda contra o nó público se resolve na borda, não no nó.
- Não substituem auditoria externa.

## Repetir

```sh
sh testes/cenario_estresse.sh      # carga, gasto duplo, nó morto à força
sh testes/cenario_separacao.sh     # rede partida e religada; erro interno
```
