#!/bin/sh
# Gera os pacotes pre-compilados da charcutaria XOTVS para uma rede:
#   xotvs-<versao>-<rede>-linux-<arq>.tar.gz   (descompacte e rode: sh instalar.sh)
#   charcutaria-xotvs_<versao>~<rede>_<arq>.deb  (Debian/Ubuntu/Mint: sudo apt install ./arquivo.deb;
#                                                  na rede comunidade a versao e <versao>+comunidade)
#   xotvs-<versao>-<rede>-windows-amd64.exe    (instalador NSIS; precisa de makensis)
# Uso: sh pacotes/empacotar.sh <rede> <pasta-de-saida>
# advplc de cada alvo: XOTVS_ADVPLC_LINUX_AMD64, XOTVS_ADVPLC_LINUX_ARM64, XOTVS_ADVPLC_WINDOWS_AMD64
# (alvo sem advplc e pulado).
set -eu
[ $# -eq 2 ] || { echo "uso: $0 <rede> <saida>"; exit 1; }
REDE=$1; mkdir -p "$2"; SAIDA=$(cd "$2" && pwd)
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
VER=$(sed -n 's/^#define XO_VERSAO *"\(.*\)"/\1/p' "$RAIZ/xotvs.prw")
CARIMBO=$(date -u +%Y%m%d%H%M%S)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

monta() {   # monta <pasta> <advplc> <nome-do-binario>
    mkdir -p "$1/bin" "$1/vendor"
    (cd "$RAIZ" && cp nucleo.prw cadeia.prw xotvs.prw carteira.prw carteira_comum.prw carteira_web.prw \
        carteira.html explorador.html qr.js LICENSE "$1/" && cp vendor/* "$1/vendor/")
    printf '%s\n' "$REDE" > "$1/REDE"
    printf '%s %s %s\n' "$VER" "$REDE" "$CARIMBO" > "$1/VERSAO"   # muda a cada pacote: o no instalado se atualiza
    cp "$2" "$1/bin/$3"; chmod 755 "$1/bin/$3"
}
for ARQ in amd64 arm64; do
    eval "B=\${XOTVS_ADVPLC_LINUX_$(echo $ARQ | tr a-z A-Z):-}"
    [ -n "$B" ] || { echo "pulado linux-$ARQ (sem advplc)"; continue; }
    P=$T/linux-$ARQ/xotvs-$VER
    monta "$P" "$B" advplc
    cp "$RAIZ/carteira.sh" "$RAIZ/pacotes/linux/instalar.sh" "$RAIZ/pacotes/linux/desinstalar.sh" "$P/"
    tar czf "$SAIDA/xotvs-$VER-$REDE-linux-$ARQ.tar.gz" -C "$T/linux-$ARQ" "xotvs-$VER"
    echo "gerado xotvs-$VER-$REDE-linux-$ARQ.tar.gz"
    command -v dpkg-deb > /dev/null || { echo "pulado .deb linux-$ARQ (sem dpkg-deb)"; continue; }
    R=$T/deb-$ARQ
    mkdir -p "$R/opt" "$R/usr/bin" "$R/usr/share/applications" "$R/DEBIAN"
    cp -r "$P" "$R/opt/charcutaria-xotvs"
    cp "$RAIZ/pacotes/linux/xotvs" "$R/usr/bin/xotvs"; chmod 755 "$R/usr/bin/xotvs"
    cp "$RAIZ/pacotes/linux/charcutaria-xotvs-carteira.desktop" "$R/usr/share/applications/"
    cp "$RAIZ/pacotes/linux/prerm" "$R/DEBIAN/prerm"; chmod 755 "$R/DEBIAN/prerm"
    case "$REDE" in comunidade) DV=$VER+$REDE;; *) DV=$VER~$REDE;; esac
    cat > "$R/DEBIAN/control" <<CTL
Package: charcutaria-xotvs
Version: $DV
Architecture: $ARQ
Maintainer: charcutaria XOTVS <xotvs@charcutaria.invalid>
Depends: curl
Recommends: xdg-utils
Section: net
Priority: optional
Installed-Size: $(du -sk "$R/opt" | cut -f1)
Homepage: https://github.com/charcutaria-xotvs/xotvs
Description: no e carteira da charcutaria XOTVS (rede $REDE)
 Cada usuario, ao abrir "Carteira XOTVS" (ou rodar xotvs) pela primeira vez, cria a
 sua carteira e liga um no que minera para ela a cada login, com prioridade minima de
 CPU e escutando so em 127.0.0.1. A senha da carteira nunca fica gravada.
CTL
    dpkg-deb --root-owner-group -Zxz --build "$R" "$SAIDA/charcutaria-xotvs_${DV}_$ARQ.deb" > /dev/null
    echo "gerado charcutaria-xotvs_${DV}_$ARQ.deb"
done
B=${XOTVS_ADVPLC_WINDOWS_AMD64:-}
if [ -n "$B" ]; then
    command -v makensis > /dev/null || { echo "makensis nao encontrado"; exit 1; }
    P=$T/win
    monta "$P" "$B" advplc.exe
    cp "$RAIZ"/pacotes/windows/*.ps1 "$P/"
    makensis -V2 -DVERSAO="$VER" -DREDE="$REDE" -DFONTE="$P" \
        -DSAIDA="$SAIDA/xotvs-$VER-$REDE-windows-amd64.exe" "$RAIZ/pacotes/windows/xotvs.nsi"
    echo "gerado xotvs-$VER-$REDE-windows-amd64.exe"
else
    echo "pulado windows-amd64 (sem advplc)"
fi
