# O que dá para fazer com a rede XOTVS

Nó 2.3.6 e carteira 2.3.7, dezembro de 2026. A rede é pequena e não teve auditoria externa: use com gente conhecida e
valores pequenos.

## Já funciona

| Função | Exemplo de uso | Onde |
|---|---|---|
| Pagar e receber, com QR code que já traz o valor | cobrar no balcão, dividir a conta do churrasco | carteira no navegador |
| Pagar até 100 pessoas numa transação | prêmios, rateio, ajuda de custo de um grupo | carteira no navegador |
| Enviar valor alto | quem minera junta moedas de 50: a carteira divide sozinha em até 20 transferências, depois que você confirma (carteira 2.3.7) | carteira |
| Registrar documento | provar que contrato, laudo, projeto ou foto já existia numa data; o arquivo não sai do computador | carteira; conferência no explorador |
| Criar token | vale-compra, ponto de fidelidade, ingresso, rifa, cota de grupo | carteira no navegador |
| Transferir e queimar token | entregar o vale; queimar quando for usado, para não valer duas vezes | carteira no navegador |
| Consultar transação e histórico | comprovante de pagamento, extrato de um endereço | explorador; `GET /tx`, `GET /historico` |
| Ler os dados de outro site | loja que confere o pagamento, painel, aplicativo | API pública, só leitura |
| Pedir moedas à torneira | começar sem minerar: 5 XOTVS por endereço por dia, até 20 pedidos por dia no total | carteira e explorador |
| Minerar | receber 50 XOTVS por bloco com o computador de casa | instaladores |
| Selo | pagamento em bloco selado não se desfaz; veja `selado` em `/status` | nós 2.3.1 |

## A partir do bloco 56 000 (previsto para 19 a 23 de janeiro de 2027)

Exige nó e carteira 2.3.6 ou mais novos. Na carteira do navegador, aba *Contratos*; no terminal, README, "Condições".

| Função | Exemplo de uso | Condição |
|---|---|---|
| Várias assinaturas | caixa de clube ou sociedade: 2 de 3 precisam aprovar cada saída | `C1=2=0=0=A=B=C` |
| Custódia de compra | comprador, vendedor e um árbitro: dois deles liberam o dinheiro | `C1=2=0=0=A=B=C` |
| Trava por altura | poupança ou presente que só abre depois de certo bloco | `C1=1=80000=0=A` |
| Herança | você gasta quando quiser; o herdeiro, só depois de certo bloco. Renove antes dele | `C1=1=0=0=A/1=600000=0=B` |
| Troca por segredo | trocar XOTVS por outra moeda que tenha a mesma função, sem confiar no outro lado | `C1=1=0=HASH=B/1=80000=0=A` |
| Tokens sob condição | estoque de vales que só sai com duas assinaturas | qualquer uma acima |

Os endereços de uma condição vão em ordem crescente. **Guarde o texto da condição:** sem ele, ninguém gasta as
moedas. A carteira do navegador monta a condição e guarda o texto ao lado da chave. Não pague a um endereço de condição antes do bloco 56 000.

No mesmo bloco começa a taxa, cerca de 0,0075 XOTVS por pagamento, também para tokens e documentos.

## O que não promete

- **Token não é garantia:** quem emite é que honra o vale. Outro token pode ter o mesmo símbolo; confira o id.
- **Documento registrado** prova que o arquivo existia, não quem é o autor nem que o conteúdo é verdadeiro.
- **Nada é secreto:** valores, endereços e tokens são públicos.
- **Não há contratos programáveis livres**, só as condições acima.
- **O selo depende de uma chave só**, a da charcutaria.
- **Venda de token como investimento** pode ter regra própria na lei. Consulte um advogado antes.
