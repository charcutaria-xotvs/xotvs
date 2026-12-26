#include "afirma.prw"
#include "../nucleo.prw"

// Entradas malformadas: parte de uma tx valida (2 de 3) e estraga o texto ao acaso, com semente fixa.
// Nada pode derrubar o programa, e so passa o que ainda for a mesma tx (mesmo id). XOTVS_SEMENTE muda a serie.
User Function TesteFuzz()
    Local aK := {}
    Local aTx := { { { Replicate("a", 64), 0, "", "" } }, { { 100, Replicate("c", 64) } }, 0 }
    Local cPecas := "=/:;|0123456789abcdefC1+Z"
    Local cCond := ""
    Local cBom := ""
    Local cT := ""
    Local cId := ""
    Local cRes := ""
    Local aLida := Nil
    Local nX := Val(GetEnv("XOTVS_SEMENTE")) + 1
    Local nIni := 0
    Local nPos := 0
    Local nOp := 0
    Local nPassou := 0
    Local nFurou := 0
    Local nLidas := 0
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To 3
        PQCKeyGen(XO_ALGORITMO, "k" + Str(nI, 1))
        aAdd(aK, { U_XoEndereco(U_XoChavePub("k" + Str(nI, 1))), "k" + Str(nI, 1) })
    Next
    aK := aSort(aK, , , {|x, y| x[1] < y[1] })
    cCond := "C1=2=0=0=" + aK[1][1] + "=" + aK[2][1] + "=" + aK[3][1] + "/1=50=" + SHA256("x") + "=" + aK[3][1]
    cId := U_XoTxId(aTx)
    aTx[TX_ENT][1][E_CHAVE] := cCond
    aTx[TX_ENT][1][E_ASS] := "1=0=" + U_XoChavePub(aK[1][2]) + PQCSign(aK[1][2], U_XoCondMsg(cId, cCond, "1")) + U_XoChavePub(aK[3][2]) + PQCSign(aK[3][2], U_XoCondMsg(cId, cCond, "1"))
    cBom := U_XoTxTexto(aTx)
    If !Empty(U_XoValidaTx(U_XoTxDeTexto(cBom), {|t, i| { 100, U_XoDono(cCond) } }, 10))
        UserException("a tx de partida devia valer")
    EndIf
    nIni := At("C1=", cBom)
    For nI := 1 To 3000
        cT := cBom
        For nJ := 1 To 1 + Mod(nI, 3)
            nX := Mod(nX * 48271, 2147483647)
            nOp := Mod(nX, 5)
            nX := Mod(nX * 48271, 2147483647)
            // Metade dos golpes na condicao e no comeco da prova, onde esta a estrutura.
            If Mod(nX, 2) == 0
                nPos := nIni + Mod(Int(nX / 2), Len(cCond) + 12)
            Else
                nPos := 1 + Mod(Int(nX / 2), Len(cT))
            EndIf
            nX := Mod(nX * 48271, 2147483647)
            If nOp == 0
                cT := Left(cT, nPos - 1) + SubStr(cPecas, 1 + Mod(nX, Len(cPecas)), 1) + SubStr(cT, nPos + 1)
            ElseIf nOp == 1
                cT := Left(cT, nPos - 1) + SubStr(cT, nPos + 1 + Mod(nX, 70))
            ElseIf nOp == 2
                cT := Left(cT, nPos) + SubStr(cPecas, 1 + Mod(nX, Len(cPecas)), 1) + SubStr(cT, nPos + 1)
            ElseIf nOp == 3
                cT := Left(cT, nPos) + SubStr(cT, Max(1, nPos - Mod(nX, 70)))
            Else
                cT := Left(cT, nPos)
            EndIf
        Next
        aLida := U_XoTxDeTexto(cT)
        If aLida != Nil .And. U_XoCharsetOk(cT)
            nLidas++
            cRes := U_XoValidaTx(aLida, {|t, i| { 100, U_XoDono(cCond) } }, 10)
            If Empty(cRes)
                nPassou++
                If !(U_XoTxId(aLida) == cId)
                    nFurou++
                EndIf
            EndIf
            // Tambem direto na prova, sem o hash da condicao barrar antes.
            If Len(aLida[TX_ENT]) > 0
                U_XoCondErro(aLida[TX_ENT][1][E_CHAVE], aLida[TX_ENT][1][E_ASS], cId, 60)
            EndIf
        EndIf
    Next
    ConOut("3000 textos estragados, " + cValToChar(nLidas) + " ainda legiveis, " + cValToChar(nPassou) + " ainda validos (mesma tx)")
    If U_XoChk(nFurou == 0 .And. nLidas > 500, "nenhuma tx alterada passou; nada derrubou o programa") > 0
        UserException("falha")
    EndIf
Return
