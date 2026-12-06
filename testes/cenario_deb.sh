#!/bin/sh
# Cenario: pacote .deb instalado de verdade (dpkg -i) num container Debian 12, usado por um
# usuario comum: primeiro uso cria a carteira e o no dele, o no sobe e acompanha a rede (no
# semente no host), a remocao do pacote preserva a carteira. Precisa de docker e da imagem
# debian:12-slim ja presente (o cenario nao baixa nada); sem eles, e pulado.
. "$(dirname "$0")/lib.sh"
command -v advplc > /dev/null || falha "advplc fora do PATH"
command -v dpkg-deb > /dev/null && command -v docker > /dev/null && docker image inspect debian:12-slim > /dev/null 2>&1 \
    || { echo "PULADO cenario deb (sem dpkg-deb, docker ou imagem debian:12-slim)"; exit 0; }

CS=$(cart gerar semente | kv endereco)
cfg 1 true "$CS"; sobe_no 1
XOTVS_ADVPLC_LINUX_AMD64=$(command -v advplc) sh "$RAIZ/pacotes/empacotar.sh" local "$TMP/dist" > "$TMP/emp.log" 2>&1 \
    || falha "empacotar: $(tail -3 "$TMP/emp.log")"
DEB=$(ls "$TMP"/dist/charcutaria-xotvs_*_amd64.deb) || falha ".deb nao gerado"
[ "$(dpkg-deb -f "$DEB" Package)" = charcutaria-xotvs ] || falha "Package"
V=$(dpkg-deb -f "$DEB" Version); case "$V" in *~local) ;; *) falha "Version $V";; esac
dpkg-deb -c "$DEB" | grep -q "./opt/charcutaria-xotvs/bin/advplc" || falha "deb sem advplc"
dpkg-deb -c "$DEB" | grep -q "./usr/bin/xotvs" || falha "deb sem /usr/bin/xotvs"
dpkg-deb -c "$DEB" | grep -q "./usr/share/applications/charcutaria-xotvs-carteira.desktop" || falha "deb sem atalho"
ok ".deb $V com advplc, comando xotvs e atalho"

cp "$DEB" "$TMP/x.deb"
cat > "$TMP/dentro.sh" <<'IN'
set -e
dpkg -i --force-depends /t/x.deb > /t/dpkg.log 2>&1 || { cat /t/dpkg.log; exit 11; }
useradd -m ana
su ana -c 'printf "senha-boa-1\nsenha-boa-1\n" | XOTVS_INST_PEERS=127.0.0.1:18801 sh /opt/charcutaria-xotvs/instalar.sh' > /t/inst.log 2>&1 || exit 12
D=/home/ana/.local/share/charcutaria-xotvs
grep -q '"escutar":"127.0.0.1"' $D/no.json || exit 13
P=$(sed 's/.*"porta":\([0-9]*\).*/\1/' $D/no.json)
su ana -c "XOTVS_BITS=12 sh $D/iniciar-no.sh" & 
i=0
until [ $i -ge 90 ]; do
    a=$(bash -c "exec 3<>/dev/tcp/127.0.0.1/$P && printf 'GET /status HTTP/1.0\r\n\r\n' >&3 && cat <&3" 2>/dev/null | sed -n 's/.*"altura":\([0-9]*\).*/\1/p')
    [ "${a:-0}" -ge 3 ] && break
    i=$((i + 1)); sleep 1
done
[ "${a:-0}" -ge 3 ] || exit 14
pkill -u ana advplc || true
dpkg -r charcutaria-xotvs > /t/rm.log 2>&1 || exit 15
[ ! -e /opt/charcutaria-xotvs ] || exit 16
[ -f /home/ana/.advpp/keys/minha.private.json ] || exit 17
echo DENTRO-OK
IN
R=$(docker run --rm --network host -v "$TMP:/t" debian:12-slim sh /t/dentro.sh 2>&1 | tail -3)
echo "$R" | grep -q DENTRO-OK || falha "no container: $R (inst: $(tail -3 "$TMP/inst.log" 2>/dev/null))"
ok "dpkg -i, primeiro uso de um usuario cria carteira e no, no acompanha a rede, dpkg -r preserva a carteira"
echo "CENARIO DEB PASSOU"
