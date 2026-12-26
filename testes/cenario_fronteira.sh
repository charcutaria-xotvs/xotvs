#!/bin/sh
# Troca de ramo em volta do bloco de ativacao, nos dois sentidos e em 60 ordens de chegada.
. "$(dirname "$0")/lib.sh"
export XOTVS_BITS=8 XOTVS_CONDICOES=4
XOTVS_SELO=$(cart gerar selo | kv endereco); export XOTVS_SELO
(cd "$RAIZ/testes" && advplc run prova_fronteira.prw --db-path "$TMP/p.db" 2>&1) || falha "fronteira"
echo "CENARIO FRONTEIRA PASSOU"
