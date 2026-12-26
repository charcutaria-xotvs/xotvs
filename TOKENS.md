# Tokens na XOTVS (camada sem consenso, versão 1)

Um token é emitido, transferido e queimado com transações XOTVS comuns. Os mineradores só veem
um pagamento normal; quem dá sentido ao token é o **indexador**, que lê a cadeia ativa na ordem
e aplica as regras abaixo. As regras são determinísticas: dois indexadores na mesma cadeia chegam
aos mesmos saldos. O código é `tokens_formato.prw` (formato) e `tokens.prw` (indexador); se
divergir deste documento, o documento vale.

## O que isto garante, e o que não

- A assinatura e a ordem das transações vêm do consenso. Só o dono da chave move os tokens dela.
- A **validade** do token não vem do consenso: uma transferência sem saldo entra num bloco como
  qualquer transação e é ignorada pelo indexador.
- Vale o ramo ativo. Numa reorganização, o indexador desfaz o que saiu da cadeia. Trate como
  firme com 6 confirmações, como em qualquer pagamento.
- **O símbolo não identifica um token**: qualquer um pode emitir outro com o mesmo símbolo. A carteira e o
  explorador avisam quando outro token já o usava; quem identifica é o id.

## Saldo

O saldo é por conta (endereço e token), não por saída. Gastar XOTVS com qualquer carteira não
move tokens. A conta de quem envia o comando é o endereço da chave da **primeira entrada** da
transação.

## Comando

O comando ocupa os 64 caracteres hex (minúsculos) do endereço de uma saída, a *saída de dado*:

| Posição | Tamanho | Campo |
|---|---|---|
| 1 | 8 | `584f544b` ("XOTK") |
| 9 | 2 | versão: `01` |
| 11 | 2 | operação: `01` emitir, `02` transferir, `03` queimar |
| 13 | 16 | quantidade, de 1 a 999999999999999, na menor unidade do token |
| 29 | 36 | referência |

**Referência na emissão:** casas decimais em 2 hex (`00` a `08`) e o símbolo em ASCII, em hex,
completado com zeros até 34. O símbolo tem de 3 a 12 caracteres `A-Z` e `0-9`; `XOTVS` é proibido.

**Referência em transferir e queimar:** o id do token, os 36 primeiros caracteres do id da
transação que o emitiu.

**Destinatário:** em emitir e transferir, o endereço da saída que vem logo depois da saída de
dado (o valor dela em XOTVS é livre; a carteira usa 1 fatia). Queimar não tem destinatário.

Exemplo: emitir 1000,00 `PRESUNTO` com 2 casas decimais:

```
584f544b 01 01 00000000000186a0 0250524553554e544f000000000000000000
```

## Regras

Os comandos são aplicados por altura do bloco e, dentro dele, pela posição da transação. A
emissão é única: o total nasce inteiro na conta do destinatário e não há reemissão.

A transação é ignorada como comando (e continua válida como pagamento XOTVS) se:

- é a coinbase;
- tem mais de uma saída que começa com `584f544b01`;
- falta o destinatário em emitir ou transferir;
- a operação, a quantidade ou a referência é inválida;
- na emissão, já existe token com aquele id;
- em transferir ou queimar, o token não existe ou a conta não tem saldo naquele ponto.

## Custos e limites

- Cada comando prende para sempre a fatia da saída de dado, que ninguém pode gastar e fica no
  conjunto de saídas não gastas de todos os nós. Emitir e transferir enviam mais 1 fatia ao
  destinatário.
- Quem envia precisa ter XOTVS: 2 fatias, ou 1 para queimar.
- A carteira não vê saídas já gastas na mempool: espere o bloco antes de enviar outra
  transação, ou a segunda pode ser descartada (`duplo`).
- Não pague XOTVS para um endereço que começa com `584f544b01`: é um comando, não uma pessoa. A
  carteira e a torneira deste repositório recusam. Quem paga endereços informados por terceiros
  (torneira, loja, corretora) deve recusar também, ou assinará o comando com a própria chave.
