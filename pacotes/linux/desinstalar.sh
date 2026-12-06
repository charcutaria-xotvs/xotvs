#!/bin/sh
# Remove o no e o atalho da charcutaria XOTVS deste usuario. A carteira NAO e apagada.
set -eu
D=$HOME/.local/share/charcutaria-xotvs
if [ -z "${XOTVS_INST_SEM_SERVICO:-}" ] && command -v systemctl > /dev/null; then
    systemctl --user disable --now charcutaria-xotvs.service 2> /dev/null || true
fi
rm -f "$HOME/.config/systemd/user/charcutaria-xotvs.service" "$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop"
rm -rf "$D"
echo "No XOTVS removido. Sua carteira continua em $HOME/.advpp/keys/minha.private.json (e .public.json): guarde-a."
