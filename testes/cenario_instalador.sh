#!/bin/sh
# Cenario: pacote Linux (pacotes/empacotar.sh) e o instalador dele, num HOME temporario, sem
# mexer no systemd (XOTVS_INST_SEM_SERVICO=1; a unit e conferida com systemd-analyze). O no
# instalado sobe como a unit o subiria, escuta so em 127.0.0.1, minera para a carteira criada
# na instalacao e acompanha a rede. Reinstalar preserva carteira e config; desinstalar preserva
# a carteira.
. "$(dirname "$0")/lib.sh"
command -v advplc > /dev/null || falha "advplc fora do PATH"
D=$HOME/.local/share/charcutaria-xotvs
PID_I=""; trap '[ -n "$PID_I" ] && kill $PID_I 2>/dev/null; limpa' EXIT

CS=$(cart gerar semente | kv endereco)
cfg 1 true "$CS"; sobe_no 1
espera 30 "[ \$(curl -s -m 2 http://127.0.0.1:18801/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 3 ]" || falha "semente nao minerou"

XOTVS_ADVPLC_LINUX_AMD64=$(command -v advplc) sh "$RAIZ/pacotes/empacotar.sh" local "$TMP/dist" > "$TMP/emp.log" 2>&1 \
    || falha "empacotar: $(tail -3 "$TMP/emp.log")"
P=$(ls "$TMP"/dist/xotvs-linux-amd64.tar.gz) || falha "pacote linux nao gerado"
mkdir -p "$TMP/pkg" && tar xzf "$P" -C "$TMP/pkg"
I=$(ls -d "$TMP"/pkg/xotvs-*)
for f in instalar.sh desinstalar.sh carteira.sh bin/advplc REDE VERSAO LICENSE nucleo.prw tokens.prw tokens_formato.prw xotvs.prw carteira_web.prw qr.js vendor/jsQR.js; do
    [ -e "$I/$f" ] || falha "pacote sem $f"
done
[ "$(cat "$I/REDE")" = local ] || falha "REDE do pacote"
ok "pacote linux com advplc, fontes, instalador e rede"

inst() { printf '%s\n%s\n' "$1" "$2" | XOTVS_INST_SEM_SERVICO=1 XOTVS_INST_PEERS=127.0.0.1:18801 sh "$I/instalar.sh" > "$TMP/inst.log" 2>&1; }
inst curta curta && falha "aceitou senha curta"
inst senha-boa-1 outra-senha && falha "aceitou senhas diferentes"
[ -e "$HOME/.advpp/keys/minha.private.json" ] && falha "criou chave com senha recusada"
inst senha-boa-1 senha-boa-1 || falha "instalar: $(tail -5 "$TMP/inst.log")"
CM=$(cart endereco minha | kv endereco)
[ ${#CM} -eq 64 ] || falha "carteira minha nao criada"
grep -q "$CM" "$TMP/inst.log" || falha "instalador nao mostrou o endereco"
J=$(cat "$D/no.json")
echo "$J" | python3 -c "import sys,json;c=json.load(sys.stdin);assert c['endereco_minerador']=='$CM' and c['escutar']=='127.0.0.1' and c['eu']=='' and c['minerar'] is True and c['peers']==['127.0.0.1:18801'] and c['porta']!=18801, c" \
    || falha "config: $J"
PORTA=$(echo "$J" | python3 -c "import sys,json;print(json.load(sys.stdin)['porta'])")
U=$HOME/.config/systemd/user/charcutaria-xotvs.service
[ -f "$U" ] || falha "unit nao escrita"
grep -q '^Nice=19' "$U" && grep -q "^ExecStart=/bin/sh $D/iniciar-no.sh" "$U" || falha "unit: $(cat "$U")"
if command -v systemd-analyze > /dev/null; then
    systemd-analyze --user verify "$U" > "$TMP/verify.log" 2>&1 || falha "unit invalida: $(cat "$TMP/verify.log")"
fi
grep -q "carteira.sh" "$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop" || falha "atalho da carteira"
ok "instalador: senha conferida, carteira criada, no configurado para ela (porta $PORTA), unit e atalho"

sh "$D/iniciar-no.sh" & PID_I=$!
espera 30 "curl -s -m 2 http://127.0.0.1:$PORTA/status" || falha "no instalado nao subiu ($(tail -3 "$D/no.log"))"
ss -ltn | grep -q "127.0.0.1:$PORTA " || falha "no instalado nao escuta em 127.0.0.1"
ss -ltn | grep -E "(\*|0\.0\.0\.0|\[::\]):$PORTA " && falha "no instalado escuta em todas as interfaces"
espera 60 "[ \$(curl -s -m 2 http://127.0.0.1:$PORTA/status | python3 -c 'import sys,json;print(int(json.load(sys.stdin)[\"altura\"]))') -ge 3 ]" \
    || falha "no instalado nao acompanhou a rede"
# a semente deixa de minerar: com a maquina ocupada, o no instalado (nice 19) nunca ganhava dela
para_no 1; cfg 1 false "$CS"; sobe_no 1
espera 120 "curl -s -m 5 http://127.0.0.1:18801/utxos/$CM | grep -qE ':[0-9]+:[0-9]+:'" || falha "no instalado nao minerou para a carteira"
kill $PID_I; wait $PID_I 2>/dev/null; PID_I=""
ok "no instalado: so em 127.0.0.1, acompanha a rede e minera para a carteira"

printf '' | XOTVS_INST_SEM_SERVICO=1 XOTVS_INST_PEERS=127.0.0.1:18801 sh "$I/instalar.sh" > "$TMP/inst2.log" 2>&1 || falha "reinstalar: $(tail -5 "$TMP/inst2.log")"
[ "$(cat "$D/no.json")" = "$J" ] || falha "reinstalar mudou a config"
[ "$(cart endereco minha | kv endereco)" = "$CM" ] || falha "reinstalar mudou a carteira"
ok "reinstalar (atualizar) preserva carteira e config sem pedir senha"

# pacote atualizado na origem (ex.: apt upgrade do .deb): o no pega os programas novos ao subir
echo "versao-nova" > "$I/VERSAO"; echo "// atualizado" >> "$I/xotvs.prw"
sh "$D/iniciar-no.sh" & PID_I=$!
espera 30 "cmp -s '$I/VERSAO' '$D/VERSAO'" || falha "o no nao trouxe os programas atualizados da origem"
cmp -s "$I/xotvs.prw" "$D/xotvs.prw" || falha "xotvs.prw nao foi atualizado"
espera 30 "curl -s -m 2 http://127.0.0.1:$PORTA/status" || falha "no atualizado nao subiu"
kill $PID_I; wait $PID_I 2>/dev/null; PID_I=""
[ "$(cat "$D/no.json")" = "$J" ] || falha "atualizar mudou a config"
ok "pacote atualizado na origem: o no se atualiza ao subir, config preservada"

XOTVS_INST_SEM_SERVICO=1 sh "$D/desinstalar.sh" > "$TMP/des.log" 2>&1 || falha "desinstalar: $(tail -3 "$TMP/des.log")"
[ -e "$D" ] || [ -e "$U" ] || [ -e "$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop" ] && falha "desinstalar deixou arquivos"
[ -f "$HOME/.advpp/keys/minha.private.json" ] || falha "desinstalar apagou a carteira"
grep -q "minha.private.json" "$TMP/des.log" || falha "desinstalar nao avisou onde ficou a carteira"
ok "desinstalar remove o no e preserva a carteira"
echo "CENARIO INSTALADOR PASSOU"
