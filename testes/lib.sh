# Funcoes comuns dos cenarios (sh + curl + python3 para ler JSON).
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
export HOME="$TMP" ADVPP_PQ_PASS=teste TZ=UTC XOTVS_REDE=local XOTVS_BITS=12

falha() { echo "FALHA $1"; exit 1; }
ok() { echo "OK    $1"; }

# cfg <n> <minerar true|false> <endereco_minerador> <peer>... -> $TMP/no<n>.json (porta 1880<n>)
cfg() {
    n=$1; m=$2; e=$3; shift 3
    p=$(for x in "$@"; do printf '"%s",' "$x"; done | sed 's/,$//')
    printf '{"porta":1880%s,"eu":"127.0.0.1:1880%s","peers":[%s],"endereco_minerador":"%s","minerar":%s}\n' \
        "$n" "$n" "$p" "$e" "$m" > "$TMP/no$n.json"
}

# sobe_no <n>: roda o no n em background e espera /status responder
sobe_no() {
    (cd "$RAIZ" && XOTVS_CONFIG="$TMP/no$1.json" exec advplc run xotvs.prw --db-path "$TMP/n$1.db" >> "$TMP/n$1.log" 2>&1) &
    eval "PID_$1=$!"
    espera 20 "curl -s -m 2 http://127.0.0.1:1880$1/status" || falha "no $1 nao subiu (log: $TMP/n$1.log)"
}

para_no() {
    eval "p=\${PID_$1:-}"
    [ -n "$p" ] && kill "$p" 2>/dev/null && wait "$p" 2>/dev/null
    eval "PID_$1="
    return 0
}

# st <n> <campo>: campo do /status do no n
st() { curl -s -m 5 "http://127.0.0.1:1880$1/status" | python3 -c "import sys,json;v=json.load(sys.stdin)['$2'];print(int(v) if isinstance(v,(int,float)) else v)"; }

# espera <segundos> <comando>: repete ate o comando dar certo
espera() {
    t=0
    while [ "$t" -lt "$1" ]; do
        sh -c "$2" > /dev/null 2>&1 && return 0
        sleep 1; t=$((t + 1))
    done
    return 1
}

limpa() { for n in 1 2 3 4; do para_no $n; done; rm -rf "$TMP"; }
trap limpa EXIT

# cart <acao> <carteira> [destino] [valor] [no]: roda a carteira; imprime a saida, codigo de saida dela
cart() {
    (cd "$RAIZ" && XOTVS_ACAO=$1 XOTVS_CARTEIRA=$2 XOTVS_DESTINO=${3:-} XOTVS_VALOR=${4:-} \
        XOTVS_NO=${5:-127.0.0.1:18801} advplc run carteira.prw --db-path "$TMP/cart.db" 2>&1)
}
# valor de uma chave "k=v" na saida da carteira
kv() { grep "^$1=" | head -1 | cut -d= -f2-; }
