#!/bin/sh
# Cenario: torneira paga pedidos seguidos sem gasto duplo; limites por endereco, por IP e
# por dia; endereco invalido; no sem torneira.
. "$(dirname "$0")/lib.sh"

CT=$(cart gerar torneira | kv endereco); [ ${#CT} -eq 64 ] || falha "gerar chave da torneira"
cfg 1 true "$CT"
python3 - "$TMP/no1.json" <<'PY'
import json,sys
p=sys.argv[1]; c=json.load(open(p)); c["torneira"]={"chave":"torneira","valor":100000000,"por_dia":5}
json.dump(c,open(p,"w"))
PY
sobe_no 1
espera 60 "[ \$(curl -s -m 5 http://127.0.0.1:18801/torneira | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"saldo\"]))') -ge 1000000000 ]" || falha "torneira nao juntou saldo"
T=$(curl -s -m 5 http://127.0.0.1:18801/torneira)
echo "$T" | python3 -c "import sys,json;d=json.load(sys.stdin);assert d['ativa'] is True and d['valor']==100000000 and d['endereco']=='$CT' and d['por_dia']==5" || falha "GET /torneira: $T"
ok "torneira ativa, abastecida pela mineracao do no"

pede() { curl -s -m 5 -X POST -H 'Content-Type: application/json' $2 -d "{\"endereco\":\"$1\"}" http://127.0.0.1:18801/torneira; }
E1=$(printf '1%.0s' $(seq 64)); E2=$(printf '2%.0s' $(seq 64)); E3=$(printf '3%.0s' $(seq 64))
E4=$(printf '4%.0s' $(seq 64)); E5=$(printf '5%.0s' $(seq 64)); E6=$(printf '6%.0s' $(seq 64)); E7=$(printf '7%.0s' $(seq 64))
for E in $E1 $E2 $E3; do R=$(pede $E); echo "$R" | grep -q '"ok":true' || falha "pedido $E: $R"; done
for E in $E1 $E2 $E3; do
    espera 60 "curl -s -m 5 http://127.0.0.1:18801/utxos/$E | grep -q ':100000000:'" || falha "torneira nao pagou $E"
done
ok "tres pedidos seguidos pagos, sem gasto duplo"

R=$(pede $E1); echo "$R" | grep -q '"erro":"limite"' || falha "mesmo endereco no mesmo dia: $R"
R=$(pede $E4 "-H CF-Connecting-IP:203.0.113.7"); echo "$R" | grep -q '"ok":true' || falha "primeiro pedido do IP: $R"
R=$(pede $E5 "-H CF-Connecting-IP:203.0.113.7"); echo "$R" | grep -q '"erro":"limite"' || falha "segundo pedido do mesmo IP: $R"
ok "um pedido por endereco e por IP publico por dia"

R=$(pede $E6); echo "$R" | grep -q '"ok":true' || falha "quinto pedido do dia: $R"
R=$(pede $E7); echo "$R" | grep -q '"erro":"esgotada"' || falha "sexto pedido do dia (por_dia 5): $R"
ok "teto diario"

R=$(pede "abc"); echo "$R" | grep -q '"erro":"endereco"' || falha "endereco invalido: $R"
R=$(pede "$(printf 'G%.0s' $(seq 64))"); echo "$R" | grep -q '"erro":"endereco"' || falha "endereco fora do hex: $R"
for Q in 584f544b01030000000000000001$(printf 'ab%.0s' $(seq 18)) 584f544b010100000000000186a00250524553554e544f000000000000000000; do
    R=$(pede "$Q"); echo "$R" | grep -q '"erro":"endereco"' || falha "torneira assinaria um comando de token: $R"
done
ok "endereco invalido ou comando de token recusado"

cfg 2 false "$CT"
sobe_no 2
R=$(curl -s -m 5 -X POST -H 'Content-Type: application/json' -d "{\"endereco\":\"$E1\"}" http://127.0.0.1:18802/torneira)
echo "$R" | grep -q '"erro":"sem_torneira"' || falha "no sem torneira: $R"
curl -s -m 5 http://127.0.0.1:18802/torneira | grep -q '"ativa":false' || falha "GET /torneira no no sem torneira"
ok "no sem torneira avisa"
echo "CENARIO TORNEIRA PASSOU"
