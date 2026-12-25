#!/bin/sh
# Instala um no da charcutaria XOTVS nesta maquina como servico systemd "xotvs"
# (sobe no boot, nice 19, reinicia se cair).
# Uso: sh instalar.sh <config.json> [rede]        (rede: comunidade, o padrao)
#   como root: servico do sistema, arquivos em /var/lib/xotvs
#   sem root:  servico de usuario, arquivos em ~/.local/share/xotvs (para subir no boot
#              sem login: loginctl enable-linger $USER)
# Requer: advplc (X-Polio >= 6.7.0) no PATH e systemd.
set -eu
[ $# -ge 1 ] || { echo "uso: $0 <config.json> [rede]"; exit 1; }
CFG=$(realpath "$1"); REDE=${2:-comunidade}
NOME=$(basename "$CFG" .json)
ADVPLC=$(command -v advplc) || { echo "advplc nao encontrado no PATH"; exit 1; }
cd "$(dirname "$0")"
if [ "$(id -u)" = 0 ]; then
    DIR=/var/lib/xotvs; UNIDADES=/etc/systemd/system; ALVO=multi-user.target; SC="systemctl"
else
    DIR="$HOME/.local/share/xotvs"; UNIDADES="$HOME/.config/systemd/user"; ALVO=default.target; SC="systemctl --user"
fi
mkdir -p "$DIR" "$UNIDADES"
cp nucleo.prw cadeia.prw tokens.prw tokens_formato.prw indice.prw xotvs.prw carteira.prw carteira_comum.prw explorador.html "$DIR/"
cp "$CFG" "$DIR/$NOME.json"
cat > "$UNIDADES/xotvs.service" <<UNIT
[Unit]
Description=No charcutaria XOTVS ($NOME, rede $REDE)
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=600
StartLimitBurst=5

[Service]
WorkingDirectory=$DIR
Environment=TZ=UTC HOME=$HOME XOTVS_REDE=$REDE XOTVS_CONFIG=$NOME.json
EnvironmentFile=-$DIR/$NOME.env
ExecStart=$ADVPLC run xotvs.prw --db-path $NOME-$REDE.db
Nice=19
Restart=on-failure
RestartSec=30
StandardOutput=append:$DIR/$NOME.log
StandardError=inherit

[Install]
WantedBy=$ALVO
UNIT
$SC daemon-reload
$SC enable xotvs.service
$SC restart xotvs.service
echo "no $NOME ativo (log: $DIR/$NOME.log; parar: $SC stop xotvs)"
