#!/bin/sh
# Instalador de um comando da charcutaria XOTVS para Linux e macOS:
#   curl -fsSL https://raw.githubusercontent.com/charcutaria-xotvs/xotvs/main/instalar-xotvs.sh | sh
# Baixa da ultima release o pacote do seu sistema e processador, confere a assinatura e a soma SHA-256 e roda o
# instalador dele (cria a carteira, pedindo a senha, e liga o no a cada login). Rodar de novo
# atualiza; carteira e configuracao ficam.
# Variaveis opcionais: XOTVS_BASE (de onde baixar), XOTVS_ENTRADA (de onde ler a senha; padrao o
# terminal, ja que a entrada padrao e este script quando ele vem por "| sh").
set -eu
case "$(uname -s)" in
    Linux) SO=linux ;;
    Darwin) SO=macos ;;
    *) echo "sistema nao suportado: $(uname -s) (no Windows, use o instalador .exe)"; exit 1 ;;
esac
case "$(uname -m)" in
    x86_64 | amd64) ARQ=amd64 ;;
    aarch64 | arm64) ARQ=arm64 ;;
    *) echo "processador nao suportado: $(uname -m)"; exit 1 ;;
esac
BASE=${XOTVS_BASE:-https://github.com/charcutaria-xotvs/xotvs/releases/latest/download}
ENTRADA=${XOTVS_ENTRADA:-/dev/tty}
PAC=xotvs-$SO-$ARQ.tar.gz
command -v curl > /dev/null || { echo "instale o curl e rode de novo"; exit 1; }
command -v ssh-keygen > /dev/null && ! ssh-keygen -Y verify 2>&1 | grep -qiE 'illegal|unknown|invalid option' \
    || { echo "para conferir a assinatura falta o ssh-keygen (OpenSSH 8.1 ou mais novo); nada foi instalado."
         echo "Instale o OpenSSH (Debian/Ubuntu: sudo apt install openssh-client; Fedora: sudo dnf install openssh; Alpine: apk add openssh-keygen) e rode de novo."; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
echo "charcutaria XOTVS: baixando $PAC..."
curl -fsSL -o "$T/$PAC" "$BASE/$PAC" && curl -fsSL -o "$T/SHA256SUMS" "$BASE/SHA256SUMS" \
    || { echo "nao consegui baixar de $BASE"; exit 1; }
# A chave que assina fica fora do GitHub: quem trocar os arquivos da release nao consegue assinar.
ASSINANTE=${XOTVS_ASSINANTE:-"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILtRbS/6y2GAdsiYHGFtTusPPsz+9qjz/0WktJegtM2J"}
# Sem conferir a assinatura nao instala: a soma sozinha vem do mesmo lugar que o pacote.
curl -fsSL -o "$T/SHA256SUMS.sig" "$BASE/SHA256SUMS.sig" || { echo "a release esta sem assinatura; nada foi instalado"; exit 1; }
echo "xotvs $ASSINANTE" > "$T/assinante"
ssh-keygen -Y verify -f "$T/assinante" -I xotvs -n xotvs -s "$T/SHA256SUMS.sig" < "$T/SHA256SUMS" > /dev/null 2>&1 \
    || { echo "assinatura nao confere: release adulterada; nada foi instalado"; exit 1; }
ESPERADA=$(grep " $PAC\$" "$T/SHA256SUMS" | cut -d' ' -f1)
if command -v sha256sum > /dev/null; then OBTIDA=$(sha256sum "$T/$PAC" | cut -d' ' -f1)
else OBTIDA=$(shasum -a 256 "$T/$PAC" | cut -d' ' -f1); fi
[ -n "$ESPERADA" ] && [ "$ESPERADA" = "$OBTIDA" ] || { echo "soma SHA-256 nao confere: pacote corrompido ou adulterado; nada foi instalado"; exit 1; }
tar xzf "$T/$PAC" -C "$T"
sh "$T"/xotvs-*/instalar.sh < "$ENTRADA"
