#!/bin/sh
# Carteira no navegador de verdade (Playwright + Chromium/Brave): duas pessoas criam, usam e assinam contratos.
# XOTVS_FOTOS=<pasta> guarda imagens das telas. Sem Playwright ou navegador, nao roda.
. "$(dirname "$0")/lib.sh"
python3 -c 'import playwright' 2> /dev/null || { echo "pulado (sem playwright)"; exit 0; }
NAV=${XOTVS_NAVEGADOR:-$(command -v brave-browser google-chrome chromium-browser | head -1)}; [ -n "$NAV" ] || { echo "pulado (sem navegador)"; exit 0; }
export XOTVS_CONDICOES=${COND:-3} XOTVS_BITS=16 XOTVS_CICLO=2
ana=$(cart gerar ana | kv endereco); bia=$(cart gerar bia | kv endereco)
cfg 1 true "$ana"; sed -i 's/"minerar":true/"minerar":true,"tokens":true/' "$TMP/no1.json"; sobe_no 1
W=""; trap 'kill $W 2>/dev/null; limpa' EXIT
TOK=$(printf 'ab%.0s' $(seq 32))
abre() { (cd "$RAIZ" && XOTVS_CARTEIRA=$1 XOTVS_NO=127.0.0.1:18801 XOTVS_TOKEN=$TOK XOTVS_PORTA=$2 exec advplc run carteira_web.prw --db-path "$TMP/w$2.db" >> "$TMP/w.log" 2>&1) & W="$W $!"
    espera 20 "curl -s -m 2 http://127.0.0.1:$2/" || falha "carteira $1 nao subiu"; }
abre ana 18871; abre bia 18872
espera 60 "[ \$(curl -s http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 8 ]" || falha "nao minerou"
for t in ${XOTVS_TELAS:-tela tela_hostil}; do python3 "$RAIZ/testes/$t.py" "$NAV" "$TOK" "$ana" "$bia" "$TMP" "${XOTVS_FOTOS:-}" || falha "$t"; done
[ "$XOTVS_CONDICOES" -gt 100 ] || [ -n "${XOTVS_TELAS:-}" ] || [ "$(wc -l < "$TMP/.advpp/keys/ana.contratos.txt")" -ge 2 ] || falha "contratos nao foram guardados ao lado da chave"
echo "CENARIO TELA PASSOU"
