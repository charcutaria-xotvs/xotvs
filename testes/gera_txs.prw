// Apoio do cenario de estresse: assina txs em massa com as saidas ja confirmadas de "alice".
// XOTVS_NO, XOTVS_SAIDA (arquivo), XOTVS_MODO: "abre" (uma tx que parte uma saida em 400) ou
// "gasta" (uma tx por saida; as 40 ultimas em par conflitante, destino bob ou carol).
#include "../carteira_comum.prw"

User Function GeraTxs()
    Local cNo := GetEnv("XOTVS_NO")
    Local cEu := U_XoEndereco(U_XoChavePub("alice"))
    Local cB := U_XoEndereco(U_XoChavePub("bob"))
    Local cC := U_XoEndereco(U_XoChavePub("carol"))
    Local cRede := U_XoCartStatus(cNo)["rede"]
    Local aU := U_XoCartUtxos(cNo, cEu)
    Local lAbre := GetEnv("XOTVS_MODO") == "abre"
    Local aSai := {}
    Local cT := ""
    Local nQ := 0
    Local nI := Nil
    If lAbre
        For nI := 1 To 400
            aAdd(aSai, { 12500000, cEu })
        Next
        cT := U_XoTxTexto(U_XoAssina({ { { aU[1][1], aU[1][2], "", "" } }, aSai, 0 }, "alice", cRede)) + Chr(10)
    Else
        For nI := 1 To Len(aU)
            If aU[nI][3] == 12500000
                nQ++
                cT += U_XoTxTexto(U_XoAssina({ { { aU[nI][1], aU[nI][2], "", "" } }, { { aU[nI][3], cB } }, 0 }, "alice", cRede)) + Chr(10)
                If nQ > 360
                    cT += U_XoTxTexto(U_XoAssina({ { { aU[nI][1], aU[nI][2], "", "" } }, { { aU[nI][3], cC } }, 0 }, "alice", cRede)) + Chr(10)
                EndIf
            EndIf
        Next
    EndIf
    MemoWrite(GetEnv("XOTVS_SAIDA"), cT)
Return
