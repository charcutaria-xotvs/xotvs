#include "afirma.prw"
#include "../nucleo.prw"

// Casos que faltavam: em 26/12/2026 estragamos as regras de proposito em 456 pontos e estes passavam sem ninguem notar.
// Condicoes e taxa valem a partir da altura 10 (rodar.sh). Dificuldade 4 para minerar na hora.
User Function TesteLacunas()
    Local nF := 0, nI := Nil, nK := Nil
    Local cPubA := "", cPubB := "", cA := "", cB := "", cId := "", cAssA := "", cAssB := "", cRes := ""
    Local cH := Replicate("a", 64), cX := Replicate("c", 64)
    Local aTx := Nil, aB := Nil, aTxs := {}, aRuins := {}, aCampos := Nil
    Local aAnt := { 9, cH, "20261226000000", 4, cH, 0, {} }
    Local bUtxo := Nil
    PQCKeyGen(XO_ALGORITMO, "ana")
    PQCKeyGen(XO_ALGORITMO, "bia")
    cPubA := U_XoChavePub("ana")
    cPubB := U_XoChavePub("bia")
    cA := U_XoEndereco(cPubA)
    cB := U_XoEndereco(cPubB)
    // indices 0 e 1 sao de ana, os outros de bia
    bUtxo := {|t, i| { 1000, Dono(i, cA, cB) } }

    // --- toda entrada precisa da propria assinatura, na ordem que for
    aTx := { { { cH, 0, cPubA, "" }, { cH, 1, cPubA, "" }, { cH, 2, cPubB, "" } }, { { 3000, cX } }, 0 }
    cId := U_XoTxId(aTx)
    cAssA := PQCSign("ana", cId)
    cAssB := PQCSign("bia", cId)
    nF += U_XoChk(Com(aTx, bUtxo, cAssA, cAssA, cAssB) == "", "tres entradas de dois donos, todas assinadas")
    nF += U_XoChk(Com(aTx, bUtxo, cAssA, cAssA, "x") == "assinatura", "ultima entrada sem assinatura")
    nF += U_XoChk(Com(aTx, bUtxo, cAssA, "x", cAssB) == "assinatura", "entrada do meio sem assinatura, mesma chave da anterior")
    nF += U_XoChk(Com(aTx, bUtxo, "x", cAssA, cAssB) == "assinatura", "primeira entrada sem assinatura")
    nF += U_XoChk(Com(aTx, bUtxo, cAssA, cAssA, cAssA) == "assinatura", "assinatura da entrada anterior, de outra chave")
    nF += U_XoChk(Com(aTx, bUtxo, "x", "x", cAssB) == "assinatura", "assinatura ruim repetida")
    // Assinatura boa de outra entrada nao serve, esteja ela onde estiver: A B A, A A B e A B B com os donos trocados.
    nF += U_XoChk(Donos(cH, cX, cPubA, cPubB, cPubB, "ABB") == "", "donos ana, bia, bia")
    nF += U_XoChk(Donos(cH, cX, cPubA, cPubB, cPubB, "ABA") == "assinatura", "terceira de bia com a assinatura de ana, da primeira")
    nF += U_XoChk(Donos(cH, cX, cPubA, cPubB, cPubB, "AAB") == "assinatura", "segunda de bia com a assinatura de ana, da primeira")
    nF += U_XoChk(Donos(cH, cX, cPubA, cPubB, cPubA, "ABB") == "assinatura", "terceira de ana com a assinatura de bia, da segunda")

    // --- recompensa: uma saida so, com o valor exato e as taxas do bloco
    aTx := U_XoAssina({ { { cH, 0, "", "" } }, { { 900, cX } }, 0 }, "ana")
    nF += U_XoChk(Bloco(aAnt, { U_XoCoinbase(10, cA, 100), aTx }, bUtxo) == "", "recompensa mais a taxa do bloco")
    nF += U_XoChk(Bloco(aAnt, { U_XoCoinbase(10, cA), aTx }, bUtxo) == "coinbase", "recompensa sem a taxa")
    nF += U_XoChk(Bloco(aAnt, { U_XoCoinbase(10, cA, 101), aTx }, bUtxo) == "coinbase", "uma fatia a mais")
    nF += U_XoChk(Bloco(aAnt, { { {}, { { U_XoRecompensa(10), cA }, { 5, cA } }, 10 } }, bUtxo) == "coinbase", "recompensa com segunda saida")
    nF += U_XoChk(Bloco(aAnt, { { { { cH, 0, "", "" } }, { { U_XoRecompensa(10), cA } }, 10 } }, bUtxo) == "coinbase", "recompensa com entrada")
    nF += U_XoChk(Bloco(aAnt, { U_XoCoinbase(11, cA) }, bUtxo) == "coinbase", "recompensa de outra altura")
    nF += U_XoChk(Bloco(aAnt, { U_XoCoinbase(10, cA), U_XoCoinbase(10, cB) }, bUtxo) == "coinbase", "duas recompensas")

    // --- 500 transacoes alem da recompensa, nem uma a mais
    For nI := 1 To 501
        aAdd(aTxs, { {}, { { nI, cX } }, 10 })
    Next
    aB := Monta(aAnt, aTxs)
    nF += U_XoChk(U_XoValidaCabeca(aB, aAnt, 4) == "", "bloco com 501 (recompensa e 500)")
    aAdd(aTxs, { {}, { { 502, cX } }, 10 })
    aB := Monta(aAnt, aTxs)
    nF += U_XoChk(U_XoValidaCabeca(aB, aAnt, 4) == "tamanho", "bloco com 502")

    // --- cabecalho: cada campo estragado sozinho
    nF += U_XoChk(U_XoBlocoDeTexto("10|" + cH + "|20261226000000|4|" + cH + "|7") != Nil, "cabecalho bom")
    aRuins := { { 1, "x" }, { 1, "" }, { 2, "x" }, { 2, Upper(cH) }, { 3, "2026122600000x" }, { 3, "2026122600000" }, { 3, "202612260000000" }, { 4, "x" }, { 4, "-4" }, { 5, "x" }, { 6, "x" }, { 6, "" }, { 6, "7|8" }, { 1, "1|1" } }
    For nI := 1 To Len(aRuins)
        aCampos := { "10", cH, "20261226000000", "4", cH, "7" }
        aCampos[aRuins[nI][1]] := aRuins[nI][2]
        cRes := aCampos[1]
        For nK := 2 To 6
            cRes += "|" + aCampos[nK]
        Next
        nF += U_XoChk(U_XoBlocoDeTexto(cRes) == Nil, "cabecalho com o campo " + Num(aRuins[nI][1]) + " estragado: '" + Left(aRuins[nI][2], 16) + "'")
    Next
    nF += U_XoChk(U_XoBlocoDeTexto("10|" + cH + "|20261226000000|4|" + cH) == Nil .And. U_XoBlocoDeTexto("") == Nil, "cabecalho com campo a menos ou vazio")

    // --- prova de condicao malformada: cada defeito sozinho
    cRes := "C1=1=0=0=" + cA
    nF += U_XoChk(U_XoCondErro(cRes, "1=0=" + cPubA + PQCSign("ana", U_XoCondMsg(cId, cRes, "1")), cId, 10) == "", "prova boa")
    aRuins := { "01=0=", "10=0=", "0=0=", "2=0=", "9=0=", "x=0=", ":=0=", "=0=", "1" }
    For nI := 1 To Len(aRuins)
        nF += U_XoChk(U_XoCondErro(cRes, aRuins[nI] + cPubA + PQCSign("ana", U_XoCondMsg(cId, cRes, "1")), cId, 10) == "condicao", "prova que comeca com '" + aRuins[nI] + "'")
    Next
    nF += U_XoChk(U_XoCondErro("C1=x", "1=0=" + cPubA + PQCSign("ana", U_XoCondMsg(cId, cRes, "1")), cId, 10) == "condicao", "condicao ilegivel com prova boa")
    nF += U_XoChk(U_XoCondLe("C1=x=0=0=" + cA) == Nil .And. U_XoCondLe("C1=1x=0=0=" + cA) == Nil .And. U_XoCondLe("C1=1=x=0=" + cA) == Nil, "quantidade ou altura que nao e numero")
    nF += U_XoChk(!EhNum(":") .And. !EhNum("/") .And. !EhNum("1:"), "vizinhos dos digitos na tabela de caracteres")
    nF += U_XoChk(!U_XoEsforcoOk(Replicate("F", 64), 1) .And. !U_XoEsforcoOk("", 3) .And. !U_XoEsforcoOk(Replicate("0", 63), 4) .And. U_XoEsforcoOk(Replicate("7", 64), 1) .And. !U_XoEsforcoOk(Replicate("8", 64), 1), "esforco so de hash bem formado")
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

Static Function Dono(nIdx, cA, cB)
    If nIdx < 2
        Return cA
    EndIf
Return cB

Static Function Com(aTx, bUtxo, c1, c2, c3)
    aTx[TX_ENT][1][E_ASS] := c1
    aTx[TX_ENT][2][E_ASS] := c2
    aTx[TX_ENT][3][E_ASS] := c3
Return U_XoValidaTx(aTx, bUtxo, 10)

// Tres entradas das chaves dadas; cQuais diz de quem e cada assinatura (A = ana, B = bia).
Static Function Donos(cH, cX, c1, c2, c3, cQuais)
    Local aK := { c1, c2, c3 }
    Local aTx := { { { cH, 0, c1, "" }, { cH, 1, c2, "" }, { cH, 2, c3, "" } }, { { 3000, cX } }, 0 }
    Local cId := U_XoTxId(aTx)
    Local nI := Nil
    For nI := 1 To 3
        If SubStr(cQuais, nI, 1) == "A"
            aTx[TX_ENT][nI][E_ASS] := PQCSign("ana", cId)
        Else
            aTx[TX_ENT][nI][E_ASS] := PQCSign("bia", cId)
        EndIf
    Next
Return U_XoValidaTx(aTx, {|t, i| { 1000, U_XoEndereco(aK[i + 1]) } }, 10)

Static Function Monta(aAnt, aTxs)
    Local aB := { 10, U_XoBlocoHash(aAnt), "20261226000100", 4, U_XoRaizTx(aTxs), 0, aTxs }
    aB[B_NONCE] := U_XoMinera(aB, 0, 5000)
Return aB

Static Function Bloco(aAnt, aTxs, bUtxo)
Return U_XoValidaBloco(Monta(aAnt, aTxs), aAnt, bUtxo, 4)
