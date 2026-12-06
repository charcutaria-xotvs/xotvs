#!/bin/sh
# Cenario: 3 nos em rede, tx entre nos, particao e convergencia, peer morto, sem eco.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=20

mesmo_hash() { # mesmo hash em todos os nos dados
    h=""; for n in "$@"; do x=$(st $n hash) || return 1; [ -z "$h" ] && h=$x; [ "$x" = "$h" ] || return 1; done; return 0
}

CA=$(cart gerar alice | kv endereco); CB=$(cart gerar bob | kv endereco); CC=$(cart gerar carol | kv endereco)
cfg 1 true "$CA" 127.0.0.1:18802 127.0.0.1:18803
cfg 2 true "$CB" 127.0.0.1:18801 127.0.0.1:18803
cfg 3 true "$CC" 127.0.0.1:18801 127.0.0.1:18802
sobe_no 1; sobe_no 2; sobe_no 3
t=0; until mesmo_hash 1 2 3 && [ "$(st 1 altura)" -ge 2 ]; do t=$((t+1)); [ $t -gt 60 ] && falha "3 nos nao convergiram"; sleep 1; done
ok "3 nos convergiram (altura $(st 1 altura))"

espera 60 "[ \$(cd $RAIZ && XOTVS_ACAO=saldo XOTVS_CARTEIRA=alice XOTVS_NO=127.0.0.1:18803 advplc run carteira.prw 2>&1 | grep '^saldo=' | cut -d= -f2) -gt 0 ]" || falha "no 3 nao ve saldo de alice"
SB=$(cart saldo bob "" "" 127.0.0.1:18802 | kv saldo)
O=$(cart enviar alice "$CB" 100000000 127.0.0.1:18803); echo "$O" | grep -q '^enviado=' || falha "envio via no 3: $O"
ESP=$((SB + 100000000))
t=0; until [ "$(cart saldo bob "" "" 127.0.0.1:18802 | kv saldo)" -ge "$ESP" ]; do t=$((t+1)); [ $t -gt 60 ] && falha "bob nao recebeu via no 2"; sleep 1; done
ok "tx enviada pelo no 3 confirmada no no 2"

cfg 4 true "$CC"
sobe_no 4
sleep 20
E1=$(st 1 esforco); E4=$(st 4 esforco); A1=$(st 1 altura); A4=$(st 4 altura)
mesmo_hash 1 4 && falha "no 4 nao estava isolado"
curl -s -m 5 -X POST -H 'Content-Type: application/json' -d '{"peer":"127.0.0.1:18801"}' http://127.0.0.1:18804/peers > /dev/null
curl -s -m 5 -X POST -H 'Content-Type: application/json' -d '{"peer":"127.0.0.1:18804"}' http://127.0.0.1:18801/peers > /dev/null
t=0; until mesmo_hash 1 2 3 4; do t=$((t+1)); [ $t -gt 90 ] && falha "particao nao convergiu (1:$(st 1 altura) 4:$(st 4 altura))"; sleep 1; done
MAIOR=$E1; [ "$E4" -gt "$MAIOR" ] && MAIOR=$E4
[ "$(st 4 esforco)" -ge "$MAIOR" ] || falha "convergiu para cadeia com menos esforco"
[ "$(cart saldo bob "" "" 127.0.0.1:18804 | kv saldo)" -ge "$ESP" ] || falha "tx de alice para bob perdida apos convergir"
ok "particao religada: 4 nos no mesmo topo (antes: no1 altura $A1, no4 altura $A4 isolado), tx preservada"

para_no 2
H=$(st 1 altura); sleep 20
[ "$(st 1 altura)" -gt "$H" ] || falha "no 1 parou de minerar com o no 2 morto"
ok "no 2 morto nao trava o no 1"

for i in 1 2 3 4 5; do
    for n in 1 3 4; do [ "$(st $n fila)" -le 5 ] || falha "fila do no $n crescendo: $(st $n fila)"; done
    sleep 2
done
ok "filas em repouso (sem eco entre peers)"
echo "CENARIO TRES NOS PASSOU"
