#!/bin/sh
# Cenario: um no minerando sozinho; lixo, consulta de blocos e reinicio.
. "$(dirname "$0")/lib.sh"
A=$(printf 'a%.0s' $(seq 64))
GENESE="0|$(printf '0%.0s' $(seq 64))|20261206000000|12|$(printf '' | sha256sum | cut -c1-64)|0"

cfg 1 true "$A"
sobe_no 1
ok "no 1 subiu"
espera 30 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 3 ]" || falha "altura nao chegou a 3"
ok "minerou ate altura >= 3"

[ "$(st 1 rede)" = "local-12" ] || falha "rede errada no status: $(st 1 rede)"
curl -s -m 5 http://127.0.0.1:18801/ | grep -q "charcutaria" || falha "explorador nao servido em /"
M=$(curl -s -m 5 http://127.0.0.1:18801/supply/maximo)
echo "$M" | grep -Eq '^[0-9]+\.[0-9]{8}$' || falha "supply/maximo nao e numero: $M"
C=$(curl -s -m 5 http://127.0.0.1:18801/supply/circulante)
python3 -c "import sys;c=float('$C');sys.exit(0 if 150<=c<=float('$M') else 1)" || falha "circulante fora da faixa: $C"
B=$(curl -s -m 5 http://127.0.0.1:18801/bloco/1 | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['altura'],len(d['hash']))")
[ "$B" = "1 64" ] || falha "bloco/1 sem altura e hash: $B"
ok "status com rede, explorador, supply e bloco por altura"

N=0; for i in $(seq 220); do curl -s -m 5 -X POST -H 'Content-Type: application/json' -H 'CF-Connecting-IP: 203.0.113.9' -d '{"tx":"abc"}' http://127.0.0.1:18801/tx | grep -q '"erro":"limite"' && N=$((N+1)); done
[ "$N" -ge 1 ] || falha "limite por IP nao barrou (barradas: $N de 220)"
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -d '{"tx":"abc"}' http://127.0.0.1:18801/tx)
echo "$R" | grep -q '"erro":"limite"' && falha "endereco privado sem cabecalho foi limitado: $R"
ok "limite de escrita por IP publico ($N de 220 barradas); rede interna livre"
sleep 10
N=0; for i in $(seq 220); do curl -s -m 5 -X POST -H 'Content-Type: application/json' -H "CF-Connecting-IP: 2001:db8:1:2:aa:$i::1" -d '{"tx":"abc"}' http://127.0.0.1:18801/tx | grep -q '"erro":"limite"' && N=$((N+1)); done
[ "$N" -ge 1 ] || falha "limite por /64 IPv6 nao barrou (barradas: $N de 220)"
ok "limite por prefixo /64 em IPv6 ($N de 220 barradas)"

Z=$(printf '0%.0s' $(seq 64))
for i in 1 2 3 4 5 6; do
    curl -s -m 5 -X POST -H 'Content-Type: application/json' \
        -d "{\"bloco\":\"5|$(printf '%064x' $i)|20261206000001|12|$Z|0\",\"origem\":\"192.0.2.1:80\"}" http://127.0.0.1:18801/bloco > /dev/null
done
espera 15 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"fila\"]))') = 0 ]" \
    || falha "orfaos sem esforco com origem que nao responde travaram o job"
ok "orfao sem prova de esforco nao faz o no baixar de origem desconhecida"
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -d '{"bloco":"a b"}' http://127.0.0.1:18801/bloco)
echo "$R" | grep -q '"erro":"charset"' || falha "lixo nao rejeitado: $R"
curl -s -m 2 http://127.0.0.1:18801/status > /dev/null || falha "no caiu depois do lixo"
ok "lixo rejeitado com charset, no de pe"

P=$(curl -s -m 5 "http://127.0.0.1:18801/blocos?desde=0" | python3 -c "import sys,json;print(json.load(sys.stdin)['blocos'].split(',')[0])")
[ "$P" = "$GENESE" ] || falha "primeiro bloco nao e a genese: $P"
ok "blocos desde 0 comeca na genese"

python3 "$RAIZ/testes/peer_falso.py" 18872 & FALSO=$!
espera 10 "curl -s -m 2 http://127.0.0.1:18872/" || falha "peer falso nao subiu"
ORFAO="5|$(printf 'b%.0s' $(seq 64))|20261205000000|3|$(printf '' | sha256sum | cut -c1-64)|1"
curl -s -m 5 -X POST -H 'Content-Type: application/json' -d "{\"bloco\":\"$ORFAO\",\"origem\":\"127.0.0.1:18872\"}" http://127.0.0.1:18801/bloco > /dev/null
sleep 3
H=$(st 1 altura); sleep 10
[ "$(st 1 altura)" -gt "$H" ] || { kill $FALSO; falha "no parou de minerar depois do peer falso"; }
kill $FALSO
ok "peer que devolve lixo infinito nao trava o job"

H=$(st 1 altura)
para_no 1
sobe_no 1
[ "$(st 1 altura)" -ge "$H" ] || falha "altura voltou atras depois do reinicio"
para_no 1
N=$(python3 -c "import sqlite3;print(sqlite3.connect('$TMP/n1.db').execute('select count(*) from blocos where altura=0').fetchone()[0])")
[ "$N" = "1" ] || falha "genese duplicada: $N"
ok "reinicio retoma do banco sem duplicar a genese"
python3 -c 'import socket,time;s=socket.socket();s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);s.bind(("127.0.0.1",18801));s.listen();time.sleep(30)' &
OCUPA=$!; sleep 1
(cd "$RAIZ" && XOTVS_CONFIG="$TMP/no1.json" timeout 60 advplc run xotvs.prw --db-path "$TMP/n1.db" >> "$TMP/n1.log" 2>&1)
RC=$?; kill $OCUPA
[ "$RC" != 0 ] && [ "$RC" != 124 ] || falha "porta ocupada: no seguiu vivo sem servir (rc=$RC)"
ok "porta ocupada: no encerra com erro"
cfg 2 true "$A"
XOTVS_CHECKPOINTS="1:$(printf 'f%.0s' $(seq 64))" sobe_no 2
sleep 8
[ "$(st 2 altura)" = "0" ] || falha "ponto de controle ignorado: no 2 passou da altura 0 ($(st 2 altura))"
para_no 2
ok "ponto de controle: bloco diferente na altura marcada e recusado pelo no"
echo "CENARIO NO UNICO PASSOU"
