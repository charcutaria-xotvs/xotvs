#!/bin/sh
# Lanca a rede comunidade da charcutaria XOTVS (regras em docs/LANCAMENTO.md):
#   1. espera o bloco XO_COM_BTC_ALTURA do Bitcoin com 6 confirmacoes;
#   2. pega o hash dele em duas fontes independentes, que precisam concordar;
#   3. minera a genese (24 bits) e grava as constantes em nucleo.prw;
#   4. confere a genese contra a regra publica e roda os testes; falhou, desfaz.
# Saida: 0 = lancada (ou ja estava), 2 = ainda esperando o Bitcoin, 1 = erro.
# Requer: advplc (X-Polio >= 6.1.0), curl, python3.
set -eu
cd "$(dirname "$0")/.."
export TZ=UTC
N=$(sed -n 's/^#define XO_COM_BTC_ALTURA *\([0-9]*\).*/\1/p' nucleo.prw)
if ! grep -q '^#define XO_COM_BTC_HASH   ""' nucleo.prw; then
    echo "rede comunidade ja lancada neste codigo"; exit 0
fi
api1=https://mempool.space/api; api2=https://blockstream.info/api
topo() { curl -s -f -m 20 "$1/blocks/tip/height"; }
T1=$(topo $api1) || T1=0; T2=$(topo $api2) || T2=0
if [ "$T1" -lt $((N + 6)) ] || [ "$T2" -lt $((N + 6)) ]; then
    echo "esperando o bloco $N do Bitcoin com 6 confirmacoes (topo: $T1 / $T2)"; exit 2
fi
H1=$(curl -s -f -m 20 "$api1/block-height/$N"); H2=$(curl -s -f -m 20 "$api2/block-height/$N")
echo "$H1" | grep -q -E '^[0-9a-f]{64}$' || { echo "hash invalido da fonte 1: $H1"; exit 1; }
[ "$H1" = "$H2" ] || { echo "fontes discordam do bloco $N: $H1 / $H2"; exit 1; }
BTS=$(curl -s -f -m 20 "$api1/block/$H1" | python3 -c 'import sys,json;print(json.load(sys.stdin)["timestamp"])')
BTS=$(date -u -d "@$BTS" +%Y%m%d%H%M%S)
echo "bloco $N do Bitcoin: $H1 ($BTS UTC)"

OUT=$(XOTVS_BTC_ALTURA=$N XOTVS_BTC_HASH=$H1 advplc run lancamento/genese.prw)
TS=$(echo "$OUT" | sed -n 's/^TS=//p'); NONCE=$(echo "$OUT" | sed -n 's/^NONCE=//p')
[ -n "$TS" ] && [ -n "$NONCE" ] || { echo "mineracao da genese falhou: $OUT"; exit 1; }

cp nucleo.prw nucleo.prw.antes-lancamento
sed -i "s/^#define XO_COM_BTC_HASH   \"\"/#define XO_COM_BTC_HASH   \"$H1\"/; s/^#define XO_COM_TS         \"\"/#define XO_COM_TS         \"$TS\"/; s/^#define XO_COM_NONCE      0$/#define XO_COM_NONCE      $NONCE/" nucleo.prw
desfaz() { mv nucleo.prw.antes-lancamento nucleo.prw; echo "lancamento desfeito: $1"; exit 1; }
XOTVS_REDE=comunidade XOTVS_BTC_ALTURA=$N XOTVS_BTC_HASH=$H1 XOTVS_BTC_TS=$BTS \
    advplc run lancamento/confere.prw || desfaz "genese nao confere"
sh testes/rodar.sh > lancamento/testes.log 2>&1 || desfaz "testes falharam (lancamento/testes.log)"
rm -f nucleo.prw.antes-lancamento
echo "rede comunidade lancada: bitcoin $N $H1, genese ts $TS nonce $NONCE"
