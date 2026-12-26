#!/bin/sh
# Cenario: instalador de um comando (instalar-xotvs.sh, o "curl ... | sh" do README) contra uma
# release local (file://): recusa pacote com soma SHA-256 errada sem instalar nada; com a
# release certa cria carteira e no. Tambem o ramo macOS do instalar.sh (simulado com
# XOTVS_INST_SO=Darwin): LaunchAgent valido e atalho .command; desinstalar remove os dois.
. "$(dirname "$0")/lib.sh"
command -v advplc > /dev/null || falha "advplc fora do PATH"
D=$HOME/.local/share/charcutaria-xotvs
A=$(command -v advplc)
XOTVS_ADVPLC_LINUX_AMD64=$A XOTVS_ADVPLC_DARWIN_ARM64=$A XOTVS_ADVPLC_DARWIN_AMD64=$A \
    sh "$RAIZ/pacotes/empacotar.sh" local "$TMP/rel" > "$TMP/emp.log" 2>&1 || falha "empacotar: $(tail -3 "$TMP/emp.log")"
for f in xotvs-linux-amd64.tar.gz xotvs-macos-arm64.tar.gz xotvs-macos-amd64.tar.gz SHA256SUMS; do
    [ -f "$TMP/rel/$f" ] || falha "release sem $f"
done
(cd "$TMP/rel" && sha256sum -c --quiet SHA256SUMS) || falha "SHA256SUMS nao confere"
ok "release com nomes fixos (linux, macos arm64/amd64) e SHA256SUMS"

ssh-keygen -q -t ed25519 -N '' -C '' -f "$TMP/chave"; ssh-keygen -q -t ed25519 -N '' -C '' -f "$TMP/outra"
export XOTVS_ASSINANTE="$(cat "$TMP/chave.pub")"
ssh-keygen -q -Y sign -f "$TMP/chave" -n xotvs "$TMP/rel/SHA256SUMS" 2> /dev/null
printf 'senha-boa-1\nsenha-boa-1\n' > "$TMP/senhas"
um() { XOTVS_BASE="file://$1" XOTVS_ENTRADA="$TMP/senhas" XOTVS_INST_SEM_SERVICO=1 XOTVS_INST_PEERS=127.0.0.1:18801 \
    sh "$RAIZ/instalar-xotvs.sh" > "$TMP/um.log" 2>&1; }
mkdir "$TMP/ruim" && cp "$TMP"/rel/* "$TMP/ruim/" && printf 'x' >> "$TMP/ruim/xotvs-linux-amd64.tar.gz"
um "$TMP/ruim" && falha "aceitou pacote com soma errada"
grep -qi "soma" "$TMP/um.log" || falha "nao explicou a soma errada: $(tail -2 "$TMP/um.log")"
[ -e "$D" ] && falha "instalou mesmo com soma errada"
ok "soma SHA-256 errada: recusa e nao instala nada"
(cd "$TMP/ruim" && sha256sum xotvs-* > SHA256SUMS)
um "$TMP/ruim" && falha "aceitou pacote e soma trocados juntos"
rm "$TMP/ruim/SHA256SUMS.sig"; ssh-keygen -q -Y sign -f "$TMP/outra" -n xotvs "$TMP/ruim/SHA256SUMS" 2> /dev/null
um "$TMP/ruim" && falha "aceitou assinatura de outra chave"
grep -q "assinatura nao confere" "$TMP/um.log" && [ ! -e "$D" ] || falha "assinatura errada: $(tail -2 "$TMP/um.log")"
rm "$TMP/ruim/SHA256SUMS.sig"; um "$TMP/ruim" && falha "aceitou release sem assinatura"
mkdir "$TMP/semssh"; for c in sh curl uname mktemp rm echo grep cut sha256sum tar cat dirname awk; do ln -s "$(command -v $c)" "$TMP/semssh/$c"; done
(PATH="$TMP/semssh"; um "$TMP/rel") && falha "instalou sem ter como conferir a assinatura"
grep -q "openssh-client" "$TMP/um.log" && [ ! -e "$D" ] || falha "sem ssh-keygen: $(tail -2 "$TMP/um.log")"
ok "sem ssh-keygen: explica o que falta e nao instala nada"
ok "pacote e soma trocados juntos, assinatura alheia ou ausente: recusa"
um "$TMP/rel" || falha "instalar-xotvs: $(tail -5 "$TMP/um.log")"
CM=$(cart endereco minha | kv endereco)
[ ${#CM} -eq 64 ] && grep -q "$CM" "$D/no.json" || falha "carteira/no nao criados"
ok "um comando: baixa, confere, instala carteira e no"
V=$(cat "$D/VERSAO"); mkdir "$TMP/velho"; tar xzf "$TMP/rel/xotvs-linux-amd64.tar.gz" -C "$TMP/velho"; I=$(ls -d "$TMP"/velho/xotvs-*); echo "0.0.1 local 20200101000000" > "$I/VERSAO"
XOTVS_INST_SEM_SERVICO=1 sh "$I/instalar.sh" < "$TMP/senhas" > "$TMP/v.log" 2>&1 && falha "voltou para versao antiga sem avisar"
grep -q "mais antigo" "$TMP/v.log" && [ "$(cat "$D/VERSAO")" = "$V" ] || falha "volta: $(tail -2 "$TMP/v.log")"
XOTVS_VOLTAR=1 XOTVS_INST_SEM_SERVICO=1 sh "$I/instalar.sh" < "$TMP/senhas" > "$TMP/v.log" 2>&1 && grep -q '^0.0.1' "$D/VERSAO" || falha "volta pedida: $(tail -2 "$TMP/v.log")"
um "$TMP/rel" && [ "$(cat "$D/VERSAO")" = "$V" ] || falha "atualizar de novo: $(tail -2 "$TMP/um.log")"
ok "pacote antigo: recusa, a nao ser com pedido expresso; o novo entra por cima"

M=$TMP/mac; mkdir -p "$M"; tar xzf "$TMP/rel/xotvs-macos-arm64.tar.gz" -C "$TMP"
I=$(ls -d "$TMP"/xotvs-*/ | head -1)
HOME=$M XOTVS_INST_SO=Darwin XOTVS_INST_SEM_SERVICO=1 XOTVS_INST_PEERS=127.0.0.1:18801 sh "$I/instalar.sh" < "$TMP/senhas" > "$TMP/mac.log" 2>&1 \
    || falha "instalar (macOS): $(tail -5 "$TMP/mac.log")"
PL=$M/Library/LaunchAgents/com.charcutaria.xotvs.plist
python3 -c "
import plistlib,sys
p=plistlib.load(open('$PL','rb'))
assert p['Label']=='com.charcutaria.xotvs' and p['RunAtLoad'] is True and p['ProgramArguments'][-1].endswith('iniciar-no.sh'), p
assert p.get('Nice')==19 and p.get('ProcessType')=='Background', p" || falha "LaunchAgent invalido"
C="$M/Applications/Carteira XOTVS.command"
[ -x "$C" ] && grep -q "carteira.sh" "$C" || falha "atalho .command"
[ -e "$M/.config/systemd/user/charcutaria-xotvs.service" ] && falha "escreveu unit systemd no macOS"
HOME=$M XOTVS_INST_SO=Darwin XOTVS_INST_SEM_SERVICO=1 sh "$M/.local/share/charcutaria-xotvs/desinstalar.sh" > /dev/null 2>&1 || falha "desinstalar (macOS)"
[ -e "$PL" ] || [ -e "$C" ] && falha "desinstalar (macOS) deixou LaunchAgent ou atalho"
[ -f "$M/.advpp/keys/minha.private.json" ] || falha "desinstalar (macOS) apagou a carteira"
ok "macOS (simulado): LaunchAgent valido, atalho .command, desinstalar limpa e preserva a carteira"
echo "CENARIO SCRIPT PASSOU"
