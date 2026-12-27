#!/bin/sh
# Carteira de minerador: valor que junta moedas demais e dividido em varias transferencias, so depois
# de o dono confirmar quantas, e chega inteiro. TAXA=1 repete com a taxa valendo.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=4
[ -z "${TAXA:-}" ] || export XOTVS_CONDICOES=5
A=$(cart gerar alice | kv endereco); B=$(cart gerar bob | kv endereco)
# no de mentira: 3000 moedas de 50 e recusa a partir do terceiro envio
python3 - "$TMP/posts" <<'P' & FALSO=$!
import sys, json, http.server
n = 0
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def r(self, d):
        b = json.dumps(d).encode(); self.send_response(200); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        if self.path == "/status": self.r({"rede": "local-4", "altura": 9000, "taxa": 0, "condicoes": 0, "selado": 0})
        else: self.r({"utxos": ",".join("%064x:0:5000000000:%d" % (i, i) for i in range(1, 3001))})
    def do_POST(self):
        global n; n += 1; self.rfile.read(int(self.headers["Content-Length"])); open(sys.argv[1], "a").write("x")
        self.r({"ok": True} if n < 3 else {"ok": False, "erro": "ocupado"})
http.server.HTTPServer(("127.0.0.1", 18809), H).serve_forever()
P
trap 'kill $FALSO 2>/dev/null; limpa' EXIT; espera 10 "curl -s http://127.0.0.1:18809/status" || falha "no de mentira"
O=$(XOTVS_PARTES=99 cart enviar alice "$B" 13700000000001 127.0.0.1:18809)
echo "$O" | grep -q '^erro=tamanho' && [ "$(echo "$O" | kv cabe)" = 13700000000000 ] && [ ! -e "$TMP/posts" ] || falha "acima de 20 partes: $O"
ok "acima de 20 transferencias: nada enviado, diz que cabem 137000 XOTVS"
O=$(XOTVS_PARTES=4 cart enviar alice "$B" 2700000000000 127.0.0.1:18809)
echo "$O" | grep -q '^erro=parcial' && [ "$(echo "$O" | kv valor_enviado)" = 1370000000000 ] && [ "$(echo "$O" | kv motivo)" = ocupado ] && [ "$(wc -c < "$TMP/posts")" = 3 ] || falha "queda no meio: $O"
ok "no recusa no meio: para e diz quanto saiu"
cfg 1 true "$A"; sobe_no 1
T0=$(date +%s); until [ "$(st 1 altura)" -ge 150 ]; do [ $(($(date +%s) - T0)) -lt 300 ] || falha "so $(st 1 altura) blocos"; sleep 2; done
ok "alice tem $(st 1 altura) moedas de 50 XOTVS"
O=$(cart enviar alice "$B" 730000000000)
echo "$O" | grep -q '^erro=partes' && [ "$(echo "$O" | kv partes)" = 2 ] || falha "7300 XOTVS: $O"
O=$(XOTVS_PARTES=1 cart enviar alice "$B" 730000000000); echo "$O" | grep -q '^erro=partes' || falha "aceitou 1 e enviou 2: $O"
[ "$(cart saldo bob | kv saldo)" = 0 ] && [ "$(st 1 mempool)" = 0 ] || falha "enviou sem confirmar"
ok "valor que nao cabe numa transferencia: pergunta antes, nada enviado"
O=$(XOTVS_PARTES=2 cart enviar alice "$B" 730000000000); [ "$(echo "$O" | kv enviado | tr ',' '\n' | wc -l)" = 2 ] || falha "duas partes: $O"
recebeu() { espera "$2" "[ \$(cd $RAIZ && XOTVS_ACAO=saldo XOTVS_CARTEIRA=bob XOTVS_NO=127.0.0.1:18801 advplc run carteira.prw --db-path $TMP/s.db 2>&1 | grep '^saldo=' | cut -d= -f2) = $1 ]"; }
recebeu 730000000000 60 || falha "bob tem $(cart saldo bob)"
ok "7300 XOTVS chegaram em 2 transferencias"
# na tela, com navegador: XOTVS_NAV=caminho
if [ -n "${XOTVS_NAV:-}" ]; then
    TOK=$(printf 'ab%.0s' $(seq 32)); T0=$(date +%s); until [ "$(st 1 altura)" -ge 850 ]; do [ $(($(date +%s) - T0)) -lt 300 ] || falha "poucos blocos"; sleep 2; done
    (cd "$RAIZ" && XOTVS_CARTEIRA=alice XOTVS_NO=127.0.0.1:18801 XOTVS_TOKEN=$TOK XOTVS_PORTA=18871 exec advplc run carteira_web.prw --db-path "$TMP/w.db" > "$TMP/w.log" 2>&1) & W=$!
    trap 'kill $W $FALSO 2>/dev/null; limpa' EXIT; espera 20 "curl -s -m 2 http://127.0.0.1:18871/" || falha "carteira nao subiu"
    python3 - "$XOTVS_NAV" "$TOK" "$B" "${XOTVS_FOTOS:-}" <<'P' || falha "tela"
import sys
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    g = p.chromium.launch(executable_path=sys.argv[1], args=["--no-sandbox"]).new_context(viewport={"width": 1180, "height": 760}).new_page()
    g.goto("http://127.0.0.1:18871/#" + sys.argv[2]); g.wait_for_selector("#abas:not([hidden])")
    def envia(v, diz):
        g.fill("[data-c=destino]", sys.argv[3]); g.fill("[data-c=valor]", v); g.click("#b-enviar"); g.click("#b-confirmar")
        g.wait_for_function("t => document.getElementById('msg').textContent.includes(t)", arg=diz, timeout=60000); print("tela:", g.inner_text("#msg"))
    envia("34470", "Nada foi enviado ainda"); t = g.inner_text("#r-partes"); print("tela:", t); assert "divide em 6" in t and g.inner_text("#b-confirmar") == "Enviar em 6 transferências", t
    if sys.argv[4]: g.screenshot(path=sys.argv[4] + "/partes.png")
    g.click("#b-confirmar"); g.wait_for_function("t => document.getElementById('msg').textContent.includes(t)", arg="Enviado em 6", timeout=60000); print("tela:", g.inner_text("#msg"))
    envia("100", "Enviado. Transação")   # com as 6 ainda sem bloco: nao pode reusar as mesmas moedas
P
    recebeu 4187000000000 90 || falha "bob tem $(cart saldo bob)"
    ok "na tela: 34470 dividido em 6 e mais 100 logo em seguida, tudo chegou"
fi
echo "CENARIO MUITAS MOEDAS PASSOU"
