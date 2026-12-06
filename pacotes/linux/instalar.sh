#!/bin/sh
# Instala a charcutaria XOTVS para este usuario: um no que sobe sozinho com a sessao (servico
# systemd de usuario, prioridade minima, escuta so em 127.0.0.1) e minera para a carteira
# "minha", criada aqui se ainda nao existir. A carteira abre pelo atalho "Carteira XOTVS",
# que pede a senha; a senha nunca fica gravada.
# Rodar de novo atualiza os programas e preserva carteira e configuracao.
# Uso: sh instalar.sh      (opcional: XOTVS_INST_PEERS=host:porta,... para outros nos iniciais)
set -eu
ORIG=$(cd "$(dirname "$0")" && pwd)
D=$HOME/.local/share/charcutaria-xotvs
U=$HOME/.config/systemd/user/charcutaria-xotvs.service
A=$HOME/.local/share/applications/charcutaria-xotvs-carteira.desktop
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

if [ -n "${XOTVS_INST_SEM_SERVICO:-}" ] || ! command -v systemctl > /dev/null; then SC=""; else SC="systemctl --user"; fi
[ -n "$SC" ] && $SC stop charcutaria-xotvs.service 2> /dev/null || true
mkdir -p "$D/bin" "$(dirname "$U")" "$(dirname "$A")"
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
    while command -v ss > /dev/null && ss -ltn | grep -q "[:.]$PORTA "; do PORTA=$((PORTA + 1)); done
    PEERS=$(printf '%s' "${XOTVS_INST_PEERS:-https://xotvs.itmix.com.br}" | sed 's/[^,][^,]*/"&"/g')
    printf '{"porta":%s,"eu":"","escutar":"127.0.0.1","peers":[%s],"endereco_minerador":"%s","minerar":true}\n' \
        "$PORTA" "$PEERS" "$END" > "$D/no.json"
fi
PORTA=$(sed 's/.*"porta":\([0-9]*\).*/\1/' "$D/no.json")

cat > "$D/iniciar-no.sh" <<INI
#!/bin/sh
# Sobe o no XOTVS deste usuario (chamado pelo servico charcutaria-xotvs). Se o pacote de
# origem mudou (ex.: apt upgrade), traz os programas novos antes; carteira e no.json ficam.
cd "$D" || exit 1
O="$ORIG"
if [ -f "\$O/VERSAO" ] && ! cmp -s "\$O/VERSAO" VERSAO; then
    cp "\$O"/*.prw "\$O"/*.html "\$O"/qr.js "\$O"/carteira.sh "\$O"/desinstalar.sh "\$O"/REDE "\$O"/LICENSE . \\
        && cp -r "\$O/vendor" . && cp "\$O/bin/advplc" bin/advplc.novo && mv bin/advplc.novo bin/advplc \\
        && cp "\$O/VERSAO" VERSAO
fi
TZ=UTC XOTVS_REDE=\$(cat REDE) XOTVS_CONFIG=no.json exec nice -n 19 bin/advplc run xotvs.prw --db-path "no-\$(cat REDE).db" >> no.log 2>&1
INI
cat > "$U" <<UNIT
[Unit]
Description=No charcutaria XOTVS (rede $REDE)
After=network-online.target
StartLimitIntervalSec=600
StartLimitBurst=5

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
echo
echo "Pronto. Sua carteira: $END"
echo "O no sobe sozinho a cada login, em http://127.0.0.1:$PORTA/ (explorador), e minera para essa carteira."
echo "Abra a carteira pelo atalho \"Carteira XOTVS\" no menu de aplicativos."
echo "Para o no rodar mesmo sem login: loginctl enable-linger $(id -un)"
echo "Desinstalar: sh $D/desinstalar.sh (a carteira fica em $HOME/.advpp/keys)"
