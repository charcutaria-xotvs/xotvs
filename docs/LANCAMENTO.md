# Lançamento da rede comunidade da XOTVS, a criptomoeda da charcutaria OTVS

A rede comunidade é a rede de uso: nasce uma vez e não é reiniciada. A rede de teste
(`teste-1`) terminou no lançamento.

**Lançada em 13/12/2026, às 21h15 (horário de Brasília).** Este documento guarda as regras
publicadas antes do lançamento e como conferi-las.

## Quando

No **bloco 980 050 do Bitcoin**, com 6 confirmações. A previsão publicada era a noite daquele
domingo, entre 21h e 23h.

## Regras

1. **Gênese imprevisível até a hora marcada.** O campo `anterior` da gênese é
   `SHA256("charcutaria XOTVS | rede comunidade | bitcoin 980050 | <hash do bloco 980050>")`.
   Ninguém conhece esse hash antes, então ninguém consegue minerar a rede antes.
2. **Sem pré-mineração e sem reserva.** A gênese não tem transações; toda moeda nasce de
   coinbase, para quem minerar.
3. **Código público antes.** O código da rede comunidade já estava no repositório, com a
   gênese vazia (`XO_COM_BTC_HASH ""`). No lançamento mudou só essa linha e as duas seguintes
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

- Os nós trocaram `XOTVS_REDE=teste` por `XOTVS_REDE=comunidade` (hoje o padrão do `instalar.sh`).
- O protocolo aceita pontos de controle, que impedem uma reorganização de voltar para trás de um
  bloco. O primeiro da rede comunidade é o bloco 13 200, publicado na versão 2.1.1 (hash em
  `PROTOCOLO.md`).
- Pagamento firme: 6 confirmações (`confirmado=` na carteira).

## Limites que continuam

Rede pequena: quem juntar mais da metade da velocidade de mineração consegue reescrever os
blocos depois do último ponto de controle. Para uso entre amigos, espere as 6 confirmações e não aceite valores altos.
