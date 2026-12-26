#!/bin/sh
# Teste cruzado (cruzado.py) numa rede local de dois nos, com taxa e contratos valendo; no fim confere que a
# soma de todas as saidas de cada no e exatamente o que foi emitido.
. "$(dirname "$0")/lib.sh"
export XOTVS_CONDICOES=3 XOTVS_BITS=16 XOTVS_CICLO=2
banca=$(cart gerar banca | kv endereco); printf teste > "$TMP/senha"
cfg 1 true "$banca" 127.0.0.1:18802; cfg 2 false "$banca" 127.0.0.1:18801
sed -i 's/"minerar"/"tokens":true,"indice":true,"minerar"/' "$TMP/no1.json" "$TMP/no2.json"
sobe_no 1; sobe_no 2
espera 90 "[ \$(curl -s http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 8 ]" || falha "nao minerou"
XOTVS_NO=127.0.0.1:18801 XOTVS_NO2=127.0.0.1:18802 XOTVS_PASTA="${XOTVS_PASTA:-$TMP/cruz}" XOTVS_BANCA=banca XOTVS_BANCA_HOME="$TMP" XOTVS_BANCA_SENHA="$TMP/senha" \
    XOTVS_COTA=${COTA:-40} python3 "$RAIZ/testes/cruzado.py" || { tail -n 5 "$TMP/n1.log"; falha "cruzado"; }
para_no 1; sleep 3; para_no 2
for n in 1 2; do python3 -I - "$TMP/n$n.db" <<'PY' || falha "no $n: soma das saidas diferente do emitido"
import sqlite3, sys
c = sqlite3.connect(sys.argv[1]); a = c.execute("select max(altura) from blocos").fetchone()[0]; s = c.execute("select sum(valor) from utxo").fetchone()[0]
print(f"OK    soma de todas as saidas = emitido ({s} fatias em {a} blocos)" if s == a * 5000000000 else f"soma {s}, emitido {a * 5000000000}"); sys.exit(s != a * 5000000000)
PY
done
echo "CENARIO CRUZADO PASSOU"
