# Teste cruzado: quatro carteiras usando tudo

Feito em 26 de dezembro de 2026, com a carteira 2.3.2. Quatro carteiras novas (ana, bia, caio e dora) usam cada
recurso da rede umas com as outras. A cada etapa, o saldo de cada uma é comparado, fatia por fatia, com uma conta
feita fora da rede. Uma fatia de diferença reprova o teste.

Repita em qualquer máquina, numa rede separada:

```sh
sh testes/cenario_cruzado.sh
```

## O que foi testado

| Assunto | Provas | Rede separada | comunidade-1 |
|---|---|---|---|
| Moeda | 12 pagamentos cruzados, vários destinos por vez, pagar a si mesmo | passou | passou |
| Pedidos inválidos | 15 valores e endereços errados e senha errada, todos recusados | passou | passou |
| Gasto duplo | dois envios da mesma moeda: só o primeiro vale | passou | passou |
| Tokens | 4 emitidos, 12 transferências cruzadas, 4 queimas, aviso de símbolo repetido, 9 pedidos inválidos | passou | passou |
| Documentos | 4 registros conferidos por outra carteira; registrar de novo não muda a primeira data | passou | passou |
| Contratos | ver abaixo | passou | recusados, como devem ser antes do bloco 56 000 |
| Histórico | recebido menos gasto igual ao saldo, nas 4 carteiras | passou | passou |
| Segundo nó | mesmos saldos e tokens em outro nó | passou | passou |
| Emissão | a soma de todas as saídas é o que foi emitido, com a taxa valendo | passou nos dois nós | conferida a cada rodada do vigia da rede |

## Contratos, na rede separada

Os contratos só valem na comunidade-1 a partir do bloco 56 000. Por isso foram testados numa rede separada, com a
mesma regra e a ativação adiantada:

- aprovação em grupo de 1 de 2, 2 de 3, 3 de 3 e 4 de 4, assinando em ordens diferentes;
- trava por bloco: recusada antes e paga depois;
- herança: a dona usa antes, renova para outro contrato, e a herdeira só recebe depois do bloco;
- troca com segredo: errado, ausente e certo; a troca que não aconteceu volta a quem pôs as moedas;
- contrato com quatro regras alternativas, gasto por três delas;
- tokens dentro de um contrato: entram, saem com duas assinaturas e não saem a mais;
- retirar tudo juntando 13 depósitos de 4 pessoas;
- recusas: 11 textos malformados, quem não faz parte da regra, proposta alterada depois de assinada e proposta já paga.

Foram 60 transações e 28 grupos de provas. No fim, todos os contratos ficaram vazios.

## Na comunidade-1

De 15 889 a 15903, foram 36 transações e 15 grupos de provas, com 5 XOTVS por carteira. No fim, as moedas foram
devolvidas, para provar que uma carteira pode ser esvaziada até a última fatia, e depois repostas
([transação](https://xotvs.itmix.com.br/#tx-f993a89d6ee35cc77b93731ceabfe02acb17372a7ef0b400a91c4e6b9a619369)). As carteiras ficam na rede, com 5 XOTVS cada, sem uso. Se alguma moeda sair delas, é sinal de
que uma chave vazou ou de que alguém forjou uma assinatura.

| Carteira | Endereço | Token que emitiu |
|---|---|---|
| ana | [`f77c8776f6428be3a81f5f0c2d75dca678dfd845b1f2ceece7e7561104943716`](https://xotvs.itmix.com.br/#endereco-f77c8776f6428be3a81f5f0c2d75dca678dfd845b1f2ceece7e7561104943716) | `e8505df552b88785e75482ae7433346e72a3` |
| bia | [`00b01489ef327dd8b8f04202ab324a13e76fb7dff8808c9f47a89dd8b050d3fc`](https://xotvs.itmix.com.br/#endereco-00b01489ef327dd8b8f04202ab324a13e76fb7dff8808c9f47a89dd8b050d3fc) | `7890d1e2f246e7f1011b339a3473a6c4a58f` |
| caio | [`e02349ffcc9206d54a1249d60bde4ab26878657ed1b7399960b821789956e9b0`](https://xotvs.itmix.com.br/#endereco-e02349ffcc9206d54a1249d60bde4ab26878657ed1b7399960b821789956e9b0) | `f82b5dc20b5cdf845919149d47e9a90265a6` |
| dora | [`92e3bf63ca2266cb64817f7e26b0abed582a7ac4704d23216938afe1b606f3e0`](https://xotvs.itmix.com.br/#endereco-92e3bf63ca2266cb64817f7e26b0abed582a7ac4704d23216938afe1b606f3e0) | `d136f5e7b75445d4f448ab08f0c0f8d095b7` |

Os tokens foram feitos só para o teste e não valem nada. A primeira transação do teste foi
[esta](https://xotvs.itmix.com.br/#tx-e05a79b3e6479ae89f2350e1d374ba8211684be7a2be22a3b234efdd611515fc).

## O que foi encontrado

Nenhum defeito na moeda, nos tokens, nos documentos ou nos contratos. Houve três reprovações durante a montagem, e as
três eram expectativas erradas do próprio teste: um valor de 16 dígitos é "inválido", não "sem saldo"; emitir um token
consome 1 fatia; e só os tokens mais novos com símbolo repetido recebem o aviso.

## O que este teste não prova

Ele foi escrito por quem escreveu o programa e usa o próprio programa. Pega erros de conta e de regra, mas pode repetir um
engano de projeto. **Não substitui uma revisão externa**, que continua recomendada antes do bloco 56 000. Também não simula
milhares de pessoas nem ataques: veja [`ESTRESSE.md`](ESTRESSE.md).
