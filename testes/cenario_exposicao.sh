#!/bin/sh
# Exposicao do no: site aberto no navegador, cabecalho de tunel forjado na rede local e excesso de tarefas
# com 64 vizinhos lentos. PARTE=site|tunel|tarefas roda so uma.
. "$(dirname "$0")/lib.sh"
P=${PARTE:-site tunel tarefas}; R=0; AUX=""; trap 'kill $AUX 2> /dev/null; limpa' EXIT
furo() { echo "FURO  $1"; R=1; }
entrou() { python3 -c "import sqlite3;r=sqlite3.connect('$TMP/n$1.db').execute(\"select seq from sqlite_sequence where name='fila'\").fetchone();print(r[0] if r else 0)"; }
A=$(printf 'a%.0s' $(seq 64)); Z=127.0.0.1:18801
case "$P" in *site*)
    NAV=${XOTVS_NAVEGADOR:-$(command -v brave-browser google-chrome chromium-browser | head -1)}
    if python3 -c 'import playwright' 2> /dev/null && [ -n "$NAV" ]; then
        cfg 1 false "$A"; sobe_no 1
        S=$(python3 "$RAIZ/testes/exposicao.py" site http://$Z 19201 19202 "$NAV") || falha "navegador: $S"
        N=$(entrou 1)
        if [ "$N" = 0 ] && echo "$S" | grep -q '"sondou": 0'; then ok "site no navegador: nada entrou na fila e o no nao sondou o endereco pedido"; else furo "site no navegador: $N pedidos entraram na fila; $S"; fi
        echo "$S" | grep -q '"pagina_do_no": "peer", "le_vizinhos": "barrado"' && ok "a pagina do proprio no funciona; outro site nao le a lista de vizinhos com enderecos internos" || furo "$S"
        curl -s -X POST -d '{"bloco":"1|a|1|1|a|1"}' http://$Z/bloco | grep -q '"ok":true' && ok "programa fora do navegador segue enviando" || furo "envio comum recusado"
        para_no 1
    else echo "pulado site (sem playwright ou navegador)"; fi;; esac
case "$P" in *tunel*)
    cfg 2 false "$A"; sobe_no 2; Z=127.0.0.1:18802
    pede() { for i in $(seq "$1"); do echo "url=http://$Z/peers"; done | curl -s -Z --parallel-max 10 -X POST -d '{"peer":"x"}' ${2:+-H "Cf-Connecting-Ip: $2"} -K - | grep -o '"limite"' | wc -l; }
    echo "INFO  130 escritas da rede local: sem cabecalho, $(pede 130) recusadas; com ele, $(pede 130 8.8.8.8) recusadas"
    echo "INFO  escrita seguinte de 8.8.8.8: $(pede 1 8.8.8.8) recusada; de 8.8.4.4: $(pede 1 8.8.4.4)"
    para_no 2;; esac
case "$P" in *tarefas*)
    export XOTVS_BITS=14 XOTVS_CICLO=15; ana=$(cart gerar ana | kv endereco)
    cfg 3 true "$ana"; sobe_no 3; espera 40 "[ \$(curl -s http://127.0.0.1:18803/status | grep -oE '\"altura\":[0-9]+' | cut -d: -f2) -ge 12 ]" || falha "nao minerou"
    REDE=$(st 3 rede); para_no 3
    python3 -I "$RAIZ/testes/exposicao.py" lentos 19301 64 "$REDE" > "$TMP/pico" & AUX=$!
    # shellcheck disable=SC2046
    cfg 3 true "$ana" $(seq -f '127.0.0.1:%g' 19301 19364); sobe_no 3
    for i in $(seq 9); do cart enviar ana "$A" 1000 127.0.0.1:18803 > /dev/null & sleep 4; done
    PICO=$(tail -n 1 "$TMP/pico")
    if kill -0 "$PID_3" 2> /dev/null && [ "$(st 3 altura)" -gt 12 ]; then ok "64 vizinhos lentos: no de pe na altura $(st 3 altura), pico de $PICO pedidos simultaneos (o limite e 1000)"; else furo "o no caiu com $PICO pedidos simultaneos: $(tail -n 2 "$TMP/n3.log")"; fi
    para_no 3;; esac
[ $R = 0 ] || falha "ha furos"
echo "CENARIO EXPOSICAO PASSOU"
