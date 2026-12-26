#!/bin/sh
# Condicoes de gasto em dois nos: 2 de 2, trava por altura e troca por segredo, antes e depois da ativacao.
. "$(dirname "$0")/lib.sh"
export XOTVS_CONDICOES=40 XOTVS_BITS=16 XOTVS_CICLO=3
for c in ana bia caio dora; do eval "$c=\$(cart gerar $c | kv endereco)"; done
cfg 1 true "$ana" 127.0.0.1:18802; cfg 2 false "$bia" 127.0.0.1:18801
sed -i 's/"minerar":true/"minerar":true,"tokens":true/' "$TMP/no1.json"
sobe_no 1; sobe_no 2
gasta() { # condicao alternativa segredo quem destino
    (cd "$RAIZ/testes" && XOTVS_NO=127.0.0.1:1880${NO:-2} XOTVS_COND=$1 XOTVS_ALT=$2 XOTVS_SEGREDO=$3 XOTVS_QUEM=$4 XOTVS_DESTINO=$5 advplc run gasta_condicao.prw --db-path "$TMP/g.db" 2>&1); }
tem() { espera "$3" "curl -s -m 5 http://127.0.0.1:1880$1/utxos/$2 | grep -qE ':[0-9]+:[0-9]+:'"; }
SEG=$(printf '5e%.0s' $(seq 32)); H=$(printf %s "$SEG" | sha256sum | cut -c1-64)
if [ "$(printf '%s\n' "$ana" "$bia" | LC_ALL=C sort | head -1)" = "$ana" ]; then O="$ana=$bia"; Q=ana,bia; else O="$bia=$ana"; Q=bia,ana; fi
C2="C1=2=0=0=$O"; CT="C1=1=0=$H=$bia/1=90=0=$ana"
E2=$(gasta "$C2" "" "" "" "" | kv endereco); ET=$(gasta "$CT" "" "" "" "" | kv endereco)
espera 40 "curl -s http://127.0.0.1:18801/utxos/$ana | grep -q ,"
P=$(cd "$RAIZ" && XOTVS_ACAO=pagar XOTVS_CARTEIRA=ana XOTVS_PAGAMENTOS="$E2:70000000,$ET:90000000" XOTVS_NO=127.0.0.1:18801 advplc run carteira.prw --db-path "$TMP/c.db" 2>&1)
echo "$P" | grep -q '^enviado=' || falha "pagar as condicoes: $P"
tem 2 "$E2" 30 && tem 2 "$ET" 30 || falha "condicoes nao receberam"
if [ "$(st 1 altura)" -lt 22 ]; then
    gasta "$C2" 1 0 $Q "$caio" > /dev/null; sleep 2
    [ "$(st 2 mempool)" = 0 ] || falha "condicao aceita antes da ativacao (altura $(st 1 altura))"
    [ "$(st 1 altura)" -lt 39 ] || falha "rede rapida demais: passou da ativacao durante o teste"
    ok "antes da ativacao: recusada"
else falha "rede rapida demais para testar antes da ativacao"; fi
espera 60 "[ \$(curl -s http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 40 ]" || falha "nao chegou a ativacao"
gasta "$C2" 1 0 ${Q%,*} "$caio" > /dev/null; sleep 2; [ "$(st 2 mempool)" = 0 ] || falha "2 de 2 com uma assinatura so"
gasta "$C2" 1 0 $Q "$caio" > /dev/null
tem 1 "$caio" 30 && tem 2 "$caio" 30 || falha "2 de 2 nao foi paga"
ok "2 de 2: uma assinatura nao basta, duas pagam, nos dois nos"
[ "$(st 1 altura)" -lt 88 ] || falha "rede rapida demais para testar a trava"
gasta "$CT" 2 0 ana "$dora" > /dev/null; sleep 2
curl -s http://127.0.0.1:18802/utxos/$ET | grep -q ':90000000:' || falha "devolucao antes da altura 90"
ok "trava: devolucao antes da altura nao passa"
gasta "$CT" 1 "$SEG" bia "$dora" > /dev/null
tem 1 "$dora" 30 && tem 2 "$dora" 30 || falha "troca por segredo nao foi paga"
ok "troca: quem revela o segredo recebe"
# Pela carteira: propor, conferir, assinar um de cada vez; a proposta anda por arquivo.
c() { (cd "$RAIZ" && XOTVS_ACAO=$1 XOTVS_CARTEIRA=$2 XOTVS_NO=127.0.0.1:18801 XOTVS_CONDICAO=$C3 XOTVS_ARQUIVO="$TMP/p.txt" XOTVS_CONFERE=${3:-} \
    XOTVS_DESTINO=$dora XOTVS_VALOR=30000000 XOTVS_PAGAMENTOS="${E3:-}:100000000" advplc run carteira.prw --db-path "$TMP/c.db" 2>&1); }
C3="C1=2=0=0=$(printf '%s\n' "$ana" "$bia" "$caio" | LC_ALL=C sort | paste -sd=)"
E3=$(c condicao ana | kv endereco_condicao); [ ${#E3} = 64 ] || falha "endereco da condicao: $E3"
espera 30 "curl -s http://127.0.0.1:18801/status | grep -q '\"mempool\":0'"
c pagar ana | grep -q ^enviado= || falha "pagar a condicao"
tem 1 "$E3" 30 || falha "condicao da carteira nao recebeu"
R=$(c propor ana); echo "$R" | grep -q ^proposta= || falha "propor: $R"
R=$(c assinar bia); echo "$R" | grep -q "^paga=30000000:$dora" && echo "$R" | grep -q '^erro=confira' || falha "assinar sem conferir: $R"
I=$(echo "$R" | kv confere)
c assinar dora "$I" | grep -q '^erro=fora_da_condicao' || falha "quem nao esta na condicao assinou"
c assinar bia "$I" | grep -q '^assinaturas=1 de 2' || falha "primeira assinatura"
c assinar bia "$I" | grep -q '^assinaturas=1 de 2' || falha "a mesma pessoa contou duas vezes"
cp "$TMP/p.txt" "$TMP/bom.txt"; U=$(curl -s http://127.0.0.1:18801/utxos/$caio | grep -oE '[0-9a-f]{64}:[0-9]+' | head -1)
python3 -I - "$TMP/p.txt" "$U" <<'PY'
import sys
p, u = sys.argv[1:]; e, resto = open(p).read().split("|", 1)
open(p, "w").write(e + ";" + u + ":" + e.split(":", 2)[2] + "|" + resto)
PY
c assinar caio "$I" | grep -q '^erro=entrada_estranha' || falha "assinou proposta com moeda da propria carteira escondida"
cp "$TMP/bom.txt" "$TMP/p.txt"
R=$(c assinar caio "$I"); echo "$R" | grep -q "^enviado=$I" || falha "segunda assinatura: $R"
espera 30 "curl -s http://127.0.0.1:18802/utxos/$dora | grep -q ':30000000:'" && espera 5 "curl -s http://127.0.0.1:18802/utxos/$E3 | grep -qE ':6[0-9]{7}:'" || falha "2 de 3 pela carteira nao foi paga"
ok "carteira: 2 de 3 proposta, conferida, assinada e paga; troco volta a condicao; proposta com moeda alheia recusada"
# Tokens de uma condicao: emitidos por ana, enviados a ela, tirados com duas assinaturas.
t() { (cd "$RAIZ" && XOTVS_ACAO=$1 XOTVS_CARTEIRA=$2 XOTVS_NO=127.0.0.1:18801 XOTVS_CONDICAO=$C3 XOTVS_ARQUIVO="$TMP/t.txt" XOTVS_SIMBOLO=VALE \
    XOTVS_ID_TOKEN=${K:-} XOTVS_QUANTIDADE=$3 XOTVS_DESTINO=$4 XOTVS_CONFERE=${5:-} advplc run carteira.prw --db-path "$TMP/c.db" 2>&1); }
K=$(t emitir ana 100 "" | kv id_token); [ ${#K} = 36 ] || falha "emitir"
espera 30 "curl -s http://127.0.0.1:18801/tokens/saldo/$ana | grep -q VALE" && t transferir ana 40 "$E3" | grep -q ^enviado= || falha "tokens para a condicao"
espera 30 "curl -s http://127.0.0.1:18801/tokens/saldo/$E3 | grep -q ':40\"'" || falha "a condicao nao recebeu os tokens"
t condicao bia 0 "" | grep -q "^token=$K:VALE:0:40" || falha "condicao nao mostra os tokens"
R=$(t propor bia 15 "$dora"); echo "$R" | grep -q ^proposta= || falha "propor tokens: $R"
R=$(t assinar bia 0 ""); echo "$R" | grep -q "^token_transfere=15:$K:$dora" || falha "quem assina nao ve o comando de token: $R"
I=$(echo "$R" | kv confere); cp "$TMP/t.txt" "$TMP/tbom.txt"
python3 -I - "$TMP/t.txt" <<'PY'
import sys
p = sys.argv[1]; e, s, a = open(p).read().split("|"); o = [x.split(":") for x in s.split(";")]
assert o[0][1].startswith("584f544b01") and len(o) == 3
o[0][0] = str(int(o[2][0])); o[2][0] = "1"; open(p, "w").write(e + "|" + ";".join(":".join(x) for x in o) + "|" + a)
PY
R=$(t assinar bia 0 "" "$I"); echo "$R" | grep -q '^erro=queima' || falha "troco do contrato escondido na saida de dado: $R"
cp "$TMP/tbom.txt" "$TMP/t.txt"; t assinar bia 0 "" "$I" > /dev/null; t assinar ana 0 "" "$I" | grep -q "^enviado=$I" || falha "assinar tokens"
espera 30 "curl -s http://127.0.0.1:18801/tokens/saldo/$dora | grep -q ':15\"'" && curl -s http://127.0.0.1:18801/tokens/saldo/$E3 | grep -q ':25"' || falha "tokens nao sairam da condicao"
ok "tokens de uma condicao 2 de 3: recebidos, mostrados a quem assina e transferidos"
espera 20 "[ \"\$(curl -s http://127.0.0.1:18801/bloco/30 | cksum)\" = \"\$(curl -s http://127.0.0.1:18802/bloco/30 | cksum)\" ]" || falha "nos divergem"
# "tudo" de um contrato com 200 pagamentos e rede cara: cabe no teto de taxa. No de mentira, so para isto.
para_no 1; para_no 2
python3 -I - "$E3" <<'PY' &
import http.server, json, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        u = ",".join(f"{i:064x}:0:100000000:1" for i in range(1, 201)) if sys.argv[1] in s.path else ""
        d = json.dumps({"rede": "local-16", "altura": 100, "condicoes": 40, "taxa": 300, "utxos": u}).encode()
        s.send_response(200); s.send_header("Content-Length", str(len(d))); s.end_headers(); s.wfile.write(d)
    def log_message(*a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 18803), H).serve_forever()
PY
F=$!; trap 'kill $F 2>/dev/null; limpa' EXIT; espera 10 "curl -s http://127.0.0.1:18803/status"
z() { (cd "$RAIZ" && XOTVS_ACAO=$1 XOTVS_CARTEIRA=bia XOTVS_NO=127.0.0.1:18803 XOTVS_CONDICAO=$C3 XOTVS_ARQUIVO="$TMP/z.txt" XOTVS_DESTINO=$dora XOTVS_VALOR=tudo \
    advplc run carteira.prw --db-path "$TMP/c.db" 2>&1); }
R=$(z propor); echo "$R" | grep -q ^proposta= || falha "propor tudo: $R"
R=$(z assinar); X=$(echo "$R" | kv taxa); [ "${X:-0}" -gt 50000000 ] && [ "$X" -le 100000000 ] || falha "taxa de tudo: $R"
ok "tudo com 200 pagamentos: taxa de $X, dentro do teto"
echo "CENARIO CONDICAO PASSOU"
