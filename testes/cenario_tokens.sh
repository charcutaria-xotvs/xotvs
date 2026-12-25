#!/bin/sh
# Cenario: tokens (TOKENS.md). No 1 com "tokens": true indexa e responde; no 2, sem a chave, so
# acompanha a rede.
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
echo "CENARIO TOKENS PASSOU"
