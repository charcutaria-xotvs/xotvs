#!/bin/sh
# Abre a carteira da charcutaria XOTVS no navegador.
# Uso: sh carteira.sh [nome]          (nome da carteira, padrao "minha")
# Variaveis opcionais: XOTVS_NO (no usado; padrao o no publico), XOTVS_PORTA (padrao 18899),
# XOTVS_ABRIR=0 para nao abrir o navegador sozinho.
# A senha e pedida aqui, nao fica em arquivo e so vale enquanto este terminal estiver aberto.
set -eu
cd "$(dirname "$0")"
[ -x bin/advplc ] && PATH="$PWD/bin:$PATH"   # pacote instalado traz o proprio advplc
command -v advplc > /dev/null || { echo "advplc (X-Polio >= 6.8.0) nao encontrado no PATH"; exit 1; }
NOME=${1:-minha}
case "$NOME" in *[!a-zA-Z0-9_-]*|"") echo "nome invalido: use letras, numeros, - e _"; exit 1;; esac
export XOTVS_CARTEIRA="$NOME"
export XOTVS_NO="${XOTVS_NO:-https://xotvs.itmix.com.br}"
export XOTVS_PORTA="${XOTVS_PORTA:-18899}"

pede_senha() {
    printf '%s' "$1" >&2
    if [ -t 0 ]; then stty -echo; fi
    IFS= read -r S || S=""
    if [ -t 0 ]; then stty echo; echo >&2; fi
    printf '%s' "$S"
}
if [ -f "$HOME/.advpp/keys/$NOME.private.json" ]; then
    SENHA=$(pede_senha "Senha da carteira $NOME: ")
else
    echo "A carteira $NOME ainda nao existe: escolha uma senha (ela cifra a chave; sem ela as moedas se perdem)."
    SENHA=$(pede_senha "Nova senha: ")
    [ ${#SENHA} -ge 8 ] || { echo "use pelo menos 8 caracteres"; exit 1; }
    [ "$(pede_senha 'Repita a senha: ')" = "$SENHA" ] || { echo "as senhas nao conferem"; exit 1; }
fi
[ -n "$SENHA" ] || { echo "senha vazia"; exit 1; }
VAR=$(printf '%s' "$NOME" | tr 'a-z' 'A-Z' | tr -c 'A-Z0-9' '_')_PQ_PASS
export "$VAR=$SENHA"
# Token novo a cada abertura; um servico que reinicia sozinho pode fixa-lo passando
# XOTVS_TOKEN (64 hex), para o link aberto no navegador continuar valendo.
if ! printf '%s' "${XOTVS_TOKEN:-}" | grep -qxE '[0-9a-f]{64}'; then
    XOTVS_TOKEN=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')
fi
export XOTVS_TOKEN

advplc run carteira_web.prw &
PID=$!
trap 'kill $PID 2>/dev/null' INT TERM EXIT
URL="http://127.0.0.1:$XOTVS_PORTA/"
i=0
until curl -s -o /dev/null -m 2 "$URL"; do
    i=$((i + 1)); [ $i -lt 20 ] || { echo "a carteira nao subiu"; exit 1; }
    kill -0 $PID 2>/dev/null || { echo "a carteira encerrou (porta $XOTVS_PORTA ocupada?)"; exit 1; }
    sleep 1
done
# O token vai no fragmento (#): o navegador nao o manda ao servidor e a pagina nao o contem.
echo "Carteira aberta em $URL#$XOTVS_TOKEN (feche este terminal ou aperte Ctrl+C para fechar a carteira)."
if [ "${XOTVS_ABRIR:-1}" != 0 ]; then
    xdg-open "$URL#$XOTVS_TOKEN" > /dev/null 2>&1 || open "$URL#$XOTVS_TOKEN" > /dev/null 2>&1 || true
fi
wait $PID
