#!/bin/sh
# Cenario: carteira gera chaves, ve saldo, envia; erros nao enviam nada.
. "$(dirname "$0")/lib.sh"

CA=$(cart gerar alice | kv endereco); [ ${#CA} -eq 64 ] || falha "gerar alice"
CB=$(cart gerar bob | kv endereco); [ ${#CB} -eq 64 ] || falha "gerar bob"
[ "$(cart endereco alice | kv endereco)" = "$CA" ] || falha "endereco alice nao bate"
ok "chaves geradas, enderecos de 64 hex"
O=$(cart gerar alice); C=$?
echo "$O" | grep -q '^erro=chave_existe' && [ $C -ne 0 ] || falha "gerar de novo sobrescreveu: $O"
[ "$(cart endereco alice | kv endereco)" = "$CA" ] || falha "chave de alice mudou"
ok "gerar de novo nao sobrescreve a chave"

cfg 1 true "$CA"
sobe_no 1
espera 30 "[ \$(cd $RAIZ && XOTVS_ACAO=saldo XOTVS_CARTEIRA=alice XOTVS_NO=127.0.0.1:18801 advplc run carteira.prw 2>&1 | grep '^saldo=' | cut -d= -f2) -gt 0 ]" || falha "alice sem saldo"
ok "alice recebeu recompensa"
espera 60 "[ \$(cd $RAIZ && XOTVS_ACAO=saldo XOTVS_CARTEIRA=alice XOTVS_NO=127.0.0.1:18801 advplc run carteira.prw 2>&1 | grep '^confirmado=' | cut -d= -f2) -gt 0 ]" || falha "saldo confirmado nunca apareceu"
O=$(cart saldo alice); SC=$(echo "$O" | kv confirmado); ST=$(echo "$O" | kv saldo)
[ "$SC" -le "$ST" ] && [ "$SC" -lt "$ST" -o "$(st 1 altura)" -ge 6 ] || falha "confirmado incoerente: $O"
H=$(st 1 altura)
[ "$SC" -le $(( (H - 5) * 5000000000 )) ] || falha "confirmado conta bloco com menos de 6 confirmacoes: $O (altura $H)"
ok "saldo confirmado (6 confirmacoes) separado do saldo total"

S=$(cart saldo alice | kv saldo)
O=$(cart enviar alice abc 100 2>&1); C=$?
echo "$O" | grep -q '^erro=destino_invalido' && [ $C -ne 0 ] || falha "destino invalido: $O"
O=$(cart enviar alice "$CB" abc); C=$?
echo "$O" | grep -q '^erro=valor_invalido' && [ $C -ne 0 ] || falha "valor invalido: $O"
O=$(cart enviar alice "$CB" 0); C=$?
echo "$O" | grep -q '^erro=valor_invalido' && [ $C -ne 0 ] || falha "valor zero: $O"
O=$(cart enviar alice "$CB" 999999999999999); C=$?
echo "$O" | grep -q '^erro=saldo_insuficiente' && [ $C -ne 0 ] || falha "saldo insuficiente: $O"
[ "$(st 1 mempool)" = "0" ] || falha "algo foi enviado nos casos de erro"
ok "erros da carteira nao enviam nada"

O=$(cart enviar alice "$CB" 100000000); C=$?
echo "$O" | grep -q '^enviado=' && [ $C -eq 0 ] || falha "envio: $O"
espera 30 "[ \$(cd $RAIZ && XOTVS_ACAO=saldo XOTVS_CARTEIRA=bob XOTVS_NO=127.0.0.1:18801 advplc run carteira.prw 2>&1 | grep '^saldo=' | cut -d= -f2) = 100000000 ]" || falha "bob nao recebeu"
ok "alice enviou 1 XOTVS para bob"

O=$(cart saldo alice "" "" 127.0.0.1:18809); C=$?
echo "$O" | grep -q '^erro=no_indisponivel' && [ $C -ne 0 ] || falha "no fora do ar: $O"
ok "no fora do ar: erro claro"
echo "CENARIO CARTEIRA PASSOU"
