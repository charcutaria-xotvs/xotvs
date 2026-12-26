#!/bin/sh
# O no e o validador em Python (escrito por outro revisor) dao o mesmo veredito para milhares de blocos validos
# e invalidos? XOTVS_CASOS por semente (padrao 500), XOTVS_SEMENTES (padrao "1 2 3 4"), em paralelo.
# XOTVS_ESTRAGA="s/regra/errada/": estraga uma regra na copia do no; o cenario tem de falhar (prova que ele enxerga).
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=4 XOTVS_CONDICOES=6
mkdir "$TMP/r" && cp "$RAIZ"/*.prw "$TMP/r/" && mkdir "$TMP/r/testes" && cp "$RAIZ/testes/prova_diferencial.prw" "$TMP/r/testes/"
sed -i '/^Static Function AssinaturaOk/{n;s/.*/Return cAss == Left(Replicate(SHA256(cChave + "|" + cId), 71), 4500)/}' "$TMP/r/nucleo.prw"
grep -q 'Replicate(SHA256(cChave' "$TMP/r/nucleo.prw" || falha "nao troquei a assinatura"
if [ -n "${XOTVS_ESTRAGA:-}" ]; then
    cp "$TMP/r/nucleo.prw" "$TMP/antes"; sed -i "$XOTVS_ESTRAGA" "$TMP/r/nucleo.prw"
    cmp -s "$TMP/antes" "$TMP/r/nucleo.prw" && { echo "ESTRAGO NAO PEGOU"; exit 2; }
fi
um() {
    python3 -B "$RAIZ/testes/diferencial.py" gera "$1" "${XOTVS_CASOS:-500}" "$TMP/c$1" || return 1
    (cd "$TMP/r/testes" && XOTVS_CORPUS="$TMP/c$1" advplc run prova_diferencial.prw --db-path "$TMP/d$1.db" 2>&1) || return 1
    python3 -B "$RAIZ/testes/diferencial.py" compara "$TMP/c$1" "$TMP/c$1.no" $XOTVS_V && : > "$TMP/bom$1"
}
for s in ${XOTVS_SEMENTES:-1 2 3 4}; do um "$s" > "$TMP/s$s.log" 2>&1 & done; wait
for s in ${XOTVS_SEMENTES:-1 2 3 4}; do echo "semente $s:"; cat "$TMP/s$s.log"; [ -f "$TMP/bom$s" ] || r=1; done
[ -z "${r:-}" ] || falha "divergencia"
echo "CENARIO DIFERENCIAL PASSOU"
