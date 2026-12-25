#!/bin/sh
# Cenario: tokens (TOKENS.md). No 1 com "tokens": true indexa e responde; no 2, sem a chave, so
# acompanha a rede. A carteira de terminal emite, transfere e queima.
. "$(dirname "$0")/lib.sh"

CA=$(cart gerar alice | kv endereco); [ ${#CA} -eq 64 ] || falha "gerar alice"
CB=$(cart gerar bob | kv endereco); [ ${#CB} -eq 64 ] || falha "gerar bob"
cfg 1 true "$CA"
python3 - "$TMP/no1.json" <<'PY'
import json,sys
p=sys.argv[1]; c=json.load(open(p)); c["tokens"]=True
json.dump(c,open(p,"w"))
PY
cfg 2 false "$CB" 127.0.0.1:18801
sobe_no 1; sobe_no 2
N1=http://127.0.0.1:18801; N2=http://127.0.0.1:18802
# campo <url> <nome>: um campo da resposta JSON
campo() { curl -s -m 5 "$1" | python3 -c "import sys,json;v=json.load(sys.stdin)['$2'];print(int(v) if isinstance(v,float) else v)"; }

espera 30 "curl -s -m 2 $N1/tokens/saldo/$CA | python3 -c 'import sys,json;assert json.load(sys.stdin)[\"indexado\"]>=3'" || falha "indexador nao andou: $(curl -s -m 5 $N1/tokens/saldo/$CA)"
A=$(st 1 altura); I=$(campo $N1/tokens/saldo/$CA indexado)
[ $((A - I)) -le 3 ] || falha "indexado $I longe da altura $A"
R=$(curl -s -m 5 $N1/tokens/saldo/$CA); echo "$R" | grep -q '"ok":true' && echo "$R" | grep -q '"tokens":""' || falha "sem tokens: $R"
ok "no com tokens ligado indexa a cadeia"

R=$(curl -s -m 5 $N1/tokens/abc); echo "$R" | grep -q '"erro":"token"' || falha "id invalido: $R"
R=$(curl -s -m 5 $N1/tokens/$(printf 'ab%.0s' $(seq 18))); echo "$R" | grep -q '"erro":"token"' || falha "id inexistente: $R"
R=$(curl -s -m 5 $N1/tokens/saldo/abc); echo "$R" | grep -q '"erro":"endereco"' || falha "endereco invalido: $R"
R=$(curl -s -m 5 "$N1/tokens/x%27%20OR%20%271%27=%271"); echo "$R" | grep -q '"erro":"token"' || falha "id hostil: $R"
ok "id e endereco invalidos recusados"

for u in tokens/abc tokens/saldo/$CA; do
    R=$(curl -s -m 5 $N2/$u); echo "$R" | grep -q '"erro":"sem_tokens"' || falha "no sem tokens em /$u: $R"
done
espera 30 "[ \$(curl -s -m 2 $N2/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 3 ]" || falha "no 2 nao sincronizou"
ok "no sem tokens recusa as rotas e acompanha a rede"

# tok <acao> <carteira> [destino] [no], com XOTVS_SIMBOLO etc. no ambiente
tok() { cart "$1" "$2" "${3:-}" "" "${4:-127.0.0.1:18801}"; }
# saldo_e <endereco> <id> <quantidade>: espera o saldo do token chegar ao valor
saldo_e() { espera 30 "curl -s -m 5 $N1/tokens/saldo/$1 | grep -q '$2:PRESUNTO:2:$3[,\"]'" || falha "saldo de $1 nao chegou a $3: $(curl -s -m 5 $N1/tokens/saldo/$1)"; }
# recusa <codigo> <saida> <rc>
recusa() { echo "$2" | grep -q "^erro=$1" && [ "$3" -ne 0 ] || falha "esperava $1: $2"; }

O=$(XOTVS_SIMBOLO=XOTVS XOTVS_QUANTIDADE=10 tok emitir alice); recusa simbolo_invalido "$O" $?
O=$(XOTVS_SIMBOLO=PRESUNTO XOTVS_CASAS=9 XOTVS_QUANTIDADE=10 tok emitir alice); recusa simbolo_invalido "$O" $?
O=$(XOTVS_SIMBOLO=PRESUNTO XOTVS_QUANTIDADE=1,5 tok emitir alice); recusa quantidade_invalida "$O" $?
O=$(XOTVS_SIMBOLO=PRESUNTO XOTVS_CASAS=2 XOTVS_QUANTIDADE=10 tok emitir alice "" 127.0.0.1:18802); recusa sem_tokens "$O" $?
O=$(tok tokens alice "" 127.0.0.1:18802); recusa sem_tokens "$O" $?
ok "emissao invalida ou em no sem tokens recusada"

O=$(XOTVS_SIMBOLO=PRESUNTO XOTVS_CASAS=2 XOTVS_QUANTIDADE=100000 tok emitir alice); C=$?
T=$(echo "$O" | kv id_token); X=$(echo "$O" | kv enviado)
[ $C -eq 0 ] && [ ${#T} -eq 36 ] && [ "$T" = "$(echo "$X" | cut -c1-36)" ] || falha "emitir: $O"
saldo_e "$CA" "$T" 100000
[ "$(tok tokens alice | kv token)" = "$T:PRESUNTO:2:100000" ] || falha "carteira tokens: $(tok tokens alice)"
R=$(curl -s -m 5 $N1/tokens/$T)
echo "$R" | python3 -c "import sys,json;d=json.load(sys.stdin);assert d['ok'] is True and d['simbolo']=='PRESUNTO' and d['casas']==2 and d['emitido']=='100000' and d['queimado']=='0' and d['emissor']=='$CA' and d['txid']=='$X'" || falha "GET /tokens/id: $R"
ok "alice emitiu 1000,00 PRESUNTO"

export XOTVS_ID_TOKEN=$T
O=$(XOTVS_QUANTIDADE=999999 tok transferir alice "$CB"); recusa saldo_token_insuficiente "$O" $?
O=$(XOTVS_QUANTIDADE=0 tok transferir alice "$CB"); recusa quantidade_invalida "$O" $?
O=$(XOTVS_QUANTIDADE=1 tok transferir alice abc); recusa destino_invalido "$O" $?
O=$(XOTVS_ID_TOKEN=abc XOTVS_QUANTIDADE=1 tok transferir alice "$CB"); recusa token_invalido "$O" $?
Q=584f544b01030000000000000001$T
O=$(cart enviar alice "$Q" 1); recusa destino_invalido "$O" $?
O=$(XOTVS_QUANTIDADE=1 tok transferir alice "$Q"); recusa destino_invalido "$O" $?
[ "$(st 1 mempool)" = 0 ] || falha "algo foi enviado nos casos de erro"
ok "erros nao enviam nada; pagamento para um comando de queima recusado"

O=$(XOTVS_QUANTIDADE=2500 tok transferir alice "$CB") || falha "transferir: $O"
saldo_e "$CB" "$T" 2500; saldo_e "$CA" "$T" 97500
ok "alice transferiu 25,00 para bob"

O=$(XOTVS_QUANTIDADE=1 tok transferir bob "$CA"); recusa saldo_insuficiente "$O" $?
O=$(cart enviar alice "$CB" 100000000) || falha "enviar XOTVS: $O"
espera 30 "curl -s -m 5 $N1/utxos/$CB | grep -q ':100000000:'" || falha "bob nao recebeu XOTVS"
saldo_e "$CA" "$T" 97500; saldo_e "$CB" "$T" 2500
ok "pagar XOTVS nao move tokens"

O=$(XOTVS_QUANTIDADE=500 tok queimar bob) || falha "queimar: $O"
saldo_e "$CB" "$T" 2000
R=$(campo $N1/tokens/$T queimado); [ "$R" = 500 ] || falha "queimado: $R"
ok "bob queimou 5,00"
echo "CENARIO TOKENS PASSOU"
