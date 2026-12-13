#!/bin/sh
# Cenario: troca de peers, no sem endereco publico e peer de outra rede (ciclo de 3 s).
. "$(dirname "$0")/lib.sh"
export XOTVS_CICLO=3
A=$(printf 'a%.0s' $(seq 64))
peers() { curl -s -m 5 "http://127.0.0.1:1880$1/peers" | python3 -c "import sys,json;print(json.load(sys.stdin)['peers'])"; }

cfg 1 true "$A"
sed -i 's/"minerar":true}/"minerar":true,"ocultar_privados":true}/' "$TMP/no1.json"
cfg 2 false "$A" 127.0.0.1:18801
# no 3 sem endereco publico: conhece so o 2, ninguem lhe envia nada
printf '{"porta":18803,"eu":"","peers":["127.0.0.1:18802"],"endereco_minerador":"%s","minerar":false}\n' "$A" > "$TMP/no3.json"
sobe_no 1
espera 30 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 3 ]" || falha "no 1 nao minerou"
sobe_no 2
sobe_no 3

conhece() { python3 -c "import sqlite3,sys;sys.exit(0 if sqlite3.connect('$TMP/n$1.db').execute('select 1 from peers where endereco=?',('$2',)).fetchone() else 1)"; }
espera 30 "python3 -c \"import sqlite3,sys;sys.exit(0 if sqlite3.connect('$TMP/n1.db').execute('select 1 from peers where endereco=?',('127.0.0.1:18802',)).fetchone() else 1)\"" || falha "no 1 nao aprendeu o no 2 pelo anuncio"
ok "no 2 se anunciou ao no 1"
[ "$(peers 1)" = "" ] || falha "no 1 com ocultar_privados revelou peers internos: $(peers 1)"
ok "ocultar_privados: /peers nao revela enderecos internos"
espera 30 "curl -s -m 5 http://127.0.0.1:18803/peers | grep -q 127.0.0.1:18801" || falha "no 3 nao aprendeu o no 1 pela troca de peers"
ok "no 3 aprendeu o no 1 pela lista do no 2"
conhece 1 127.0.0.1:18803 && falha "no sem endereco publico apareceu como peer do no 1"
ok "no sem endereco publico nao vira peer de ninguem"
H1=$(st 1 altura)
espera 40 "[ \$(curl -s -m 2 http://127.0.0.1:18803/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge $H1 ]" || falha "no 3 nao chegou a altura $H1 do no 1 (esta em $(st 3 altura))"
ok "no sem endereco publico acompanha a cadeia pela sincronizacao periodica"

# no 4 em outra rede (16 bits) se anuncia ao no 1
cfg 4 false "$A" 127.0.0.1:18801
(cd "$RAIZ" && XOTVS_BITS=16 XOTVS_CONFIG="$TMP/no4.json" exec advplc run xotvs.prw --db-path "$TMP/n4.db" >> "$TMP/n4.log" 2>&1) &
PID_4=$!
espera 20 "curl -s -m 2 http://127.0.0.1:18804/status" || falha "no 4 nao subiu"
sleep 12
conhece 1 127.0.0.1:18804 && falha "no de outra rede virou peer do no 1"
ok "peer de outra rede recusado"
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -d '{"peer":"x y"}' http://127.0.0.1:18801/peers)
echo "$R" | grep -q '"erro":"peer"' || falha "peer invalido aceito: $R"
ok "peer com endereco invalido recusado na hora"
# Vindo da internet (header da Cloudflare): endereco interno e recusado (SSRF), publico passa.
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -H 'Cf-Connecting-Ip: 8.8.8.8' -d '{"peer":"192.168.0.10:5432"}' http://127.0.0.1:18801/peers)
echo "$R" | grep -q '"erro":"peer"' || falha "endereco interno anunciado da internet aceito: $R"
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -H 'Cf-Connecting-Ip: 8.8.8.8' -d '{"peer":"8.8.4.4:18801"}' http://127.0.0.1:18801/peers)
echo "$R" | grep -q '"erro":"peer"' && falha "peer publico anunciado da internet recusado: $R"
ok "da internet: endereco interno recusado, publico aceito"
echo "CENARIO PEERS PASSOU"
