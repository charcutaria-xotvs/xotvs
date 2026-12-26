#!/bin/sh
# Cenario: rede de 3 nos sob pressao. 440 txs entregues o mais rapido possivel nos tres, 40 delas em
# par que gasta a mesma saida; leitura em massa junto; um no morto com kill -9 tres vezes. No fim: tudo
# confirmado, um so de cada par, mesma cadeia e mesmo saldo nos tres, nenhuma moeda criada ou perdida.
# XOTVS_CONTRATO=1: as mesmas 440 txs, cada uma gastando uma condicao 2 de 2.
# XOTVS_NO3 (opcional): pasta com outra versao do no para rodar no terceiro.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=18 XOTVS_CICLO=5 XOTVS_CONDICOES=1
CA=$(cart gerar alice | kv endereco); CB=$(cart gerar bob | kv endereco); CC=$(cart gerar carol | kv endereco)
P1=127.0.0.1:18801; P2=127.0.0.1:18802; P3=127.0.0.1:18803
cfg 1 true "$CA" $P2 $P3; cfg 2 true "$(printf 'cd%.0s' $(seq 32))" $P1 $P3; cfg 3 true "$(printf 'ce%.0s' $(seq 32))" $P1 $P2
sed -i 's/"minerar":true/"minerar":true,"indice":true/' "$TMP/no1.json" "$TMP/no2.json"
sobe_no 1; sobe_no 2; R=$RAIZ; RAIZ=${XOTVS_NO3:-$RAIZ}; sobe_no 3; RAIZ=$R
espera 40 "curl -s -m 2 $P1/utxos/$CA | grep -q ':5000000000:'" || falha "alice sem saldo"
gera() { (cd "$RAIZ/testes" && XOTVS_MODO=$1 XOTVS_SAIDA="$TMP/$1.txt" XOTVS_NO=$P1 advplc run gera_txs.prw --db-path "$TMP/g.db"); }
DE=$(gera abre | kv condicao); DE=${DE:-$CA}; python3 -I "$RAIZ/testes/estresse.py" txs "$TMP/abre.txt" http://$P1 > /dev/null
q() { curl -s -m 20 "$1/utxos/$2" | grep -oE ':1[0-9]{7}:' | wc -l; }
t=0; while [ "$(q $P1 $DE)" != 400 ] && [ $t -lt ${XOTVS_PRAZO:-40} ]; do sleep 1; t=$((t + 1)); done; [ "$(q $P1 $DE)" = 400 ] || falha "saida nao foi partida em 400"
# espera a divisao ficar funda: numa troca de ramo a saida some por instantes
A=$(st 1 altura); espera 40 "[ \$(curl -s -m 5 $P1/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge $((A + 6)) ]"
gera gasta; [ "$(wc -l < "$TMP/gasta.txt")" = 440 ] || falha "esperava 440 txs"
ok "440 txs assinadas"

python3 -I "$RAIZ/testes/estresse.py" ler http://$P2 15 8 /status "/blocos?desde=1" "/historico/$CA" "/utxos/$CA" > "$TMP/ler.txt" & LER=$!
T0=$(date +%s)
python3 -I "$RAIZ/testes/estresse.py" txs "$TMP/gasta.txt" http://$P1 http://$P2 http://$P3 & ENV=$!
for i in 1 2 3; do sleep 2; kill -9 "$PID_2"; wait "$PID_2" 2>/dev/null; sobe_no 2; done; ok "no 2 morto com kill -9 e religado 3 vezes"
wait $ENV
pronto() { [ $(($(q $1 $CB) + $(q $1 $CC))) = 400 ]; }
t=0; while ! pronto $P1 && [ $t -lt ${XOTVS_PRAZO:-100} ]; do sleep 1; t=$((t + 1)); done
pronto $P1 || falha "confirmadas: $(q $P1 $CB) para bob, $(q $P1 $CC) para carol, mempools $(st 1 mempool) $(st 2 mempool) $(st 3 mempool), filas $(st 1 fila) $(st 2 fila) $(st 3 fila), alturas $(st 1 altura) $(st 2 altura) $(st 3 altura)"
ok "400 de 400 saidas pagas em $(($(date +%s) - T0)) s: $(q $P1 $CB) a bob, $(q $P1 $CC) a carol; cada par conflitante pagou uma vez"
wait $LER; echo "leitura no no 2 durante a carga:"; cat "$TMP/ler.txt"

igual() { a=$(($(st 1 altura) - 3)); h=$(curl -s -m 9 $P1/bloco/$a | cksum); [ "$h" = "$(curl -s -m 9 $P2/bloco/$a | cksum)" ] && [ "$h" = "$(curl -s -m 9 $P3/bloco/$a | cksum)" ]; }
t=0; until igual || [ $t -ge ${XOTVS_PRAZO:-40} ]; do sleep 1; t=$((t + 1)); done; igual || falha "nos em cadeias diferentes: $(st 1 altura) $(st 2 altura) $(st 3 altura)"
t=0; until { pronto $P2 && pronto $P3; } || [ $t -ge ${XOTVS_PRAZO:-30} ]; do sleep 1; t=$((t + 1)); done
pronto $P2 && pronto $P3 || falha "sem os 400 pagamentos: no 2 $(q $P2 $CB)+$(q $P2 $CC), no 3 $(q $P3 $CB)+$(q $P3 $CC)"
echo "nos 2 e 3 completos ${t}s depois"
ok "mesma cadeia e mesmos pagamentos nos tres nos (altura $a)"
espera ${XOTVS_PRAZO:-20} "curl -s -m 5 $P1/status | grep -q '\"mempool\":0' && curl -s -m 5 $P2/status | grep -q '\"mempool\":0'" || falha "sobraram txs na mempool: $(st 1 mempool) $(st 2 mempool)"
for n in 1 2 3; do para_no $n; done
python3 -I - "$TMP" <<'PY' || falha "banco"
import sqlite3, sys
for n in "123":
    c = sqlite3.connect(f"{sys.argv[1]}/n{n}.db")
    alt = c.execute("select max(altura) from cadeia").fetchone()[0]
    assert c.execute("pragma quick_check").fetchone()[0] == "ok", n
    assert c.execute("select sum(valor) from utxo").fetchone()[0] == alt * 5000000000, ("emissao", n)
PY
ok "bancos integros; soma de todos os saldos igual a emissao, nem uma fatia a mais ou a menos"
echo "CENARIO ESTRESSE PASSOU"
