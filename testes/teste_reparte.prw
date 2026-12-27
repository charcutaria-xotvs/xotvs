#include "afirma.prw"
#include "../carteira_comum.prw"

// Divisao de um pagamento em varias txs: 900 sorteios. Cada destino recebe o exato, nenhuma moeda e
// usada duas vezes, entradas = saidas + taxa, e cada tx respeita tamanho e teto de taxa.
User Function TesteReparte()
    Local nF := 0
    Local nK := Nil
    Local nMais := 0
    Local nNil := 0
    Local cR := ""
    Local aU := {}
    Local aP := Nil
    For nK := 1 To 900
        cR := Sorteio(nK)
        If cR == "nil"
            nNil++
        ElseIf cR == "varias"
            nMais++
        ElseIf cR != "uma"
            nF += U_XoChk(.F., "sorteio " + cValToChar(nK) + ": " + cR)
        EndIf
    Next
    nF += U_XoChk(nMais > 30 .And. nNil > 10, "900 sorteios coerentes (" + cValToChar(nMais) + " divididos, " + cValToChar(nNil) + " sem saldo)")
    For nK := 1 To 14700
        aAdd(aU, { "t" + cValToChar(nK), 0, 5000000000, 1 })
    Next
    aP := U_XoCartReparte(aU, { { 3447000000000, "d" } }, 0, "troco")
    nF += U_XoChk(Len(aP) == 6 .And. Len(aP[1][1]) == 137 .And. aP[1][4] == 685000000000 .And. aP[6][4] == 22000000000, "34470 em moedas de 50: 5 de 6850 e 1 de 220")
    nF += U_XoChk(aP[6][2][2][1] == 3000000000 .And. aP[6][2][2][2] == "troco", "troco so na ultima")
    aP := U_XoCartReparte(aU, { { 73500000000000, "d" } }, 0, "troco")
    nF += U_XoChk(Len(aP) == 108 .And. Len(aP[108][2]) == 1, "saldo inteiro, sem troco")
    nF += U_XoChk(U_XoCartReparte(aU, { { 73500000000001, "d" } }, 0, "troco") == Nil, "uma fatia alem do saldo")
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

Static Function Sorteio(nK)
    Local aU := {}
    Local aFixas := {}
    Local aRec := {}
    Local oVistas := JsonObject():New()
    Local aP := Nil
    Local nTaxa := { 0, 0, 1, 100, 137, 900 }[Randomize(1, 7)]
    Local nTem := 0
    Local nQuer := 0
    Local nEnt := 0
    Local nSai := 0
    Local nLixo := 0
    Local nI := Nil
    Local nJ := Nil
    Local nA := Nil
    Local nMoedas := Randomize(1, 600)
    Local nDest := Randomize(1, 9)
    For nI := 1 To nMoedas
        nA := { 1, 5000, 725001, 100000000, 5000000000 }[Randomize(1, 6)] * Randomize(1, 4)
        aAdd(aU, { "t" + cValToChar(nI), Randomize(0, 3), nA, 1 })
        nTem += Max(0, nA - nTaxa * 7250)
    Next
    For nI := 1 To nDest
        nA := Max(1, Int(nTem * Randomize(1, 300) / 1000))
        aAdd(aFixas, { nA, "d" + cValToChar(nI) })
        aAdd(aRec, 0)
        nQuer += nA
    Next
    aP := U_XoCartReparte(U_XoCartMaiores(aU), aFixas, nTaxa, "troco")
    If aP == Nil
        // So pode faltar se o que ha nao cobre o pedido mais a taxa das saidas de todas as txs.
        nLixo := nTaxa * 82 * (Len(aFixas) + 2) * (Int(Len(aU) / 15) + 2)
        If nTem >= nQuer + nLixo
            Return "recusou com saldo"
        EndIf
        Return "nil"
    EndIf
    For nI := 1 To Len(aP)
        nEnt := 0
        nSai := 0
        For nJ := 1 To Len(aP[nI][1])
            nA := aScan(aU, {|x| x[1] == aP[nI][1][nJ][1] })
            If oVistas:HasProperty(aU[nA][1])
                Return "moeda usada duas vezes"
            EndIf
            oVistas[aU[nA][1]] := 1
            nEnt += aU[nA][3]
        Next
        For nJ := 1 To Len(aP[nI][2])
            nSai += aP[nI][2][nJ][1]
            If aP[nI][2][nJ][1] <= 0
                Return "saida sem valor"
            EndIf
            If aP[nI][2][nJ][2] != "troco"
                nA := Val(SubStr(aP[nI][2][nJ][2], 2))
                aRec[nA] += aP[nI][2][nJ][1]
            ElseIf nI < Len(aP)
                Return "troco antes da ultima"
            EndIf
        Next
        If nEnt != nSai + aP[nI][3]
            Return "entradas != saidas + taxa"
        EndIf
        If aP[nI][3] > 100000000
            Return "taxa acima do teto"
        EndIf
        If Len(aP[nI][1]) * 7250 + Len(aP[nI][2]) * 82 > 1000000
            Return "grande demais"
        EndIf
    Next
    For nI := 1 To Len(aFixas)
        If aRec[nI] != aFixas[nI][1]
            Return "destino recebeu valor errado"
        EndIf
    Next
    If Len(aP) > 1
        Return "varias"
    EndIf
Return "uma"
