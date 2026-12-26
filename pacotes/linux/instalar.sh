#!/bin/sh
# Instala a charcutaria XOTVS para este usuario (Linux ou macOS): um no que sobe sozinho com a
# sessao (servico systemd de usuario no Linux, LaunchAgent no macOS; prioridade minima, escuta so
# em 127.0.0.1) e minera para a carteira
# "minha", criada aqui se ainda nao existir. A carteira abre pelo atalho "Carteira XOTVS",
# que pede a senha; a senha nunca fica gravada.
# Rodar de novo atualiza os programas e preserva carteira e configuracao.
# Uso: sh instalar.sh      (opcional: XOTVS_INST_PEERS=host:porta,... para outros nos iniciais)
set -eu
ORIG=$(cd "$(dirname "$0")" && pwd)
D=$HOME/.local/share/charcutaria-xotvs
U=$HOME/.config/systemd/user/charcutaria-xotvs.service
A=$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop
SO=${XOTVS_INST_SO:-$(uname -s)}
PL=$HOME/Library/LaunchAgents/com.charcutaria.xotvs.plist
CMD="$HOME/Applications/Carteira XOTVS.command"
REDE=$(cat "$ORIG/REDE")
CART=minha

pede_senha() {
    printf '%s' "$1" >&2
    if [ -t 0 ]; then stty -echo; fi
    IFS= read -r S || S=""
    if [ -t 0 ]; then stty echo; echo >&2; fi
    printf '%s' "$S"
}
roda() { (cd "$D" && XOTVS_ACAO=$1 XOTVS_CARTEIRA=$CART bin/advplc run carteira.prw --db-path "$D/.carteira-cli.db" 2>&1); }

if [ ! -f "$HOME/.advpp/keys/$CART.private.json" ] && [ ! -f "$D/no.json" ]; then
    echo "Vamos criar a sua carteira XOTVS. Escolha uma senha: ela cifra a chave e, sem ela, as moedas se perdem."
    SENHA=$(pede_senha "Nova senha: ")
    [ ${#SENHA} -ge 8 ] || { echo "use pelo menos 8 caracteres"; exit 1; }
    [ "$(pede_senha 'Repita a senha: ')" = "$SENHA" ] || { echo "as senhas nao conferem"; exit 1; }
fi

# Pacote antigo, mesmo assinado, traria de volta defeito ja corrigido: so com pedido expresso.
feito() { awk '{print $3}' "$1/VERSAO" 2> /dev/null || true; }
A0=$(feito "$D"); N0=$(feito "$ORIG")
if [ -n "$A0" ] && [ "${N0:-0}" -lt "$A0" ] && [ -z "${XOTVS_VOLTAR:-}" ]; then
    echo "este pacote ($(cat "$ORIG/VERSAO")) e mais antigo que o instalado ($(cat "$D/VERSAO")); nada foi mudado."
    echo "Para voltar mesmo assim: XOTVS_VOLTAR=1"; exit 1
fi

SC=""; LC=""
if [ -z "${XOTVS_INST_SEM_SERVICO:-}" ]; then
    if [ "$SO" = Darwin ]; then LC="gui/$(id -u)"
    elif command -v systemctl > /dev/null; then SC="systemctl --user"; fi
fi
[ -n "$SC" ] && $SC stop charcutaria-xotvs.service 2> /dev/null || true
[ -n "$LC" ] && launchctl bootout "$LC/com.charcutaria.xotvs" 2> /dev/null || true
mkdir -p "$D/bin"
cp "$ORIG"/*.prw "$ORIG"/*.html "$ORIG"/qr.js "$ORIG"/carteira.sh "$ORIG"/desinstalar.sh "$ORIG"/REDE "$ORIG"/VERSAO "$ORIG"/LICENSE "$D/"
cp -r "$ORIG/vendor" "$D/"
cp "$ORIG/bin/advplc" "$D/bin/advplc"; chmod 755 "$D/bin/advplc"

if [ ! -f "$HOME/.advpp/keys/$CART.private.json" ]; then
    VAR=$(printf '%s' "$CART" | tr 'a-z' 'A-Z')_PQ_PASS
    export "$VAR=$SENHA"
    roda gerar > /dev/null || { echo "nao consegui criar a carteira"; exit 1; }
    unset "$VAR"
fi
END=$(roda endereco | sed -n 's/^endereco=//p' | head -1)
[ ${#END} -eq 64 ] || { echo "nao consegui ler o endereco da carteira"; exit 1; }

if [ ! -f "$D/no.json" ]; then
    PORTA=18810
    ocupada() { if command -v ss > /dev/null; then ss -ltn | grep -q "[:.]$1 "; else nc -z 127.0.0.1 "$1" 2> /dev/null; fi; }
    while ocupada "$PORTA"; do PORTA=$((PORTA + 1)); done
    PEERS=$(printf '%s' "${XOTVS_INST_PEERS:-https://xotvs.itmix.com.br}" | sed 's/[^,][^,]*/"&"/g')
    printf '{"porta":%s,"eu":"","escutar":"127.0.0.1","peers":[%s],"endereco_minerador":"%s","minerar":true,"tokens":true}\n' \
        "$PORTA" "$PEERS" "$END" > "$D/no.json"
fi
PORTA=$(sed 's/.*"porta":\([0-9]*\).*/\1/' "$D/no.json")

cat > "$D/iniciar-no.sh" <<INI
#!/bin/sh
# Sobe o no XOTVS deste usuario (chamado pelo servico charcutaria-xotvs). Se o pacote de
# origem mudou (ex.: apt upgrade), traz os programas novos antes; carteira e no.json ficam.
cd "$D" || exit 1
O="$ORIG"
# So atualiza de pasta do root (pacote .deb) ou deste usuario: a pasta de origem do "curl | sh"
# era temporaria e, apagada, outro usuario da maquina poderia recria-la com um advplc dele.
DONO=\$(stat -c %u "\$O" 2> /dev/null || stat -f %u "\$O" 2> /dev/null || echo x)
if [ "\$DONO" != 0 ] && [ "\$DONO" != "\$(id -u)" ]; then O=/nenhuma; fi
if [ -f "\$O/VERSAO" ] && ! cmp -s "\$O/VERSAO" VERSAO; then
    cp "\$O"/*.prw "\$O"/*.html "\$O"/qr.js "\$O"/carteira.sh "\$O"/desinstalar.sh "\$O"/REDE "\$O"/LICENSE . \\
        && cp -r "\$O/vendor" . && cp "\$O/bin/advplc" bin/advplc.novo && mv bin/advplc.novo bin/advplc \\
        && cp "\$O/VERSAO" VERSAO
fi
TZ=UTC XOTVS_REDE=\$(cat REDE) XOTVS_CONFIG=no.json exec nice -n 19 bin/advplc run xotvs.prw --db-path "no-\$(cat REDE).db" >> no.log 2>&1
INI
if [ "$SO" = Darwin ]; then
    mkdir -p "$(dirname "$PL")" "$(dirname "$CMD")"
    cat > "$PL" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>com.charcutaria.xotvs</string>
    <key>ProgramArguments</key><array><string>/bin/sh</string><string>$D/iniciar-no.sh</string></array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
    <key>ThrottleInterval</key><integer>30</integer>
    <key>ProcessType</key><string>Background</string>
    <key>Nice</key><integer>19</integer>
</dict>
</plist>
PLIST
    printf '#!/bin/sh\n# Abre a carteira XOTVS (pede a senha); feche esta janela para fechar a carteira.\nXOTVS_NO=127.0.0.1:%s exec sh "%s/carteira.sh" %s\n' \
        "$PORTA" "$D" "$CART" > "$CMD"
    chmod 755 "$CMD"
    [ -n "$LC" ] && launchctl bootstrap "$LC" "$PL"
    ATALHO="o atalho \"Carteira XOTVS\" na pasta Aplicativos da sua pasta pessoal (~/Applications)"
else
    mkdir -p "$(dirname "$U")" "$(dirname "$A")"
    cat > "$U" <<UNIT
[Unit]
Description=No charcutaria XOTVS (rede $REDE)
After=network-online.target
StartLimitIntervalSec=0

[Service]
ExecStart=/bin/sh $D/iniciar-no.sh
Nice=19
Restart=on-failure
RestartSec=30

[Install]
WantedBy=default.target
UNIT
    cat > "$A" <<DESK
[Desktop Entry]
Type=Application
Name=Carteira XOTVS
Comment=Abre a carteira da charcutaria XOTVS no navegador (pede a senha)
Exec=env XOTVS_NO=127.0.0.1:$PORTA sh $D/carteira.sh $CART
Terminal=true
Categories=Finance;
DESK
    if [ -n "$SC" ]; then
        $SC daemon-reload && $SC enable --now charcutaria-xotvs.service
    fi
    ATALHO="o atalho \"Carteira XOTVS\" no menu de aplicativos"
fi
echo
echo "Pronto. Sua carteira: $END"
echo "O no sobe sozinho a cada login, em http://127.0.0.1:$PORTA/ (explorador), e minera para essa carteira."
echo "Abra a carteira por $ATALHO."
[ "$SO" = Darwin ] || echo "Para o no rodar mesmo sem login: loginctl enable-linger $(id -un)"
echo "Desinstalar: sh $D/desinstalar.sh (a carteira fica em $HOME/.advpp/keys)"
