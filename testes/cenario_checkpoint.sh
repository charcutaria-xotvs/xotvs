#!/bin/sh
# Cenario: uma cadeia rival mais pesada, que troca blocos antigos, e adotada por um no sem ponto
# de controle e recusada por um no com ele; um no novo com o ponto baixa a cadeia certa.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=16

bloco_hash() { curl -s -m 5 "http://127.0.0.1:1880$1/bloco/$2" | sed -n 's/.*"hash":"\([0-9a-f]*\)".*/\1/p'; }

# ate <segundos> <funcao e argumentos>: como espera, mas enxerga as funcoes daqui
ate() { t=$1; shift; while [ $t -gt 0 ]; do "$@" && return 0; sleep 1; t=$((t-1)); done; return 1; }
maior() { [ "$(st $1 $2)" -gt "$3" ]; }
no_topo() { [ "$(st $1 hash)" = "$2" ]; }

CA=$(cart gerar alice | kv endereco); CB=$(cart gerar bob | kv endereco)
cfg 1 true "$CA"; sobe_no 1
ate 40 maior 1 altura 3 || falha "no 1 nao minerou"
para_no 1
cfg 1 false "$CA" 127.0.0.1:18802; sobe_no 1
CP=$(bloco_hash 1 3); TOPO=$(st 1 hash); E1=$(st 1 esforco); [ ${#CP} = 64 ] || falha "sem hash do bloco 3"
para_no 1
for x in "" -wal -shm; do [ -f "$TMP/n1.db$x" ] && cp "$TMP/n1.db$x" "$TMP/n3.db$x"; done
cfg 2 true "$CB"; sobe_no 2
ate 60 maior 2 esforco $((E1 * 2)) || falha "no 2 nao fez a cadeia mais pesada"
para_no 2; cfg 2 false "$CB"; sobe_no 2
RIVAL=$(st 2 hash)

cfg 3 false "$CA" 127.0.0.1:18802; sobe_no 3
ate 60 no_topo 3 "$RIVAL" || falha "controle: no sem ponto deveria adotar a cadeia mais pesada"
ok "sem ponto de controle: a cadeia rival mais pesada substitui a antiga"

export XOTVS_CHECKPOINTS="3:$CP"
sobe_no 1
sleep 15
[ "$(st 1 hash)" = "$TOPO" ] && [ "$(bloco_hash 1 3)" = "$CP" ] || falha "no com ponto trocou de cadeia"
ok "com ponto de controle: a cadeia rival mais pesada e recusada"

cfg 4 false "$CA" 127.0.0.1:18801; sobe_no 4
ate 60 no_topo 4 "$TOPO" || falha "no novo com ponto nao sincronizou"
ok "no novo com o ponto baixa a cadeia certa"
echo "CENARIO CHECKPOINT PASSOU"
