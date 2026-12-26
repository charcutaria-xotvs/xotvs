#include "afirma.prw"
#include "../cadeia.prw"

// Troca de ramo atravessando o bloco de ativacao (altura 4), nos dois sentidos e em qualquer ordem de chegada.
// Rodado por cenario_fronteira.sh: XOTVS_CONDICOES=4, XOTVS_BITS=8, XOTVS_SELO = endereco de "selo".
User Function ProvaFronteira()
    Local nF := 0
    Local aG := U_XoGenese()
    Local cA := ""
    Local cCond := ""
    Local aA := {}
    Local aB := {}
    Local aC := {}
    Local aD := {}
    Local aTx := Nil
    Local aTodos := {}
    Local cUtxo := ""
    Local cTopo := ""
    Local nOk := 0
    Local nI := Nil
    PQCKeyGen(XO_ALGORITMO, "alice")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cCond := "C1=1=0=0=" + cA
    U_XoBancoInicia()
    // Comuns: 1 e 2. Ramo A: 3 (deposito no contrato), 4 (primeira taxa), 5 (gasto do contrato), 6.
    aAdd(aA, Sobre(aG, { U_XoCoinbase(1, cA) }))
    aAdd(aA, Sobre(aA[1], { U_XoCoinbase(2, cA) }))
    aTx := Paga(U_XoTxId(aA[1][7][1]), 5000000000, U_XoDono(cCond), 0, "")
    aAdd(aA, Sobre(aA[2], { U_XoCoinbase(3, cA), aTx }))
    aAdd(aA, Sobre(aA[3], { U_XoCoinbase(4, cA, 1000000), Paga(U_XoTxId(aA[2][7][1]), 5000000000, Replicate("b", 64), 1000000, "") }))
    aAdd(aA, Sobre(aA[4], { U_XoCoinbase(5, cA, 2000000), Paga(U_XoTxId(aTx), 5000000000, Replicate("c", 64), 2000000, cCond) }))
    aAdd(aA, Sobre(aA[5], { U_XoCoinbase(6, cA) }))
    aAdd(aA, Sobre(aA[6], { U_XoCoinbase(7, cA) }))
    // Ramo B, sobre o 2: outra historia para as mesmas moedas; mais longo no fim.
    aAdd(aB, Sobre(aA[2], { U_XoCoinbase(3, Replicate("d", 64)) }))
    aAdd(aB, Sobre(aB[1], { U_XoCoinbase(4, cA, 500000), Paga(U_XoTxId(aA[1][7][1]), 5000000000, Replicate("e", 64), 500000, "") }))
    For nI := 5 To 8
        aAdd(aB, Sobre(aB[Len(aB)], { U_XoCoinbase(nI, Replicate("d", 64)) }))
    Next
    // Ramo C: taxa um bloco antes da hora.
    aAdd(aC, Sobre(aA[2], { U_XoCoinbase(3, cA, 1000), Paga(U_XoTxId(aA[1][7][1]), 5000000000, cA, 1000, "") }))
    aAdd(aC, Sobre(aC[1], { U_XoCoinbase(4, cA) }))

    For nI := 1 To 3
        U_XoAceitaBloco(U_XoBlocoTexto(aA[nI]))
    Next
    U_XoAceitaBloco(U_XoBlocoTexto(aC[1]))
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aC[2])) == "soma" .And. Topo(aA[3]), "ramo que cobra taxa um bloco antes nao assume")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aB[1])) + U_XoAceitaBloco(U_XoBlocoTexto(aB[2])) == "aceitoaceito" .And. Topo(aB[2]) .And. Exato(), "A3 -> B4: sobe pela ativacao trocando de ramo")
    nF += U_XoChk(Aceita(aA, 4, 5) .And. Topo(aA[5]) .And. Exato(), "B4 -> A5: volta, com taxa e contrato gasto")
    nF += U_XoChk(Aceita(aB, 3, 4) .And. Topo(aB[4]) .And. Exato(), "A5 -> B6")
    nF += U_XoChk(Aceita(aA, 6, 7) .And. Topo(aA[7]) .And. Exato(), "B6 -> A7")
    nF += U_XoChk(Aceita(aB, 5, 6) .And. Topo(aB[6]) .And. Exato(), "A7 -> B8")
    cUtxo := Utxo()
    cTopo := U_XoTopo()[2]

    // Mesmos blocos em 60 ordens sorteadas; o que chega orfao e pedido de novo.
    aEval(aA, {|x| aAdd(aTodos, U_XoBlocoTexto(x)) })
    aEval(aB, {|x| aAdd(aTodos, U_XoBlocoTexto(x)) })
    aEval(aC, {|x| aAdd(aTodos, U_XoBlocoTexto(x)) })
    For nI := 1 To 60
        Zera()
        Embaralha(aTodos)
        Entrega(aTodos)
        If U_XoTopo()[2] == cTopo .And. Utxo() == cUtxo
            nOk++
        EndIf
    Next
    nF += U_XoChk(nOk == 60, "60 ordens de chegada: mesma ponta e mesmos saldos (" + cValToChar(nOk) + ")")

    // Descida: o selo leva a ponta da altura 7 para a 2, antes da ativacao, com taxa e contrato na fila.
    Zera()
    Aceita(aA, 1, 7)
    aTx := Paga(U_XoTxId(aA[7][7][1]), 5000000000, cA, 1000000, "")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito", "pagamento com taxa na fila")
    aAdd(aD, Sobre(aA[1], { U_XoCoinbase(2, Replicate("f", 64)) }))
    U_XoAceitaBloco(U_XoBlocoTexto(aD[1]))
    TCSqlExec("INSERT INTO config (chave, valor) VALUES ('final', '6')")
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(2, U_XoBlocoHash(aD[1]), "selo")) == "aceito" .And. Topo(aD[1]) .And. Exato(), "A7 -> D2: o selo desce pela ativacao, mesmo com o bloco 6 ja final neste no")
    For nI := 3 To 7
        aAdd(aD, DaFila(aD[Len(aD)], nI))
        nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aD[Len(aD)])) == "aceito" .And. Exato(), "bloco " + cValToChar(nI) + " feito da fila: aceito, " + cValToChar(Len(aD[Len(aD)][7]) - 1) + " pagamentos")
    Next
    nF += U_XoChk(Len(U_XoMempool(100)) == 0, "fila sem nada preso")
    If nF > 0
        UserException(cValToChar(nF) + " falhas")
    EndIf
    ConOut("PROVA FRONTEIRA PASSOU")
Return

Static Function Topo(aB)
Return U_XoTopo()[2] == U_XoBlocoHash(aB)

Static Function Aceita(aBs, nDe, nAte)
    Local nI := Nil
    For nI := nDe To nAte
        If U_XoAceitaBloco(U_XoBlocoTexto(aBs[nI])) != "aceito"
            Return .F.
        EndIf
    Next
Return .T.

// Soma igual ao emitido, e o mesmo UTXO de quem refaz tudo desde a genese.
Static Function Exato()
    Local cAntes := Utxo()
    U_XoReconstroi(U_XoTopo()[2], .T.)
Return cAntes == Utxo() .And. Val(cValToChar(TCSqlQuery("SELECT SUM(valor) AS N FROM utxo")[1]["N"])) == U_XoEmitido(U_XoTopo()[1])

Static Function Utxo()
Return TCSqlQuery("SELECT group_concat(txid || ':' || indice || ':' || valor || ':' || endereco || ':' || altura, ';') AS T FROM (SELECT * FROM utxo ORDER BY txid, indice)")[1]["T"]

Static Function Zera()
    aEval({ "blocos", "cadeia", "utxo", "desfaz", "mempool", "mem_gastos", "config" }, {|t| TCSqlExec("DELETE FROM " + t) })
    U_XoBancoInicia()
Return

Static Function Embaralha(aT)
    Local nI := Nil
    Local nJ := 0
    Local cT := ""
    For nI := Len(aT) To 2 Step -1
        nJ := Randomize(1, nI + 1)
        cT := aT[nI]
        aT[nI] := aT[nJ]
        aT[nJ] := cT
    Next
Return

Static Function Entrega(aT)
    Local lMudou := .T.
    Local nI := Nil
    While lMudou
        lMudou := .F.
        For nI := 1 To Len(aT)
            If U_XoAceitaBloco(aT[nI]) == "aceito"
                lMudou := .T.
            EndIf
        Next
    EndDo
Return

Static Function Paga(cTxid, nTem, cPara, nTaxa, cCond)
    Local aTx := U_XoAssina({ { { cTxid, 0, "", "" } }, { { nTem - nTaxa, cPara } }, 0 }, "alice")
    If !Empty(cCond)
        aTx[1][1][4] := "1=0=" + aTx[1][1][3] + PQCSign("alice", U_XoCondMsg(U_XoTxId(aTx), cCond, "1"))
        aTx[1][1][3] := cCond
    EndIf
Return aTx

Static Function DaFila(aAnt, nAlt)
    Local aTaxas := {}
    Local aTxs := U_XoMempool(100, aTaxas)
    Local aB := {}
    Local nSoma := 0
    aEval(aTaxas, {|n| nSoma += n })
    aAdd(aB, U_XoCoinbase(nAlt, Replicate("f", 64), nSoma))
    aEval(aTxs, {|t| aAdd(aB, t) })
Return Sobre(aAnt, aB)

Static Function Sobre(aAnt, aTxs)
    Local nBits := U_XoRede()[4]
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), nBits, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB
