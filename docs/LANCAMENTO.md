# Lançamento da rede comunidade da XOTVS, a criptomoeda da charcutaria OTVS

A rede comunidade é a rede de uso: nasce uma vez e não é reiniciada. A rede de teste
(`teste-1`) termina no lançamento.

## Quando

No **bloco 980 050 do Bitcoin**, previsto para a **noite de domingo, 13/12/2026, entre 21h e
23h (horário de Brasília)**. A estimativa é de 13/12 às 7h30, quando faltavam 87 blocos: o
Bitcoin vinha fazendo um bloco a cada 8,8 minutos, mais rápido que os 10 minutos nominais, e
por isso a previsão anterior (madrugada de segunda, 14/12, por volta das 2h) ficou para trás.
Nesse ritmo, o 980 050 sai por volta das 20h20 e o lançamento por volta das 21h10; a 10 minutos
por bloco, por volta das 22h e das 23h. A hora exata depende do Bitcoin; o lançamento acontece
quando esse bloco tiver 6 confirmações (cerca de uma hora depois dele).

## Regras

1. **Gênese imprevisível até a hora marcada.** O campo `anterior` da gênese é
   `SHA256("charcutaria XOTVS | rede comunidade | bitcoin 980050 | <hash do bloco 980050>")`.
   Ninguém conhece esse hash antes, então ninguém consegue minerar a rede antes.
2. **Sem pré-mineração e sem reserva.** A gênese não tem transações; toda moeda nasce de
   coinbase, para quem minerar.
3. **Código público antes.** O código da rede comunidade já está no repositório, com a
   gênese vazia (`XO_COM_BTC_HASH ""`). No lançamento muda só essa linha e as duas seguintes
   (`XO_COM_TS`, `XO_COM_NONCE`), num commit que qualquer um confere.
4. **Dificuldade inicial de 24 bits**, reajustada pelas regras de `PROTOCOLO.md`.

## Como é feito

`sh lancamento/lancar.sh` espera o bloco com 6 confirmações, pega o hash dele em duas fontes
independentes (mempool.space e blockstream.info), que precisam concordar, minera a gênese,
grava as constantes, confere a gênese contra a regra 1 e roda os testes. Qualquer um pode
rodar o mesmo script e conferir que chega à mesma `anterior`; o `nonce` e o `timestamp`
podem diferir, e vale o publicado.

Para conferir a gênese publicada:

```sh
XOTVS_REDE=comunidade XOTVS_BTC_ALTURA=980050 XOTVS_BTC_HASH=<hash do bloco> \
  XOTVS_BTC_TS=<timestamp UTC do bloco, AAAAMMDDHHMMSS> advplc run lancamento/confere.prw
```

## Depois do lançamento

- Os nós trocam `XOTVS_REDE=teste` por `XOTVS_REDE=comunidade` (`sh instalar.sh meu-no.json comunidade`).
- A cada versão, um ponto de controle novo fixa um bloco recente: nenhuma reorganização volta
  para trás dele.
- Pagamento firme: 6 confirmações (`confirmado=` na carteira).

## Limites que continuam

Rede pequena: quem juntar mais da metade da velocidade de mineração consegue reescrever os
blocos depois do último ponto de controle. Para uso entre amigos, espere as 6 confirmações
e não aceite valores altos.
