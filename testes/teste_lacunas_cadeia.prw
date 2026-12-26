#include "afirma.prw"
#include "../cadeia.prw"

// Casos da cadeia que faltavam (203 estragos de proposito em 26/12/2026). Rede local: janela 5, alvo 60 s, 12 bits.
User Function TesteLacunasCadeia()
    Local nF := 0, nI := Nil
    Local cA := Replicate("a", 64), cB := Replicate("b", 64)
    Local a1 := Nil, a2 := Nil, b2 := Nil, b3 := Nil, aX := Nil
    // Janela de 4 intervalos de 60 s = 240 s: vira +1 bit ate 160 s, -1 bit desde 360 s.
    Local aJan := { { 160, 21 }, { 161, 20 }, { 359, 20 }, { 360, 19 }, { 80, 22 }, { 81, 21 }, { 719, 19 }, { 720, 18 } }
    U_XoBancoInicia()

    For nI := 1 To Len(aJan)
        nF += U_XoChk(Janela(nI, aJan[nI][1]) == aJan[nI][2], "janela de " + Num(aJan[nI][1]) + " s: " + Num(aJan[nI][2]) + " bits")
    Next
    nF += U_XoChk(Janela(20, 720, 5) == 4, "a dificuldade nao passa do minimo da rede")
    TCSqlExec("DELETE FROM blocos WHERE altura > 0")

    a1 := Sobre(U_XoGenese(), cA, "20261206000100")
    a2 := Sobre(a1, cA, "20261206000200")
    b2 := Sobre(a1, cB, "20261206000201")
    b3 := Sobre(b2, cB, "20261206000300")
    nF += U_XoChk(Aceita(a1) == "aceito" .And. Aceita(a2) == "aceito", "ramo A com 2 blocos")

    // Ramo lateral com cabecalho ruim: recusado pelo motivo certo e nem guardado.
    aX := Sobre(a1, cB, "20261206000059")
    nF += U_XoChk(Aceita(aX) == "timestamp" .And. !Guardado(aX), "lateral com horario anterior")
    aX := { 2, U_XoBlocoHash(a1), "20261206000202", 12, cA, 0, { U_XoCoinbase(2, cB) } }
    aX[B_NONCE] := U_XoMinera(aX, 0, 10000000)
    nF += U_XoChk(Aceita(aX) == "raiz" .And. !Guardado(aX), "lateral com raiz errada")
    aX := Sobre(a1, cB, "20261206000203", 11)
    nF += U_XoChk(Aceita(aX) == "dificuldade" .And. !Guardado(aX), "lateral com um bit a menos")

    // Final na altura 1: o ramo que nasce em cima dele ainda pode assumir; com final na 2, nao.
    Anota("final", "1")
    nF += U_XoChk(Aceita(b2) == "aceito" .And. Aceita(b3) == "aceito" .And. U_XoTopo()[2] == U_XoBlocoHash(b3), "troca de ramo logo acima do final")
    nF += U_XoChk(Len(U_XoUtxosDe(cA)) == 1 .And. Len(U_XoUtxosDe(cB)) == 2, "saldos do ramo novo")
    Anota("final", "2")
    a2 := Sobre(Sobre(a2, cA, "20261206000300"), cA, "20261206000400")
    nF += U_XoChk(Aceita(a2) == "orfao" .And. U_XoTopo()[2] == U_XoBlocoHash(b3), "bloco solto nao muda o topo")
    aX := U_XoBlocoDeTexto(TCSqlQuery("SELECT texto AS T FROM blocos WHERE altura = 2 AND hash <> '" + U_XoBlocoHash(b2) + "'")[1]["T"])
    aX := Sobre(aX, cA, "20261206000300")
    nF += U_XoChk(Aceita(aX) == "aceito" .And. Aceita(Sobre(aX, cA, "20261206000400")) == "finalizado" .And. U_XoTopo()[2] == U_XoBlocoHash(b3), "ramo mais pesado que passa por baixo do final: recusado")
    aX := Sobre(b3, cB, "20261206000400")
    nF += U_XoChk(U_XoAceitaBloco(Left(U_XoBlocoTexto(aX), At("~", U_XoBlocoTexto(aX))) + "lixo") == "formato" .And. !Guardado(aX), "cabecalho bom com corpo ruim")

    // Orfao: o minimo da rede (4 bits) vale um pedido do ramo; abaixo dele e lixo.
    nF += U_XoChk(Aceita(Solto(4)) == "orfao" .And. Aceita(Solto(3)) == "esforco", "orfao no minimo e abaixo dele")

    // So hash bem formado, e sem selo pendente, faz o final andar.
    TCSqlExec("INSERT INTO cadeia (altura, hash) VALUES (150, '" + cA + "')")
    U_XoFinaliza("' OR altura = 150 --")
    U_XoFinaliza(Nil)
    Anota("pendente", cB)
    U_XoFinaliza(cA)
    nF += U_XoChk(U_XoFinal() == 2, "final parado: hash malformado ou selo pendente")
    TCSqlExec("DELETE FROM config WHERE chave = 'pendente'")
    U_XoFinaliza(cA)
    nF += U_XoChk(U_XoFinal() == 50, "final anda com hash bom")
    TCSqlExec("DELETE FROM cadeia WHERE altura = 150")
    TCSqlExec("DELETE FROM config WHERE chave = 'final'")
    nF += Taxas(b3, cB)
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Fila e taxa, com a ativacao no bloco 10 e uma troca de ramo que passa por ela.
Static Function Taxas(aB, cB)
    Local nF := 0, nI := Nil, nL := 0
    Local cA := Nil, aM := {}, a8 := Nil, aTx := Nil, aLixo := Nil
    PQCKeyGen(XO_ALGORITMO, "alice")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    For nI := 4 To 7
        aB := Sobre(aB, cA, "2026120600" + "0" + Num(nI) + "00")
        aAdd(aM, aB)
        nF += U_XoChk(Aceita(aB) == "aceito", "altura " + Num(nI))
    Next
    nF += U_XoChk(Aceita(Sobre(aB, cA, "20261206000800")) == "aceito", "altura 8")
    aTx := Paga(aM[1], cB, 0)
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito" .And. Len(U_XoMempool(10)) == 1, "sem taxa, antes da ativacao")
    U_XoBancoInicia()
    nF += U_XoChk(Len(U_XoMempool(10)) == 1, "a fila continua depois de religar o no")
    nF += U_XoChk(U_XoAceitaTx(StrTran(U_XoTxTexto(aTx), "5000000000", "5x")) == "formato", "tx malformada")
    a8 := Sobre(aB, cB, "20261206000801")
    nF += U_XoChk(Aceita(a8) == "aceito" .And. Aceita(Sobre(a8, cB, "20261206000900")) == "aceito" .And. U_XoTopo()[1] == 9, "troca de ramo que chega a ativacao")
    nF += U_XoChk(Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM mempool")[1]["N"])) == 0, "a fila sem taxa sai tambem na troca de ramo")

    nL := Len(U_XoTxTexto(Paga(aM[1], cB, 500000)))
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(aM[1], cB, XO_TAXA_MIN * nL - 1))) == "taxa_baixa", "uma fatia abaixo do minimo")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(aM[1], cB, XO_TAXA_MIN * nL))) == "aceito", "o minimo exato")
    aTx := Paga(aM[2], cB, 3 * XO_TAXA_MIN * nL)
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito" .And. Len(U_XoMempool(10)) == 2 .And. U_XoTxId(U_XoMempool(1)[1]) == U_XoTxId(aTx) .And. Len(U_XoMempool(1)) == 1, "quem paga mais vai na frente")
    aLixo := U_XoAssina({ { { cB, 0, "", "" } }, { { 1000, cB } }, 0 }, "alice")
    TCSqlExec("INSERT INTO mempool (id, texto, prio) VALUES ('x', '" + U_XoTxTexto(aLixo) + "', 99999), ('y', 'lixo', 99998)")
    nF += U_XoChk(Len(U_XoMempool(10)) == 2, "tx invalida na fila nao vai para o bloco")

    Enche(99)
    nF += U_XoChk(U_XoTaxa() == XO_TAXA_MIN, "com lugar no bloco: taxa minima")
    Enche(100)
    nF += U_XoChk(U_XoTaxa() == 1002, "bloco cheio: uma fatia a mais que a ultima que cabe")
    Enche(XO_MAX_MEMPOOL)
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(aM[3], cB, 2 * XO_TAXA_MIN * nL))) == "cheia", "fila cheia: a de menor taxa fica fora")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(aM[3], cB, 1100 * nL))) == "aceito" .And. Len(TCSqlQuery("SELECT id FROM mempool WHERE id = 'z1'")) == 0 .And. ;
        Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM mempool")[1]["N"])) == XO_MAX_MEMPOOL, "fila cheia: a de maior taxa tira a menor")
Return nF

// Fila so com n linhas de prioridade 1001, 1002...
Static Function Enche(n)
    TCSqlExec("DELETE FROM mempool")
    TCSqlExec("WITH RECURSIVE s(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM s WHERE i < " + Num(n) + ") INSERT INTO mempool (id, texto, prio) SELECT 'z' || i, 'z', 1000 + i FROM s")
Return

Static Function Paga(aDe, cPara, nTaxa)
Return U_XoAssina({ { { U_XoTxId(aDe[B_TXS][1]), 0, "", "" } }, { { 5000000000 - nTaxa, cPara } }, 0 }, "alice")

// Grava 7 cabecalhos (alturas 8 a 14); os de dentro da janela (10 a 14) duram nSeg. Os vizinhos ficam longe,
// para um erro de um bloco na conta aparecer. Devolve os bits do bloco 15.
Static Function Janela(nSerie, nSeg, nBits)
    Local aTs := { 0, 5000, 10000, 10001, 10002, 10003, 10000 + nSeg }
    Local aB := Nil, cAnt := Replicate("0", 64), nI := Nil, nT := Nil
    If nBits == Nil
        nBits := 20
    EndIf
    For nI := 1 To 7
        nT := aTs[nI]
        aB := { 7 + nI, cAnt, "20261207" + StrZero(Int(nT / 3600), 2) + StrZero(Int(Mod(nT, 3600) / 60), 2) + StrZero(Mod(nT, 60), 2), nBits, SHA256(""), nSerie, {} }
        cAnt := U_XoBlocoHash(aB)
        GravaBloco(aB, cAnt, 0)
    Next
Return U_XoBitsPara(aB)

Static Function Sobre(aAnt, cQuem, cTs, nBits)
    Local aTxs := { U_XoCoinbase(aAnt[B_ALT] + 1, cQuem) }
    Local aB := { aAnt[B_ALT] + 1, U_XoBlocoHash(aAnt), cTs, 12, U_XoRaizTx(aTxs), 0, aTxs }
    If nBits != Nil
        aB[B_DIF] := nBits
    EndIf
    aB[B_NONCE] := U_XoMinera(aB, 0, 10000000)
Return aB

Static Function Solto(nBits)
    Local aB := { 9, Replicate("c", 64), "20261206000900", nBits, SHA256(""), 0, {} }
    aB[B_NONCE] := U_XoMinera(aB, 0, 10000000)
Return aB

Static Function Aceita(aB)
Return U_XoAceitaBloco(U_XoBlocoTexto(aB))

Static Function Guardado(aB)
Return Len(TCSqlQuery("SELECT 1 AS X FROM blocos WHERE hash = '" + U_XoBlocoHash(aB) + "'")) > 0
