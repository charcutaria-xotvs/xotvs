#!/bin/sh
# Cenario: a rede se parte em duas, cada lado minera mais de 10 blocos sozinho, e se junta de novo.
# Todos tem de terminar na cadeia de mais esforco (ate a 2.2.0, separacao assim podia ser definitiva).
# Tambem: se o trabalho do no morre por erro interno, o processo encerra (o servico o religa).
. "$(dirname "$0")/lib.sh"
export XOTVS_CICLO=3 XOTVS_BITS=14
E1=$(printf 'ca%.0s' $(seq 32)); E2=$(printf 'cb%.0s' $(seq 32))
cfg 1 true "$E1"; cfg 2 true "$E2"
sobe_no 1; sobe_no 2
espera 40 "[ \$(curl -s -m 5 127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 25 ] && [ \$(curl -s -m 5 127.0.0.1:18802/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 25 ]" || falha "nao minerou 25 blocos"
[ "$(curl -s 127.0.0.1:18801/bloco/1)" != "$(curl -s 127.0.0.1:18802/bloco/1)" ] || falha "as duas partes deviam ser diferentes desde o bloco 1"
ok "duas cadeias separadas desde o bloco 1: alturas $(st 1 altura) e $(st 2 altura)"
para_no 1; para_no 2
cfg 1 false "$E1" 127.0.0.1:18802; cfg 2 false "$E2" 127.0.0.1:18801
sobe_no 1; sobe_no 2
t=0; until [ "$(st 1 hash)" = "$(st 2 hash)" ] || [ $t -ge 40 ]; do sleep 1; t=$((t + 1)); done
[ "$(st 1 hash)" = "$(st 2 hash)" ] || falha "nao convergiu: $(st 1 altura) $(st 2 altura)"
ok "convergiu em ${t}s na altura $(st 1 altura)"

mkdir "$TMP/q"; cp "$RAIZ"/*.prw "$RAIZ/explorador.html" "$TMP/q/"
python3 -I - "$TMP/q/xotvs.prw" <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read()
a = "        If lTokens\n"; assert s.count(a) == 1
open(p, "w", encoding="utf-8").write(s.replace(a, "        If File('quebra')\n            aCand := Nil\n            aCand:Quebra()\n        EndIf\n" + a))
PY
cfg 3 true "$E1"; (cd "$TMP/q" && XOTVS_CONFIG="$TMP/no3.json" exec advplc run xotvs.prw --db-path "$TMP/n3.db" > "$TMP/n3.log" 2>&1) & PID_3=$!
espera 20 "curl -s -m 2 127.0.0.1:18803/status" || falha "no 3 nao subiu"
touch "$TMP/q/quebra"
espera 15 "! kill -0 $PID_3" || falha "o trabalho do no morreu e o processo continuou de pe"
wait $PID_3 && falha "saiu com codigo 0: o servico nao religaria"
PID_3=; ok "erro interno encerra o processo com codigo de erro"
echo "CENARIO SEPARACAO PASSOU"
