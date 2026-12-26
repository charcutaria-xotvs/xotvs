#!/bin/sh
# Cenario: servicos sobre a cadeia (no 2.2.0). No 1 com "indice": true responde /tx e /historico;
# no 2, sem ele, recusa. Pagamento a varios destinos, registro de documento, leitura por outros
# sites (CORS) so nos GET.
. "$(dirname "$0")/lib.sh"

CA=$(cart gerar alice | kv endereco); CB=$(cart gerar bob | kv endereco); CC=$(cart gerar carol | kv endereco)
cfg 1 true "$CA"; sed -i 's/"minerar"/"ocultar_privados":true,"minerar"/' "$TMP/no1.json"   # sem isso, /peers nao abre a outros sites
python3 - "$TMP/no1.json" <<'PY'
import json,sys
p=sys.argv[1]; c=json.load(open(p)); c["indice"]=True
json.dump(c,open(p,"w"))
PY
cfg 2 false "$CB" 127.0.0.1:18801
sobe_no 1; sobe_no 2
N1=http://127.0.0.1:18801; N2=http://127.0.0.1:18802
espera 30 "curl -s -m 2 $N1/utxos/$CA | grep -q ':5000000000:'" || falha "alice sem saldo"
recusa() { echo "$2" | grep -q "^erro=$1" && [ "$3" -ne 0 ] || falha "esperava $1: $2"; }

for r in tx/$CA historico/$CA; do
    R=$(curl -s -m 5 $N2/$r); echo "$R" | grep -q '"erro":"sem_indice"' || falha "no sem indice em /$r: $R"
done
R=$(curl -s -m 5 "$N1/tx/x%27%20OR%20%271%27=%271"); echo "$R" | grep -q '"erro":"tx"' || falha "id hostil: $R"
R=$(curl -s -m 5 "$N1/historico/$CA?antes=1:2)%20OR%20(1=1"); echo "$R" | grep -q '"erro":"endereco"' || falha "cursor hostil: $R"
ok "no sem indice recusa; id e cursor hostis recusados"

pagar() { (export XOTVS_PAGAMENTOS="$1"; cart pagar alice); }
O=$(pagar "$CB:100,x:5"); recusa destino_invalido "$O" $?
O=$(pagar "$CB:100,$CC:0"); recusa valor_invalido "$O" $?
O=$(pagar "$CB:100,$CC:1,5"); recusa pagamentos_invalidos "$O" $?
O=$(pagar "$CB:100,"); recusa pagamentos_invalidos "$O" $?
O=$(pagar "$CB:9999999999999999"); recusa valor_invalido "$O" $?
O=$(pagar "$CB:100,584f544b01030000000000000001$(printf 'ab%.0s' $(seq 18)):1"); recusa destino_invalido "$O" $?
O=$(pagar "$CB:999999999999999"); recusa saldo_insuficiente "$O" $?
O=$(pagar "$(for i in $(seq 101); do printf '%s:1,' "$CB"; done | sed 's/,$//')"); recusa pagamentos_invalidos "$O" $?
[ "$(st 1 mempool)" = 0 ] || falha "algo foi enviado nos casos de erro"
ok "pagamento com qualquer linha invalida nao envia nada"

O=$(pagar "$CB:100000000,$CC:250") || falha "pagar: $O"
X=$(echo "$O" | kv enviado); [ ${#X} -eq 64 ] || falha "pagar sem txid: $O"
espera 40 "curl -s -m 5 $N1/tx/$X | grep -q '\"estado\":\"confirmada\"'" || falha "tx nao confirmada: $(curl -s -m 5 $N1/tx/$X)"
curl -s -m 5 $N1/tx/$X | python3 -c "
import sys,json;d=json.load(sys.stdin);s=d['saidas'].split(',')
assert d['ok'] and s[:2]==['100000000:$CB','250:$CC'] and s[2].endswith('$CA') and d['n_saidas']==3 and d['confirmacoes']>=1, d
e=[int(x.split(':')[2]) for x in d['entradas'].split(',')]
taxa=sum(e)-sum(int(x.split(':')[0]) for x in s)
assert (0<taxa<=100000000 if '${XOTVS_CONDICOES:-}' else taxa==0) and len(d['horario'])==14, d" || falha "tx: $(curl -s -m 5 $N1/tx/$X)"
curl -s -m 5 $N1/historico/$CB | grep -q ":$X:100000000:0" || falha "historico de bob: $(curl -s -m 5 $N1/historico/$CB)"
curl -s -m 5 $N2/utxos/$CC | grep -q ':250:' || espera 20 "curl -s -m 5 $N2/utxos/$CC | grep -q ':250:'" || falha "no 2 nao viu o pagamento"
ok "um pagamento, dois destinos: /tx e /historico conferem"

H=$(sha256sum "$RAIZ/README.md" | cut -c1-64)
doc() { (export XOTVS_HASH="$2"; cart "$1" alice); }
O=$(doc documento "$H"); recusa sem_registro "$O" $?
O=$(doc documento abc); recusa documento_invalido "$O" $?
O=$(doc registrar abc); recusa destino_invalido "$O" $?
espera 20 "[ \$(curl -s -m 2 $N1/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"mempool\"]))') = 0 ]"
O=$(doc registrar "$H") || falha "registrar: $O"
X=$(echo "$O" | kv enviado)
espera 40 "curl -s -m 5 $N1/utxos/$H | grep -q '$X:0:1:'" || falha "registro nao entrou"
A1=$(curl -s -m 5 $N1/utxos/$H | python3 -c "import sys,json;print(json.load(sys.stdin)['utxos'].split(':')[3])")
espera 20 "[ \$(curl -s -m 2 $N1/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"mempool\"]))') = 0 ]"
O=$(doc registrar "$H") || falha "segundo registro: $O"
espera 40 "curl -s -m 5 $N1/utxos/$H | grep -q ','" || falha "segundo registro nao entrou"
O=$(doc documento "$H") || falha "conferir: $O"
[ "$(echo "$O" | kv txid)" = "$X" ] && [ "$(echo "$O" | kv altura)" = "$A1" ] || falha "conferir nao trouxe o registro mais antigo: $O"
ok "documento registrado e conferido; vale o registro mais antigo"

for r in status supply "blocos?desde=0" bloco/1 peers utxos/$CA torneira tokens/abc tokens/saldo/$CA tx/$X historico/$CA; do
    curl -s -m 5 -D "$TMP/h" -o "$TMP/b" "$N1/$r"
    grep -qi '^access-control-allow-origin: \*' "$TMP/h" && grep -qi '^content-type: application/json' "$TMP/h" && python3 -m json.tool "$TMP/b" > /dev/null || falha "CORS em /$r"
done
for r in tx bloco peers torneira; do
    curl -s -m 5 -D - -o /dev/null -X POST -H 'Content-Type: application/json' -d '{}' $N1/$r | grep -qi 'access-control' && falha "POST /$r aberto a outros sites"
done
for r in circulante total maximo; do
    curl -s -m 5 -D - -o /dev/null $N1/supply/$r | grep -qi '^content-type: text/plain' || falha "/supply/$r deixou de ser texto"
done
ok "consultas abertas a outros sites; envios fechados"
# o Cloudflare reescreve script sem essa marca, e a CSP da pagina bloqueia o que ele poe no lugar
grep '<script' "$RAIZ/explorador.html" | grep -qv 'data-cfasync="false"' && falha "script do explorador sem data-cfasync"
echo "CENARIO SERVICOS PASSOU"
