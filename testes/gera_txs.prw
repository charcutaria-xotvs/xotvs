// Apoio do cenario de estresse: assina txs em massa com as saidas ja confirmadas de "alice".
// XOTVS_NO, XOTVS_SAIDA (arquivo), XOTVS_MODO: "abre" (uma tx que parte uma saida em 400) ou
// XOTVS_CONTRATO=1: as saidas partidas vao para uma condicao 2 de 2 (alice e carol).
// "gasta" (uma tx por saida; as 40 ultimas em par conflitante, destino bob ou carol).
#include "../carteira_comum.prw"

User Function GeraTxs()
    Local cNo := GetEnv("XOTVS_NO")
    Local cEu := U_XoEndereco(U_XoChavePub("alice"))
    Local cB := U_XoEndereco(U_XoChavePub("bob"))
    Local cC := U_XoEndereco(U_XoChavePub("carol"))
    Local oSt := U_XoCartStatus(cNo)
    Local cRede := oSt["rede"]
    Local nTaxa := U_XoCartTaxa(oSt) * 2 * (XO_TAM_ENT + 400)
    Local aU := U_XoCartUtxos(cNo, cEu)
    Local lAbre := GetEnv("XOTVS_MODO") == "abre"
    Local aSai := {}
    Local cT := ""
    Local cCond := ""
    Local cDe := cEu
    Local nQ := 0
    Local nI := Nil
    If GetEnv("XOTVS_CONTRATO") == "1"
        cCond := "C1=2=0=0=" + U_XoCondOrdem(cEu, cC)
        cDe := U_XoDono(cCond)
        ConOut("condicao=" + cDe)
        If !lAbre
            aU := U_XoCartUtxos(cNo, cDe)
        EndIf
    EndIf
    If lAbre
        For nI := 1 To 400
            aAdd(aSai, { 12400000, cDe })
        Next
        // Troco: o que sobra da recompensa menos a taxa desta tx (7 kB + 401 saidas).
        aAdd(aSai, { aU[1][3] - 400 * 12400000 - U_XoCartTaxa(oSt) * 45000, cEu })
        cT := U_XoTxTexto(U_XoAssina({ { { aU[1][1], aU[1][2], "", "" } }, aSai, 0 }, "alice", cRede)) + Chr(10)
    Else
        For nI := 1 To Len(aU)
            If aU[nI][3] == 12400000
                nQ++
                cT += Assinada({ { { aU[nI][1], aU[nI][2], "", "" } }, { { aU[nI][3] - nTaxa, cB } }, 0 }, cCond, cEu, cC, cRede) + Chr(10)
                If nQ > 360
                    cT += Assinada({ { { aU[nI][1], aU[nI][2], "", "" } }, { { aU[nI][3] - nTaxa, cC } }, 0 }, cCond, cEu, cC, cRede) + Chr(10)
                EndIf
            EndIf
        Next
    EndIf
    MemoWrite(GetEnv("XOTVS_SAIDA"), cT)
Return

User Function XoCondOrdem(cA, cB)
    If cA < cB
        Return cA + "=" + cB
    EndIf
Return cB + "=" + cA

Static Function Assinada(aTx, cCond, cA, cC, cRede)
    Local cId := U_XoTxId(aTx, cRede)
    Local cPa := ""
    Local cPc := ""
    If Empty(cCond)
        Return U_XoTxTexto(U_XoAssina(aTx, "alice", cRede))
    EndIf
    cId := U_XoCondMsg(cId, cCond, "1")
    cPa := U_XoChavePub("alice") + PQCSign("alice", cId)
    cPc := U_XoChavePub("carol") + PQCSign("carol", cId)
    aTx[TX_ENT][1][E_CHAVE] := cCond
    If cA < cC
        aTx[TX_ENT][1][E_ASS] := "1=0=" + cPa + cPc
    Else
        aTx[TX_ENT][1][E_ASS] := "1=0=" + cPc + cPa
    EndIf
Return U_XoTxTexto(aTx)
