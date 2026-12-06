#!/bin/sh
# Gera os pacotes pre-compilados da charcutaria XOTVS para uma rede:
#   xotvs-<versao>-<rede>-linux-<arq>.tar.gz   (descompacte e rode: sh instalar.sh)
#   xotvs-<versao>-<rede>-windows-amd64.exe    (instalador NSIS; precisa de makensis)
# Uso: sh pacotes/empacotar.sh <rede> <pasta-de-saida>
# advplc de cada alvo: XOTVS_ADVPLC_LINUX_AMD64, XOTVS_ADVPLC_LINUX_ARM64, XOTVS_ADVPLC_WINDOWS_AMD64
# (alvo sem advplc e pulado).
set -eu
[ $# -eq 2 ] || { echo "uso: $0 <rede> <saida>"; exit 1; }
REDE=$1; mkdir -p "$2"; SAIDA=$(cd "$2" && pwd)
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
VER=$(sed -n 's/^#define XO_VERSAO *"\(.*\)"/\1/p' "$RAIZ/xotvs.prw")
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

monta() {   # monta <pasta> <advplc> <nome-do-binario>
    mkdir -p "$1/bin" "$1/vendor"
    (cd "$RAIZ" && cp nucleo.prw cadeia.prw xotvs.prw carteira.prw carteira_comum.prw carteira_web.prw \
        carteira.html explorador.html qr.js LICENSE "$1/" && cp vendor/* "$1/vendor/")
    printf '%s\n' "$REDE" > "$1/REDE"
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
