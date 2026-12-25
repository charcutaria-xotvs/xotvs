#include "afirma.prw"
#include "../carteira_comum.prw"

// Testes da carteira que nao precisam de no.
User Function TesteCarteira()
    Local nF := 0
    Local aU := {}
    Local aP := Nil
    Local nI := Nil
    // 400 saidas de 1 fatia (tokens recebidos) antes da grande: gastar todas passaria de 2 MB.
    For nI := 1 To 400
        aAdd(aU, { Replicate("a", 64), nI, 1, 1 })
    Next
    aAdd(aU, { Replicate("b", 64), 0, 5000, 1 })
    aP := U_XoPagamento(U_XoCartMaiores(aU), {}, Replicate("c", 64), 4000, Replicate("d", 64))
    nF += U_XoChk(Len(aP[1]) == 1 .And. aP[1][1][1] == Replicate("b", 64), "paga com as maiores saidas primeiro")
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return
