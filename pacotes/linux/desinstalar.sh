#!/bin/sh
# Remove o no e o atalho da charcutaria XOTVS deste usuario. A carteira NAO e apagada.
set -eu
D=$HOME/.local/share/charcutaria-xotvs
PL=$HOME/Library/LaunchAgents/com.charcutaria.xotvs.plist
if [ -z "${XOTVS_INST_SEM_SERVICO:-}" ]; then
    if [ "${XOTVS_INST_SO:-$(uname -s)}" = Darwin ]; then
        launchctl bootout "gui/$(id -u)/com.charcutaria.xotvs" 2> /dev/null || true
    elif command -v systemctl > /dev/null; then
        systemctl --user disable --now charcutaria-xotvs.service 2> /dev/null || true
    fi
fi
rm -f "$HOME/.config/systemd/user/charcutaria-xotvs.service" "$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop" \
    "$PL" "$HOME/Applications/Carteira XOTVS.command"
rm -rf "$D"
echo "No XOTVS removido. Sua carteira continua em $HOME/.advpp/keys/minha.private.json (e .public.json): guarde-a."
