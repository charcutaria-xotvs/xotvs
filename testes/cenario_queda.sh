#!/bin/sh
# Processo morto (kill -9) e disco cheio no meio da gravacao: o banco tem de ficar inteiro, sempre.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=8
p() { (cd "$RAIZ/testes" && MODO=$1 exec advplc run prova_queda.prw --db-path "$2/q.db" 2>&1); }
# Sem funcao no meio: $! tem de ser o proprio advplc, ou o kill mataria so o shell.
gira() { cd "$RAIZ/testes"; MODO=gira advplc run prova_queda.prw --db-path "$1/q.db" > "$TMP/gira.log" 2>&1 & g=$!; }
p monta "$TMP" | grep MONTADO || falha "montar"
i=0; while [ $i -lt 15 ]; do
    gira "$TMP"
    espera 10 "grep -q GIRANDO $TMP/gira.log" || falha "nao girou: $(tail -2 "$TMP/gira.log")"
    sleep "0.$(( (i * 37) % 90 + 10 ))"; kill -9 $g; wait $g 2> /dev/null; pgrep -f "$TMP/q.db" > /dev/null && falha "o processo nao morreu"
    r=$(p confere "$TMP"); echo "$r" | grep -q INTEIRO || falha "queda $i: $r"
    i=$((i + 1))
done
ok "15 mortes no meio da gravacao: banco inteiro em todas ($(echo "$r" | tail -1))"
D=$TMP/disco; mkdir "$D"
if mount -t tmpfs -o size=24m xotvs "$D" 2> /dev/null; then
    p monta "$D" | grep -q MONTADO || falha "montar no disco pequeno"
    i=0; while [ $i -lt 5 ]; do
        gira "$D"
        espera 10 "grep -q GIRANDO $TMP/gira.log" || falha "nao girou: $(tail -2 "$TMP/gira.log")"
        sleep "0.$(( (i * 37) % 90 + 10 ))"; cat /dev/zero > "$D/cheio" 2> /dev/null
        t=0; while kill -0 $g 2> /dev/null && [ $t -lt 20 ]; do sleep 1; t=$((t + 1)); done
        kill -0 $g 2> /dev/null && { kill -9 $g; falha "disco cheio: o no seguiu como se gravasse"; }
        grep -q "gravacao da cadeia falhou" "$TMP/gira.log" || falha "saiu por outro motivo: $(tail -2 "$TMP/gira.log")"
        rm "$D/cheio"; r=$(p confere "$D"); echo "$r" | grep -q INTEIRO || falha "disco cheio $i: $r"
        i=$((i + 1))
    done
    ok "5 vezes com o disco cheio: o no para com aviso, e o banco fica inteiro ($(echo "$r" | tail -1))"
    umount "$D"
else echo "pulado disco cheio (rode com: unshare -Urm sh testes/cenario_queda.sh)"; fi
echo "CENARIO QUEDA PASSOU"
