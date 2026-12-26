#!/bin/sh
# Selo e taxa. Um atacante com mais mineracao que a rede refaz, em segredo, os blocos de um pagamento e
# publica o ramo mais pesado. Sem selo o pagamento some (o ataque funciona); com selo, fica.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=16 XOTVS_CICLO=2 XOTVS_CONDICOES=3
ana=$(cart gerar ana | kv endereco); bob=$(cart gerar bob | kv endereco); selo=$(cart gerar selo | kv endereco); cart gerar ladrao > /dev/null
MAU=$(printf 'ee%.0s' $(seq 32))
(cd "$RAIZ/testes" && XOTVS_BITS=12 XOTVS_SELO=$selo advplc run prova_taxa_selo.prw --db-path "$TMP/p.db" 2>&1) || falha "regras"
(cd "$RAIZ/testes" && XOTVS_BITS=12 XOTVS_SELO=$selo advplc run prova_alcance_selo.prw --db-path "$TMP/alcance.db" 2>&1) || falha "alcance da chave roubada"
# chave do selo vazada e trocada, no mesmo banco
nova=$(cart gerar nova | kv endereco)
for f in "1 $selo" "2 $nova"; do
    (cd "$RAIZ/testes" && FASE=${f% *} XOTVS_BITS=12 XOTVS_SELO=${f#* } advplc run prova_troca_selo.prw --db-path "$TMP/troca.db" 2>&1) || falha "troca da chave do selo"
done
alt() { t=0; until [ "$(st $1 altura)" -ge "$2" ] || [ $t -ge 240 ]; do sleep 1; t=$((t+1)); done; [ "$(st $1 altura)" -ge "$2" ] || falha "no $1 nao chegou a altura $2"; }
recebeu() { curl -s -m 5 "http://127.0.0.1:1880$1/utxos/$bob" | grep -q ':700000000:'; }
ataque() { # selado|aberto
    rm -f "$TMP"/n[1234].db*
    cfg 1 true "$ana" 127.0.0.1:18802; cfg 2 false "$ana" 127.0.0.1:18801
    [ "$1" = aberto ] || sed -i 's/"minerar"/"selo":"selo","minerar"/' "$TMP/no1.json"
    sobe_no 1; sobe_no 2; alt 2 4; para_no 2; cp "$TMP/n2.db" "$TMP/n3.db"; sobe_no 2
    R=$(cart enviar ana "$bob" 700000000); echo "$R" | grep -q ^enviado= || falha "enviar: $R"
    X=$(echo "$R" | kv taxa); [ "${X:-0}" -gt 700000 ] && [ "$X" -lt 900000 ] || falha "taxa mostrada: $X"
    t=0; until recebeu 2 || [ $t -ge 40 ]; do sleep 1; t=$((t+1)); done; recebeu 2 || falha "pagamento nao entrou"
    H=$(curl -s "http://127.0.0.1:18802/utxos/$bob" | grep -oE '[0-9]+"' | tr -d '"'); alt 2 $((H + 4))
    if [ "$1" = selado ]; then
        t=0; until [ "$(st 2 selado)" -ge "$H" ] || [ $t -ge 40 ]; do sleep 1; t=$((t+1)); done
        [ "$(st 2 selado)" -ge "$H" ] || falha "bloco do pagamento nao foi selado: $(st 2 selado) < $H"
    fi
    para_no 1; sed -i 's/"minerar":true/"minerar":false/' "$TMP/no1.json"; sobe_no 1
    cfg 3 true "$MAU"; sed -i 's/"minerar"/"selo":false,"minerar"/' "$TMP/no3.json"; sobe_no 3; alt 3 $(($(st 2 altura) + 13)); para_no 3
    cfg 3 false "$MAU" 127.0.0.1:18801 127.0.0.1:18802; sed -i 's/"minerar"/"selo":false,"minerar"/' "$TMP/no3.json"; sobe_no 3
    # O atacante ainda tem o ramo dele quando avisa os outros; todos o ouvem como peer.
    curl -s -X POST -d '{"peer":"127.0.0.1:18803"}' http://127.0.0.1:18801/peers > /dev/null; curl -s -X POST -d '{"peer":"127.0.0.1:18803"}' http://127.0.0.1:18802/peers > /dev/null
}
unset XOTVS_SELO; ataque aberto
t=0; while recebeu 2 && [ $t -lt 40 ]; do sleep 1; t=$((t+1)); done
recebeu 2 && falha "o ataque devia funcionar sem selo: o teste nao prova nada"
ok "sem selo: o ramo do atacante assume em ${t}s e o pagamento some"
for n in 1 2 3; do para_no $n; done

export XOTVS_SELO=$selo; ataque selado
sleep 15
[ "$(st 3 altura)" -gt "$(st 2 altura)" ] || falha "o atacante devia ter o ramo mais longo"
recebeu 1 && recebeu 2 && [ "$(st 1 hash)" = "$(st 2 hash)" ] || falha "o pagamento selado foi desfeito"
ok "com selo: atacante na altura $(st 3 altura), rede na $(st 2 altura); o pagamento fica"
cfg 4 false "$ana" 127.0.0.1:18803; sobe_no 4
t=0; until [ "$(st 4 altura)" -gt "$(st 1 altura)" ] || [ $t -ge 20 ]; do sleep 1; t=$((t+1)); done
[ "$(st 4 altura)" -gt "$(st 1 altura)" ] && ! recebeu 4 || falha "o no novo devia comecar no ramo do atacante"
curl -s -X POST -d '{"peer":"127.0.0.1:18801"}' http://127.0.0.1:18804/peers > /dev/null
t=0; until { recebeu 4 && [ "$(st 4 hash)" = "$(st 1 hash)" ]; } || [ $t -ge 60 ]; do sleep 1; t=$((t+1)); done
recebeu 4 || falha "no novo ficou no ramo do atacante (altura $(st 4 altura), selado $(st 4 selado))"
ok "no novo que ja seguia o atacante passa para a cadeia selada, mais curta, em ${t}s"
para_no 1; sed -i 's/"minerar":false/"minerar":true/' "$TMP/no1.json"; A=$(st 2 altura); sobe_no 1
alt 2 $((A + 6)); alt 4 $((A + 6)); recebeu 2 && recebeu 4 || falha "a rede nao seguiu"
ok "a rede segue minerando sobre o ramo selado, com o atacante ligado"
echo "CENARIO SELO PASSOU"
