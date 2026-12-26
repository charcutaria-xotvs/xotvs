#include "afirma.prw"
#include "../nucleo.prw"

// Testes do nucleo: formato texto, hash, esforco, assinatura e validacao pura.
User Function TesteNucleo()
    Local nF := 0
    Local aMuitas := Nil, aFim := Nil, aTx := Nil, aTx2 := Nil, aTx3 := Nil, cT := Nil, aB := Nil, aG := Nil, bUtxo := Nil, cA := Nil, cB := Nil, aCb := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    PQCKeyGen("ML-DSA-65+Ed25519", "bob")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cB := U_XoEndereco(U_XoChavePub("bob"))
    aG := U_XoGenese()

    // --- formato
    nF += U_XoChk(Len(cA) == 64 .And. cA != cB, "endereco 64 hex e distinto")
    nF += U_XoChk(U_XoRede()[1] == "local-12-5-60", "rede vem do ambiente")
    nF += U_XoChk(U_XoCharsetOk("ab|0:1;~+/="), "charset ok")
    nF += U_XoChk(!U_XoCharsetOk("a'b") .And. !U_XoCharsetOk('a"b') .And. !U_XoCharsetOk("a b") .And. !U_XoCharsetOk(""), "charset proibido")
    aTx := U_XoCoinbase(1, cA)
    nF += U_XoChk(U_XoTxTexto(aTx) == "|5000000000:" + cA + "|1", "texto coinbase")
    nF += U_XoChk(U_XoTxId(aTx) == SHA256("tx||5000000000:" + cA + "|1"), "id coinbase")
    nF += U_XoChk(U_XoTxId(aTx, "teste-1") == SHA256("tx||5000000000:" + cA + "|1"), "id na teste-1 sem nome da rede")
    nF += U_XoChk(U_XoTxId(aTx, "comunidade-1") == SHA256("tx|comunidade-1||5000000000:" + cA + "|1"), "id na comunidade com nome da rede (sem replay)")
    nF += U_XoChk(U_XoTxTexto(U_XoTxDeTexto(U_XoTxTexto(aTx))) == U_XoTxTexto(aTx), "ida e volta tx")
    nF += U_XoChk(Len(U_XoTxDeTexto(U_XoTxTexto(aTx))[1]) == 0, "coinbase sem entradas")

    // --- teste_formato_lixo (Review Focus 1)
    nF += U_XoChk(U_XoTxDeTexto("x|y") == Nil, "tx com 2 campos -> Nil")
    nF += U_XoChk(U_XoTxDeTexto("|abc:" + cA + "|1") == Nil, "valor nao numerico -> Nil")
    nF += U_XoChk(U_XoTxDeTexto("a:0|1:" + cA + "|0") == Nil, "entrada com 2 subcampos -> Nil")
    nF += U_XoChk(U_XoBlocoDeTexto("1|2|3") == Nil, "cabecalho curto -> Nil")
    nF += U_XoChk(U_XoBlocoDeTexto("1|" + Replicate("0", 64) + "|20261205000000|3|" + SHA256("") + "|x") == Nil, "nonce nao numerico -> Nil")
    nF += U_XoChk(U_XoBlocoDeTexto("1|" + Replicate("0", 64) + "|20261205000000|3|" + SHA256("") + "|7") != Nil, "cabecalho valido sem txs -> bloco")
    nF += U_XoChk(U_XoBlocoDeTexto("1|" + Replicate("0", 64) + "|20261205000000|3|" + SHA256("") + "|7~x|y") == Nil, "tx ruim dentro do bloco -> Nil")

    // --- genese e esforco
    nF += U_XoChk(aG[4] == 12, "genese local com XOTVS_BITS")
    nF += U_XoChk(U_XoBlocoTexto(U_XoBlocoDeTexto(U_XoBlocoTexto(aG))) == U_XoBlocoTexto(aG), "ida e volta genese")
    nF += U_XoChk(U_XoEsforcoOk(PadR("000abc", 64, "0"), 12) .And. !U_XoEsforcoOk(PadR("00abc0", 64, "0"), 12), "esforco por zeros")

    // --- bloco 1 valido e erros de cabecalho
    bUtxo := {|cId, nI| Nil }
    aB := Bloco(1, aG, { aTx })
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "", "bloco 1 valido")
    nF += U_XoChk(U_XoBlocoTexto(U_XoBlocoDeTexto(U_XoBlocoTexto(aB))) == U_XoBlocoTexto(aB), "ida e volta bloco")
    aB[1] := 2
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "altura", "altura errada")
    aB := Bloco(1, aG, { aTx })
    aB[3] := "20000101000000"
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "timestamp", "timestamp anterior ao do pai")
    aB := Bloco(1, aG, { aTx })
    aB[4] := 4
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "dificuldade", "dificuldade diferente da rede")
    aB := Bloco(1, aG, { aTx })
    While U_XoEsforcoOk(U_XoBlocoHash(aB), 12)
        aB[6]++
    EndDo
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "esforco", "nonce errado")
    aB := Bloco(1, aG, { aTx })
    aB[5] := SHA256("x")
    aB[6] := U_XoMinera(aB, 0, 1000000)
    nF += U_XoChk(U_XoValidaBloco(aB, aG, bUtxo, 12) == "raiz", "raiz errada")

    // --- coinbase dentro do bloco
    aCb := U_XoCoinbase(1, cA)
    aCb[2][1][1] := 1
    nF += U_XoChk(U_XoValidaBloco(Bloco(1, aG, { aCb }), aG, bUtxo, 12) == "coinbase", "coinbase com valor errado")
    nF += U_XoChk(U_XoValidaBloco(Bloco(1, aG, { U_XoCoinbase(2, cA) }), aG, bUtxo, 12) == "coinbase", "coinbase com altura errada")
    nF += U_XoChk(U_XoValidaBloco(Bloco(1, aG, {}), aG, bUtxo, 12) == "coinbase", "bloco sem coinbase")

    // --- tx alice -> bob gastando a coinbase do bloco 1
    bUtxo := {|cId, nI| UtxoFixa(cId, nI, U_XoTxId(aTx), cA) }
    aTx2 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" } }, { { 1000000000, cB }, { 4000000000, cA } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx2, bUtxo) == "", "tx valida")
    nF += U_XoChk(U_XoValidaTx(U_XoTxDeTexto(U_XoTxTexto(aTx2)), bUtxo) == "", "tx valida apos ida e volta")
    nF += U_XoChk(U_XoValidaTx(aTx, bUtxo) == "coinbase", "coinbase solta nao e tx valida")
    nF += U_XoChk(U_XoValidaTx(U_XoAssina(aTx2, "bob"), bUtxo) == "endereco", "assinada pelo dono errado")
    nF += U_XoChk(U_XoValidaTx(aTx2, bUtxo) == "", "XoAssina nao altera a tx original")
    cT := StrTran(U_XoTxTexto(aTx2), "1000000000:", "1000000001:")
    nF += U_XoChk(U_XoValidaTx(U_XoTxDeTexto(cT), bUtxo) == "soma", "valor aumentado apos assinar")
    cT := StrTran(cT, "4000000000:", "3999999999:")
    nF += U_XoChk(U_XoValidaTx(U_XoTxDeTexto(cT), bUtxo) == "assinatura", "valor adulterado apos assinar")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" } }, { { 1000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx3, bUtxo) == "soma", "saidas menores que entradas")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" } }, {}, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx3, bUtxo) == "vazia", "sem saidas")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" } }, { { 0, cB }, { 5000000000, cA } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx3, bUtxo) == "valor", "saida com valor zero")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" }, { U_XoTxId(aTx), 0, "", "" } }, { { 10000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx3, bUtxo) == "duplo", "mesma utxo duas vezes")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 1, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaTx(aTx3, bUtxo) == "utxo", "utxo inexistente")

    // --- raiz cobre assinaturas (bloco nao maleavel)
    aTx3 := U_XoTxDeTexto(U_XoTxTexto(aTx2))
    aTx3[1][1][4] := "AAAA"
    nF += U_XoChk(U_XoTxId(aTx3) == U_XoTxId(aTx2) .And. U_XoRaizTx({ aTx, aTx3 }) != U_XoRaizTx({ aTx, aTx2 }), "raiz muda se so a assinatura muda")
    // --- timestamp nunca anterior ao do bloco anterior
    nF += U_XoChk(U_XoTimestamp({ 1, "", "99991231235959" }) == "99991231235959", "timestamp acompanha anterior no futuro")
    nF += U_XoChk(Abs(U_XoSegundos(U_XoTimestamp(aG)) - U_XoSegundos(U_XoAgoraUTC())) <= 1, "timestamp usa o relogio UTC quando o anterior e antigo")

    // --- txs dentro de bloco (bloco 2 sobre o bloco 1)
    aB := Bloco(1, aG, { aTx })
    nF += U_XoChk(U_XoValidaBloco(Bloco(2, aB, { U_XoCoinbase(2, cA), aTx2 }), aB, bUtxo, 12) == "", "bloco 2 com tx valido")
    nF += U_XoChk(U_XoValidaBloco(Bloco(2, aB, { U_XoCoinbase(2, cA), aTx2, U_XoCoinbase(2, cB) }), aB, bUtxo, 12) == "coinbase", "segunda coinbase no bloco")
    nF += U_XoChk(U_XoValidaBloco(Bloco(2, aB, { U_XoCoinbase(2, cA), U_XoTxDeTexto(cT) }), aB, bUtxo, 12) == "assinatura", "tx adulterada no bloco")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx), 0, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoValidaBloco(Bloco(2, aB, { U_XoCoinbase(2, cA), aTx2, aTx3 }), aB, bUtxo, 12) == "duplo", "gasto duplo entre txs do bloco")
    aTx3 := U_XoAssina({ { { U_XoTxId(aTx2), 0, "", "" } }, { { 1000000000, cA } }, 0 }, "bob")
    nF += U_XoChk(U_XoValidaBloco(Bloco(2, aB, { U_XoCoinbase(2, cA), aTx2, aTx3 }), aB, bUtxo, 12) == "utxo", "gastar saida criada no mesmo bloco")

    // --- tamanho do bloco e recompensa depois do halving
    aMuitas := { aTx }
    While Len(aMuitas) < 502
        aAdd(aMuitas, aTx2)
    EndDo
    nF += U_XoChk(U_XoValidaBloco(Bloco(1, aG, aMuitas), aG, bUtxo, 12) == "tamanho", "mais de 500 txs alem da coinbase")
    aFim := { 525599, Replicate("0", 64), "20261206000000", 12, SHA256(""), 0, {} }
    nF += U_XoChk(U_XoValidaBloco(Bloco(525600, aFim, { U_XoCoinbase(525600, cA) }), aFim, bUtxo, 12) == "", "coinbase de 25 XOTVS na altura 525600")
    aCb := U_XoCoinbase(525600, cA)
    aCb[2][1][1] := 5000000000
    nF += U_XoChk(U_XoValidaBloco(Bloco(525600, aFim, { aCb }), aFim, bUtxo, 12) == "coinbase", "coinbase de 50 depois do halving")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Monta e minera (12 bits) um bloco de altura nAlt sobre aAnt.
Static Function Bloco(nAlt, aAnt, aTxs)
    Local aB := { nAlt, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, "", 0, aTxs }
    aB[5] := U_XoRaizTx(aTxs)
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB

// Conjunto UTXO de teste com uma unica saida: (cTxid, 0) -> 50 XOTVS de cEnd.
Static Function UtxoFixa(cId, nI, cTxid, cEnd)
    If cId == cTxid .And. nI == 0
        Return { 5000000000, cEnd }
    EndIf
Return Nil
