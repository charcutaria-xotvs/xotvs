#include "afirma.prw"
#include "../tokens.prw"

// Testes do indexador de tokens: saldos, ordem no bloco, reorganizacao e reindexacao.
User Function TesteTokens()
    Local nF := 0
    Local cA := ""
    Local cB := ""
    Local cC := ""
    Local cTk := ""
    Local cMax := ""
    Local cE := ""
    Local cAntes := ""
    Local aG := U_XoGenese()
    Local aEm := Nil
    Local aMax := Nil
    Local aInfo := Nil
    Local a1 := Nil
    Local a2 := Nil
    Local a3 := Nil
    Local a4 := Nil
    Local nI := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    PQCKeyGen("ML-DSA-65+Ed25519", "bob")
    PQCKeyGen("ML-DSA-65+Ed25519", "carol")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cB := U_XoEndereco(U_XoChavePub("bob"))
    cC := U_XoEndereco(U_XoChavePub("carol"))

    // --- emissao, transferencia, queima e comandos sem efeito
    U_XoBancoInicia()
    U_XoTokInicia()
    U_XoTokInicia()
    nF += U_XoChk(U_XoTokAltura() == -1, "nada indexado no inicio")
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aEm := U_XoAssina({ { { U_XoTxId(a1[7][1]), 0, "", "" } }, { { 1, U_XoTokDado("01", 1000, U_XoTokRef("PRESUNTO", 2)) }, ;
        { 1, cA }, { 10, cB }, { 10, cA }, { 10, cA }, { 10, cA }, { 10, cC }, { 10, cA }, { 5000000000 - 62, cA } }, 0 }, "alice")
    cE := U_XoTxId(aEm)
    cTk := U_XoTokId(cE)
    a2 := Poe(a1, { U_XoCoinbase(2, cB), aEm })
    nF += U_XoChk(U_XoTokIndexa(50) == 3 .And. U_XoTokAltura() == 2, "indexa genese e 2 blocos")
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 1000, "emissao credita o destinatario")
    aInfo := U_XoTokInfo(cTk)
    nF += U_XoChk(aInfo != Nil .And. aInfo[1] == cTk .And. aInfo[2] == "PRESUNTO" .And. aInfo[3] == 2 .And. aInfo[4] == 1000 .And. ;
        aInfo[5] == 0 .And. aInfo[6] == cA .And. aInfo[7] == 2 .And. aInfo[8] == cE, "dados do token")

    aMax := Tok("alice", cE, 7, "01", 999999999999999, U_XoTokRef("MAXIMO", 0), cA)
    cMax := U_XoTokId(U_XoTxId(aMax))
    a3 := Poe(a2, { U_XoCoinbase(3, cB), Tok("alice", cE, 3, "02", 300, cTk, cB), aMax })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 700 .And. U_XoTokSaldo(cTk, cB) == 300, "transferencia de 300")
    nF += U_XoChk(U_XoTokSaldo(cMax, cA) == 999999999999999 .And. U_XoTokInfo(cMax)[4] == 999999999999999, "quantidade maxima exata")

    a4 := Poe(a3, { U_XoCoinbase(4, cB), Tok("alice", cE, 4, "02", 600, cTk, cC), Tok("alice", cE, 5, "02", 600, cTk, cB), ;
        Tok("bob", cE, 2, "03", 100, cTk, ""), Tok("carol", cE, 6, "02", 1, cMax, cA), ;
        Tok("alice", cE, 8, "02", 1, Replicate("ab", 18), cB, 5000000000 - 62) })
    nF += U_XoChk(U_XoTokIndexa(50) == 1 .And. U_XoTopo()[1] == 4, "bloco 4 aceito e indexado")
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 100 .And. U_XoTokSaldo(cTk, cC) == 600, "duas de 600 no bloco: so a primeira vale")
    nF += U_XoChk(U_XoTokSaldo(cTk, cB) == 200 .And. U_XoTokInfo(cTk)[5] == 100 .And. U_XoTokInfo(cTk)[4] == 1000, "queima de 100")
    nF += U_XoChk(U_XoTokSaldo(cMax, cC) == 0 .And. U_XoTokSaldo(cMax, cA) == 999999999999999, "quem nao tem saldo nao transfere")
    nF += U_XoChk(U_XoTokInfo(Replicate("ab", 18)) == Nil .And. U_XoTokSaldo(Replicate("ab", 18), cB) == 0, "id inexistente sem efeito")
    nF += U_XoChk(Len(U_XoTokSaldosDe(cA)) == 2 .And. Len(U_XoTokSaldosDe(cC)) == 1 .And. U_XoTokSaldosDe(cC)[1][1] == cTk .And. ;
        U_XoTokSaldosDe(cC)[1][2] == "PRESUNTO" .And. U_XoTokSaldosDe(cC)[1][3] == 2 .And. U_XoTokSaldosDe(cC)[1][4] == 600, "saldos por endereco")
    TCSqlExec("INSERT INTO tokens (id, simbolo) VALUES ('" + Replicate("cd", 18) + "', 'PRESUNTO')")
    TCSqlExec("INSERT INTO tok_mov (altura, pos, token, de, para, quantidade, saldo_para) VALUES (4, 99, '" + Replicate("cd", 18) + "', '', '" + cC + "', 5, 5)")
    nF += U_XoChk(!Acha(U_XoTokSaldosDe(cC), cTk) .And. Acha(U_XoTokSaldosDe(cC), Replicate("cd", 18)), "simbolo repetido marca so o token mais novo")
    TCSqlExec("DELETE FROM tokens WHERE id = '" + Replicate("cd", 18) + "'")
    TCSqlExec("DELETE FROM tok_mov WHERE token = '" + Replicate("cd", 18) + "'")
    nF += U_XoChk(U_XoTokIndexa(50) == 0, "sem bloco novo: nada a fazer")
    nF += U_XoChk(U_XoTokSaldo("x' OR '1'='1", cA) == 0 .And. U_XoTokSaldo(cTk, "x' OR '1'='1") == 0 .And. ;
        U_XoTokInfo("x' OR '1'='1") == Nil .And. Len(U_XoTokSaldosDe("x' OR '1'='1")) == 0, "texto hostil nao chega ao SQL")

    // --- indexador ligado depois, um bloco por vez: mesmo estado
    cAntes := Estado()
    ZeraTok()
    While U_XoTokIndexa(1) == 1
    EndDo
    nF += U_XoChk(U_XoTokAltura() == 4 .And. Estado() == cAntes, "reindexar do zero da o mesmo estado")

    // --- reorganizacao: o token emitido no ramo perdedor some
    Zera()
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aEm := Tok("alice", U_XoTxId(a1[7][1]), 0, "01", 1000, U_XoTokRef("PRESUNTO", 2), cA, 5000000000)
    cTk := U_XoTokId(U_XoTxId(aEm))
    Poe(a1, { U_XoCoinbase(2, cA), aEm })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 1000, "ramo A: token existe")
    a1 := Poe(aG, { U_XoCoinbase(1, cB) })
    a2 := Poe(a1, { U_XoCoinbase(2, cB) })
    a3 := Poe(a2, { U_XoCoinbase(3, cB) })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a3) .And. U_XoTokIndexa(50) == 3, "ramo B vence e e indexado desde a altura 1")
    nF += U_XoChk(U_XoTokInfo(cTk) == Nil .And. U_XoTokSaldo(cTk, cA) == 0 .And. U_XoTokAltura() == 3, "token do ramo perdedor sumiu")

    // --- reorganizacao: a emissao volta para a mempool e entra em outra altura
    Zera()
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aEm := Tok("alice", U_XoTxId(a1[7][1]), 0, "01", 1000, U_XoTokRef("PRESUNTO", 2), cA, 5000000000)
    cTk := U_XoTokId(U_XoTxId(aEm))
    Poe(a1, { U_XoCoinbase(2, cA), aEm })
    U_XoTokIndexa(50)
    a2 := Poe(a1, { U_XoCoinbase(2, cB) })
    a3 := Poe(a2, { U_XoCoinbase(3, cB) })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokInfo(cTk) == Nil .And. Len(U_XoMempool(100)) == 1, "emissao desfeita, tx de volta na mempool")
    Poe(a3, { U_XoCoinbase(4, cB), U_XoMempool(100)[1] })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokInfo(cTk) != Nil .And. U_XoTokInfo(cTk)[7] == 4 .And. U_XoTokSaldo(cTk, cA) == 1000, "emissao vale uma vez, na altura nova")

    // --- historico longo: 9300 entradas do maximo passam de 2^63 se alguem somar tudo
    Zera()
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aEm := Tok("alice", U_XoTxId(a1[7][1]), 0, "01", 999999999999999, U_XoTokRef("MAXIMO", 0), cA, 5000000000)
    cE := U_XoTxId(aEm)
    cTk := U_XoTokId(cE)
    a2 := Poe(a1, { U_XoCoinbase(2, cB), aEm })
    U_XoTokIndexa(50)
    TCSqlExec("INSERT INTO tok_mov (altura, pos, token, de, para, quantidade, saldo_de, saldo_para) " + ;
        "WITH RECURSIVE n(i) AS (SELECT 10 UNION ALL SELECT i + 1 FROM n WHERE i < 9309) " + ;
        "SELECT 2, i, '" + cTk + "', '" + cA + "', '" + cA + "', 999999999999999, 999999999999999, 999999999999999 FROM n")
    Poe(a2, { U_XoCoinbase(3, cB), Tok("alice", cE, 2, "02", 1, cTk, cB, 4999999998) })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 999999999999998 .And. U_XoTokSaldo(cTk, cB) == 1, "saldo exato depois de 9300 movimentos do total")

    // --- transferencia para si mesmo nao cria nem perde tokens
    Zera()
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aEm := Tok("alice", U_XoTxId(a1[7][1]), 0, "01", 1000, U_XoTokRef("PRESUNTO", 2), cA, 5000000000)
    cE := U_XoTxId(aEm)
    cTk := U_XoTokId(cE)
    a2 := Poe(a1, { U_XoCoinbase(2, cB), aEm })
    Poe(a2, { U_XoCoinbase(3, cB), Tok("alice", cE, 2, "02", 400, cTk, cA, 4999999998) })
    U_XoTokIndexa(50)
    nF += U_XoChk(U_XoTokSaldo(cTk, cA) == 1000, "transferir para si mesmo mantem o saldo")

    // --- falha de gravacao no meio: nada fica marcado como indexado, e a proxima vez acerta
    ZeraTok()
    TCSqlExec("CREATE TRIGGER trava BEFORE INSERT ON tok_mov BEGIN SELECT RAISE(ABORT, 'x'); END")
    nF += U_XoChk(U_XoTokIndexa(50) == 0 .And. U_XoTokAltura() == -1 .And. U_XoTokInfo(cTk) == Nil, "falha ao gravar desfaz o lote")
    TCSqlExec("DROP TRIGGER trava")
    nF += U_XoChk(U_XoTokIndexa(50) == 4 .And. U_XoTokSaldo(cTk, cA) == 1000, "lote refeito depois da falha")

    // --- blocos grandes: cada lote para perto de 1 MB
    Zera()
    U_XoTokIndexa(50)
    For nI := 1 To 3
        Falso(nI, 9000)
    Next
    nF += U_XoChk(U_XoTokIndexa(50) == 2 .And. U_XoTokIndexa(50) == 1 .And. U_XoTokAltura() == 3, "lote limitado por tamanho")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Bloco de nSaidas saidas gravado direto na cadeia, sem consenso.
Static Function Falso(nAlt, nSaidas)
    Local cTexto := Num(nAlt) + "|" + Replicate("0", 64) + "|20261206000000|12|" + Replicate("0", 64) + "|0~|" + ;
        Replicate("1:" + Replicate("a", 64) + ";", nSaidas) + "1:" + Replicate("a", 64) + "|1"
    Local cHash := U_XoBlocoHash(U_XoBlocoDeTexto(cTexto))
    TCSqlExec("INSERT INTO blocos (hash, altura, anterior, esforco, texto) VALUES ('" + cHash + "', " + Num(nAlt) + ", '', 0, '" + cTexto + "')")
    TCSqlExec("INSERT INTO cadeia (altura, hash) VALUES (" + Num(nAlt) + ", '" + cHash + "')")
Return

// Minera um bloco (12 bits) sobre aAnt e o entrega a cadeia.
Static Function Poe(aAnt, aTxs)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
    Local cRes := ""
    aB[6] := U_XoMinera(aB, 0, 10000000)
    cRes := U_XoAceitaBloco(U_XoBlocoTexto(aB))
    If cRes != "aceito"
        UserException("bloco de teste recusado: " + cRes)
    EndIf
Return aB

// Tx de cNome com um comando, gastando a saida cTxid:nIdx de nValor fatias (padrao 10).
Static Function Tok(cNome, cTxid, nIdx, cOp, nQtd, cRef, cPara, nValor)
    Local aSai := { { 1, U_XoTokDado(cOp, nQtd, cRef) } }
    Local nResto := 0
    If ValType(nValor) != "N"
        nValor := 10
    EndIf
    nResto := nValor - 1
    If !Empty(cPara)
        aAdd(aSai, { 1, cPara })
        nResto--
    EndIf
    aAdd(aSai, { nResto, U_XoEndereco(U_XoChavePub(cNome)) })
Return U_XoAssina({ { { cTxid, nIdx, "", "" } }, aSai, 0 }, cNome)

Static Function Estado()
    Local aR := TCSqlQuery("SELECT altura AS A, pos AS P, token AS T, de AS D, para AS R, quantidade AS Q FROM tok_mov ORDER BY altura, pos")
    Local cRet := ""
    Local nI := Nil
    For nI := 1 To Len(aR)
        cRet += cValToChar(aR[nI]["A"]) + ":" + cValToChar(aR[nI]["P"]) + ":" + aR[nI]["T"] + ":" + cValToChar(aR[nI]["D"]) + ":" + ;
            cValToChar(aR[nI]["R"]) + ":" + cValToChar(aR[nI]["Q"]) + ";"
    Next
Return cRet

Static Function ZeraTok()
    TCSqlExec("DROP TABLE tok_blocos")
    TCSqlExec("DROP TABLE tokens")
    TCSqlExec("DROP TABLE tok_mov")
    U_XoTokInicia()
Return

Static Function Zera()
    TCSqlExec("DROP TABLE blocos")
    TCSqlExec("DROP TABLE cadeia")
    TCSqlExec("DROP TABLE utxo")
    TCSqlExec("DROP TABLE mempool")
    U_XoBancoInicia()
    ZeraTok()
Return

// Quinto campo (repetido) do token cId na lista de saldos.
Static Function Acha(aS, cId)
    Local nI := aScan(aS, {|x| x[1] == cId })
Return nI > 0 .And. aS[nI][5]
