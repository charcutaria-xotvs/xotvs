#!/bin/sh
# Instala um no da charcutaria XOTVS nesta maquina como servico systemd "xotvs"
# (sobe no boot, nice 19, reinicia se cair).
# Uso: sh instalar.sh <config.json> [rede]        (rede: comunidade, o padrao)
#   como root: servico do sistema com usuario proprio (xotvs, sem privilegio), arquivos em /var/lib/xotvs
#   sem root:  servico de usuario, arquivos em ~/.local/share/xotvs (para subir no boot
#              sem login: loginctl enable-linger $USER)
# Requer: advplc (X-Polio >= 6.8.0) no PATH e systemd.
set -eu
[ $# -ge 1 ] || { echo "uso: $0 <config.json> [rede]"; exit 1; }
CFG=$(realpath "$1"); REDE=${2:-comunidade}
NOME=$(basename "$CFG" .json)
ADVPLC=$(command -v advplc) || { echo "advplc nao encontrado no PATH"; exit 1; }
cd "$(dirname "$0")"
if [ "$(id -u)" = 0 ]; then
    DIR=/var/lib/xotvs; UNIDADES=/etc/systemd/system; ALVO=multi-user.target; SC="systemctl"; CASA=$DIR
    USUARIO="User=xotvs
NoNewPrivileges=yes"
    case "$ADVPLC" in /root/*) echo "ponha o advplc em /usr/local/bin: o no nao roda como root e nao le $ADVPLC"; exit 1;; esac
    id xotvs > /dev/null 2>&1 || useradd --system --home-dir "$DIR" --shell /usr/sbin/nologin xotvs
else
    DIR="$HOME/.local/share/xotvs"; UNIDADES="$HOME/.config/systemd/user"; ALVO=default.target; SC="systemctl --user"; CASA=$HOME; USUARIO=""
fi
mkdir -p "$DIR" "$UNIDADES"
cp nucleo.prw cadeia.prw tokens.prw tokens_formato.prw indice.prw xotvs.prw carteira.prw carteira_comum.prw explorador.html "$DIR/"
cp "$CFG" "$DIR/$NOME.json"
cat > "$UNIDADES/xotvs.service" <<UNIT
[Unit]
Description=No charcutaria XOTVS ($NOME, rede $REDE)
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=0

[Service]
$USUARIO
WorkingDirectory=$DIR
Environment=TZ=UTC HOME=$CASA XOTVS_REDE=$REDE XOTVS_CONFIG=$NOME.json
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
[ "$(id -u)" != 0 ] || chown -R xotvs: "$DIR"
$SC daemon-reload
$SC enable xotvs.service
$SC restart xotvs.service
echo "no $NOME ativo (log: $DIR/$NOME.log; parar: $SC stop xotvs)"
