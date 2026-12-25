#!/bin/sh
# Cenario: carteira no navegador (carteira_web.prw) so em 127.0.0.1, protegida por token
# de sessao e pela origem; mostra saldo, envia, cria carteira nova.
. "$(dirname "$0")/lib.sh"

CA=$(cart gerar alice | kv endereco); CB=$(cart gerar bob | kv endereco)
cfg 1 true "$CA"
python3 - "$TMP/no1.json" <<'PY'
import json,sys
p=sys.argv[1]; c=json.load(open(p)); c["tokens"]=True
json.dump(c,open(p,"w"))
PY
sobe_no 1
espera 30 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 2 ]" || falha "no nao minerou"

TOK=$(head -c 32 /dev/urandom | sha256sum | cut -c1-64)
W=http://127.0.0.1:18879
sobe_carteira() {
    (cd "$RAIZ" && XOTVS_CARTEIRA=$1 XOTVS_NO=127.0.0.1:18801 XOTVS_TOKEN=$TOK XOTVS_PORTA=18879 \
        exec advplc run carteira_web.prw >> "$TMP/w.log" 2>&1) &
    PID_W=$!
    espera 20 "curl -s -m 2 $W/" || falha "carteira nao subiu (log: $TMP/w.log)"
}
para_carteira() { kill $PID_W 2>/dev/null; wait $PID_W 2>/dev/null; }
PID_W=""; trap 'para_carteira; limpa' EXIT       # carteira de teste nunca fica para tras
ss -ltn | grep -q '127.0.0.1:18879 ' && falha "porta 18879 ocupada (carteira de teste anterior?)"
api() { m=$1; c=$2; shift 2; curl -s -m 20 -X "$m" -H "X-Carteira-Token: $TOK" -H 'Content-Type: application/json' "$@" "$W$c"; }

sobe_carteira alice
ss -ltn | grep -q '127.0.0.1:18879' || falha "carteira nao escuta em 127.0.0.1"
ss -ltn | grep -E '(\*|0\.0\.0\.0|\[::\]):18879' && falha "carteira escuta em todas as interfaces"
curl -s -m 5 $W/ | grep -q "$TOK" && falha "pagina expoe o token da sessao (DNS rebinding)"
curl -s -m 5 $W/ | grep -q "charcutaria XOTVS" || falha "pagina errada"
ok "carteira so em 127.0.0.1, pagina sem o token da sessao"
for js in qr.js qrcode.js jsQR.js; do
    R=$(curl -s -m 5 -o /dev/null -w '%{http_code} %{content_type}' $W/js/$js)
    echo "$R" | grep -q '^200 .*javascript' || falha "js $js: $R"
done
curl -s -m 5 $W/js/jsQR.js | cmp -s - "$RAIZ/vendor/jsQR.js" || falha "jsQR.js servido difere do vendor"
curl -s -m 5 $W/js/qr.js | cmp -s - "$RAIZ/qr.js" || falha "qr.js servido difere"
for x in outro.js ../carteira.prw; do
    R=$(curl -s -m 5 -o /dev/null -w "%{content_type}" "$W/js/$x"); echo "$R" | grep -qv javascript || falha "rota js serviu $x"
done
ok "codigo do QR servido pela propria carteira, so os tres arquivos"

R=$(curl -s -m 5 -w ' %{http_code}' $W/api/estado); echo "$R" | grep -q '"erro":"acesso".* 403$' || falha "sem token: $R"
R=$(curl -s -m 5 -w ' %{http_code}' -H "X-Carteira-Token: errado" $W/api/estado); echo "$R" | grep -q ' 403$' || falha "token errado: $R"
R=$(api POST /api/enviar -H 'Origin: http://malicioso.exemplo' -d "{\"destino\":\"$CB\",\"valor\":\"1\"}" -w ' %{http_code}')
echo "$R" | grep -q ' 403$' || falha "outra origem com token: $R"
ok "sem token ou de outra origem: 403"

espera 30 "curl -s -m 10 -H 'X-Carteira-Token: $TOK' $W/api/estado | grep -q '\"saldo\":[1-9]'" || falha "estado sem saldo: $(api GET /api/estado)"
R=$(api GET /api/estado)
echo "$R" | python3 -c "import sys,json;d=json.load(sys.stdin);assert d['endereco']=='$CA' and d['nome']=='alice' and d['rede']=='local-12' and d['confirmado']<=d['saldo'] and d['altura']>=2" || falha "estado: $R"
ok "estado: endereco, rede, saldo e confirmado"

R=$(api POST /api/enviar -H "Origin: $W" -d "{\"destino\":\"$CB\",\"valor\":\"100000000\"}")
echo "$R" | grep -q '"ok":true' || falha "enviar: $R"
echo "$R" | python3 -c "import sys,json;assert len(json.load(sys.stdin)['txid'])==64" || falha "enviar sem txid: $R"
espera 30 "curl -s -m 5 http://127.0.0.1:18801/utxos/$CB | grep -q ':100000000:'" || falha "bob nao recebeu"
R=$(api POST /api/enviar -d "{\"destino\":\"$CB\",\"valor\":\"1,5\"}"); echo "$R" | grep -q '"erro":"valor_invalido"' || falha "valor invalido: $R"
R=$(api POST /api/enviar -d "{\"destino\":\"x\",\"valor\":\"1\"}"); echo "$R" | grep -q '"erro":"destino_invalido"' || falha "destino invalido: $R"
R=$(api POST /api/gerar); echo "$R" | grep -q '"erro":"chave_existe"' || falha "gerar com chave existente: $R"
ok "enviou 1 XOTVS; erros de valor, destino e chave existente"

for r in "GET /api/tokens" "GET /api/documento?hash=$CB" "POST /api/pagar" "POST /api/token" "POST /api/documento"; do
    R=$(curl -s -m 5 -w ' %{http_code}' -X ${r% *} -H 'Content-Type: application/json' $W${r#* }); echo "$R" | grep -q ' 403$' || falha "$r sem token: $R"
    curl -s -m 5 -D - -o /dev/null -X ${r% *} -H "X-Carteira-Token: $TOK" $W${r#* } | grep -qi access-control && falha "$r aberto a outros sites"
done
sem_pendente() { espera 30 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"mempool\"]))') = 0 ]"; }
sem_pendente
R=$(api POST /api/pagar -d "{\"pagamentos\":\"$CB:7,$CB:8\"}"); echo "$R" | grep -q '"ok":true' || falha "pagar: $R"
R=$(api POST /api/pagar -d "{\"pagamentos\":\"$CB:7,x:8\"}"); echo "$R" | grep -q '"erro":"destino_invalido"' || falha "pagar invalido: $R"
R=$(api POST /api/pagar -d '{}'); echo "$R" | grep -q '"erro":"pagamentos_invalidos"' || falha "pagar vazio: $R"
espera 30 "curl -s -m 5 http://127.0.0.1:18801/utxos/$CB | grep -q ':1:8:'" || falha "varios destinos nao chegaram"
ok "varios destinos numa transacao; rotas novas exigem o token da sessao"

H=$(sha256sum "$RAIZ/LICENSE" | cut -c1-64)
R=$(api GET "/api/documento?hash=$H"); echo "$R" | grep -q '"registrado":false' || falha "documento sem registro: $R"
R=$(api GET "/api/documento?hash=abc"); echo "$R" | grep -q '"erro":"documento_invalido"' || falha "hash invalido: $R"
sem_pendente
R=$(api POST /api/documento -d "{\"hash\":\"$H\"}"); echo "$R" | grep -q '"ok":true' || falha "registrar: $R"
espera 30 "curl -s -m 10 -H 'X-Carteira-Token: $TOK' '$W/api/documento?hash=$H' | grep -q '\"registrado\":true'" || falha "registro nao apareceu"
ok "documento registrado e conferido pela carteira"

R=$(api POST /api/token -d '{"op":"emitir","simbolo":"xotvs","casas":"0","quantidade":"1"}'); echo "$R" | grep -q '"erro":"simbolo_invalido"' || falha "simbolo: $R"
R=$(api POST /api/token -d '{"op":"apagar"}'); echo "$R" | grep -q '"erro":"operacao"' || falha "operacao: $R"
sem_pendente
R=$(api POST /api/token -d '{"op":"emitir","simbolo":"SALAME","casas":"2","quantidade":"1000"}'); echo "$R" | grep -q '"ok":true' || falha "emitir: $R"
tem() { espera 30 "curl -s -m 10 -H 'X-Carteira-Token: $TOK' $W/api/tokens | grep -q '\"quantidade\":\"$1\"'" || falha "token sem $1: $(api GET /api/tokens)"; }
tem 1000
T=$(api GET /api/tokens | python3 -c "import sys,json;t=json.load(sys.stdin)['tokens'][0];assert t['simbolo']=='SALAME' and t['casas']==2;print(t['id'])") || falha "lista de tokens"
sem_pendente
R=$(api POST /api/token -d "{\"op\":\"transferir\",\"id\":\"$T\",\"quantidade\":\"250\",\"destino\":\"$CB\"}"); echo "$R" | grep -q '"ok":true' || falha "transferir: $R"
tem 750; sem_pendente
R=$(api POST /api/token -d "{\"op\":\"queimar\",\"id\":\"$T\",\"quantidade\":\"50\"}"); echo "$R" | grep -q '"ok":true' || falha "queimar: $R"
tem 700
R=$(api POST /api/token -d "{\"op\":\"queimar\",\"id\":\"$T\",\"quantidade\":\"5000\"}"); echo "$R" | grep -q '"erro":"saldo_token_insuficiente"' || falha "queimar demais: $R"
ok "tokens pela carteira: emitir, transferir e queimar"

para_carteira
sobe_carteira carol
R=$(api GET /api/estado); echo "$R" | grep -q '"endereco":""' || falha "carteira sem chave: $R"
R=$(api POST /api/pagar -d "{\"pagamentos\":\"$CB:7\"}"); echo "$R" | grep -q '"erro":"chave"' || falha "pagar sem chave: $R"
R=$(api GET /api/tokens); echo "$R" | grep -q '"erro":"chave"' || falha "tokens sem chave: $R"
R=$(api POST /api/gerar -H "Origin: $W"); CC=$(echo "$R" | python3 -c "import sys,json;print(json.load(sys.stdin)['endereco'])")
[ ${#CC} -eq 64 ] && [ "$(cart endereco carol | kv endereco)" = "$CC" ] || falha "gerar carol: $R"
R=$(api POST /api/torneira -d '{}'); echo "$R" | grep -q '"erro":"sem_torneira"' || falha "torneira pelo no sem torneira: $R"
para_carteira
ok "carteira nova criada pelo navegador; torneira repassada ao no"
echo "CENARIO CARTEIRA WEB PASSOU"
