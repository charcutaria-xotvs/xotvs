#!/bin/sh
# Roda cada testes/teste_*.prw com HOME e banco temporarios, na rede local (12 bits,
# reajuste a cada 5 blocos: so o teste de reajuste passa da altura 4).
set -e
cd "$(dirname "$0")"
for t in teste_*.prw; do
    tmp=$(mktemp -d)
    echo "== $t"
    HOME=$tmp ADVPP_PQ_PASS=teste TZ=UTC XOTVS_REDE=local XOTVS_BITS=12 XOTVS_JANELA=5 XOTVS_ALVO=60 XOTVS_CONDICOES=10 advplc run "$t" --db-path "$tmp/t.db"
    rm -rf "$tmp"
done
if command -v node > /dev/null; then
    echo "== teste_qr.cjs"; node teste_qr.cjs
else
    echo "== teste_qr.cjs pulado (sem node)"
fi
echo "TODOS OS TESTES PASSARAM"
