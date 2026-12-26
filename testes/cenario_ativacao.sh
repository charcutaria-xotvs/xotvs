#!/bin/sh
# Ativacao com um no que nao atualizou: juntos ate o primeiro gasto por condicao, separados depois, e de
# volta quando ele atualiza. XOTVS_ANTIGO: pasta com o no 2.2.1 (sem ela, nao roda).
[ -n "${XOTVS_ANTIGO:-}" ] || { echo "pulado (defina XOTVS_ANTIGO)"; exit 0; }
. "$(dirname "$0")/lib.sh"
export XOTVS_CONDICOES=15 XOTVS_BITS=17 XOTVS_CICLO=3
ana=$(cart gerar ana | kv endereco); caio=$(cart gerar caio | kv endereco)
cfg 1 true "$ana" 127.0.0.1:18802 127.0.0.1:18803; cfg 2 true "$(printf 'cd%.0s' $(seq 32))" 127.0.0.1:18801 127.0.0.1:18803
cfg 3 true "$(printf 'ce%.0s' $(seq 32))" 127.0.0.1:18801 127.0.0.1:18802
sobe_no 1; sobe_no 2; R=$RAIZ; RAIZ=$XOTVS_ANTIGO; sobe_no 3; RAIZ=$R
b() { curl -s -m 5 "http://127.0.0.1:1880$1/bloco/$2" | cksum; }
alt() { t=0; until [ "$(st 1 altura)" -ge "$1" ] || [ $t -ge 60 ]; do sleep 1; t=$((t+1)); done; }
COND="C1=1=0=0=$ana"; g() { (cd "$RAIZ/testes" && XOTVS_NO=127.0.0.1:18801 XOTVS_COND=$COND XOTVS_ALT=$1 XOTVS_SEGREDO=0 XOTVS_QUEM=ana XOTVS_DESTINO=$caio advplc run gasta_condicao.prw --db-path "$TMP/g.db" 2>&1); }
E=$(g "" | kv endereco); alt 3
# tres mineram: a ana pode ainda nao ter ganho bloco nenhum
espera 60 "curl -s http://127.0.0.1:18801/utxos/$ana | grep -q ':5000000000:'" || falha "ana sem saldo"
cart enviar ana "$E" 50000000 | grep -q ^enviado= || falha "pagar a condicao"
alt 17; [ "$(b 1 13)" = "$(b 3 13)" ] || falha "antigo e novo divergiram antes de haver condicao"
ok "passada a altura de ativacao, antigo e novo seguem juntos (altura $(st 1 altura))"
g 1 > /dev/null
espera 40 "curl -s http://127.0.0.1:18801/utxos/$caio | grep -qE ':4[0-9]{7}:'" || falha "condicao nao foi paga"
H=$(curl -s http://127.0.0.1:18801/utxos/$caio | grep -oE '[0-9]+"' | tr -d '"'); alt $((H + 6))
H=$(curl -s http://127.0.0.1:18801/utxos/$caio | grep -oE '[0-9]+"' | tr -d '"')
[ "$(b 1 "$H")" = "$(b 2 "$H")" ] || falha "os nos novos divergiram"
[ "$(b 1 "$H")" != "$(b 3 "$H")" ] || falha "o antigo aceitou o bloco com condicao"
ok "bloco $H com condicao: os novos seguem juntos, o antigo fica em outro ramo"
para_no 3; sobe_no 3
t=0; until { h=$(($(st 1 altura) - 3)); [ "$(b 1 $h)" = "$(b 3 $h)" ]; } || [ $t -ge 40 ]; do sleep 1; t=$((t+1)); done
[ "$(b 1 $h)" = "$(b 3 $h)" ] || falha "atualizado, o no nao voltou"
espera 20 "curl -s http://127.0.0.1:18803/utxos/$caio | grep -qE ':4[0-9]{7}:'" || falha "atualizado, falta o pagamento"
ok "atualizado sobre o mesmo banco, o no volta sozinho em ${t}s"
echo "CENARIO ATIVACAO PASSOU"
