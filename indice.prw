// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - indice de transacoes, opcional ("indice": true): onde esta cada tx e o
// historico de cada endereco. So le a cadeia ativa e escreve nas proprias tabelas (idx_*): nada
// aqui participa do consenso, e as tabelas podem ser apagadas e refeitas. Incluir depois de
// tokens.prw (usa cadeia.prw e as funcoes de gravacao dele).

#define XO_IDX_PAGINA 50    // movimentos por pagina do historico
#define XO_IDX_LISTA  500   // entradas e saidas devolvidas por tx
#define XO_IDX_QUEDAS 3     // lotes seguidos que derrubaram o job: o no segue sem o indice

// .F. se o indice derrubou o job XO_IDX_QUEDAS vezes seguidas: um erro interno nao pode ser
// capturado, e o no tem de validar e minerar mesmo com o indice quebrado. A partida seguinte tenta
// de novo uma vez.
User Function XoIdxInicia()
    TCSqlExec("CREATE TABLE IF NOT EXISTS idx_blocos (altura INTEGER PRIMARY KEY, hash TEXT, ts TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS idx_tx (txid TEXT PRIMARY KEY, altura INTEGER, pos INTEGER)")
    TCSqlExec("CREATE INDEX IF NOT EXISTS idx_tx_pos ON idx_tx (altura, pos)")
    // Toda saida ja criada (o utxo apaga as gastas) e a tx que a gastou, se houve.
    TCSqlExec("CREATE TABLE IF NOT EXISTS idx_sai (txid TEXT, indice INTEGER, endereco TEXT, valor INTEGER, altura INTEGER, pos INTEGER, " + ;
        "gasta_alt INTEGER, gasta_pos INTEGER, PRIMARY KEY (txid, indice))")
    TCSqlExec("CREATE INDEX IF NOT EXISTS idx_sai_alt ON idx_sai (altura)")
    TCSqlExec("CREATE INDEX IF NOT EXISTS idx_sai_gasta ON idx_sai (gasta_alt, gasta_pos)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS idx_mov (endereco TEXT, altura INTEGER, pos INTEGER, recebido INTEGER, gasto INTEGER, " + ;
        "PRIMARY KEY (endereco, altura, pos))")
    TCSqlExec("CREATE INDEX IF NOT EXISTS idx_mov_alt ON idx_mov (altura)")
    If Quedas() >= XO_IDX_QUEDAS
        Grava("UPDATE config SET valor = '" + Num(XO_IDX_QUEDAS - 1) + "' WHERE chave = 'idx_quedas'")
        Return .F.
    EndIf
Return .T.

// Ultima altura indexada, ou -1.
User Function XoIdxAltura()
Return Numero("SELECT COALESCE(MAX(altura), -1) AS N FROM idx_blocos")

// Alcanca a cadeia ativa, como U_XoTokIndexa: desfaz o que saiu dela e aplica ate nMax blocos
// numa transacao so. Devolve quantos aplicou; 0 tambem se a gravacao falhou (nada muda).
User Function XoIdxIndexa(nMax)
    Local nComum := IdxComum()
    Local lDesfaz := nComum < U_XoIdxAltura()
    Local aT := U_XoBlocosDesde(nComum + 1, nMax)
    Local aLidos := {}
    Local cAcima := " > " + Num(nComum)
    Local nBytes := 0
    Local lOk := .T.
    Local nI := Nil
    If !lDesfaz .And. Len(aT) == 0
        Return 0
    EndIf
    // Conta antes, apaga junto com o lote: so sobra se o job cair no meio.
    If !Grava("INSERT OR REPLACE INTO config (chave, valor) VALUES ('idx_quedas', '" + Num(Quedas() + 1) + "')")
        Return 0
    EndIf
    For nI := 1 To Len(aT)
        If nBytes >= XO_TOK_LOTE
            Exit
        EndIf
        nBytes += Len(aT[nI])
        aAdd(aLidos, IdxLe(U_XoBlocoDeTexto(aT[nI])))
    Next
    If !Grava("BEGIN IMMEDIATE")
        ZeraQuedas()
        Return 0
    EndIf
    If lDesfaz
        lOk := Grava("DELETE FROM idx_blocos WHERE altura" + cAcima) .And. ;
            Grava("DELETE FROM idx_tx WHERE altura" + cAcima) .And. ;
            Grava("DELETE FROM idx_mov WHERE altura" + cAcima) .And. ;
            Grava("DELETE FROM idx_sai WHERE altura" + cAcima) .And. ;
            Grava("UPDATE idx_sai SET gasta_alt = NULL, gasta_pos = NULL WHERE gasta_alt" + cAcima)
    EndIf
    For nI := 1 To Len(aLidos)
        lOk := lOk .And. IdxGrava(aLidos[nI])
    Next
    // Resumo por endereco do lote inteiro: o banco agrupa, sem laco por saida aqui.
    lOk := lOk .And. Grava("INSERT INTO idx_mov (endereco, altura, pos, recebido, gasto) " + ;
        "SELECT endereco, a, p, SUM(r), SUM(g) FROM (" + ;
        "SELECT endereco, altura AS a, pos AS p, valor AS r, 0 AS g FROM idx_sai WHERE altura" + cAcima + ;
        " UNION ALL SELECT endereco, gasta_alt, gasta_pos, 0, valor FROM idx_sai WHERE gasta_alt" + cAcima + ;
        ") GROUP BY endereco, a, p")
    If !lOk .Or. !ZeraQuedas() .Or. !Grava("COMMIT")
        TCSqlExec("ROLLBACK")
        ZeraQuedas()
        Return 0
    EndIf
Return Len(aLidos)

// Tx confirmada: { nAltura, nPosicao, cTimestamp, aEntradas, aSaidas, nEntradas, nSaidas }, ou Nil.
// aEntradas: "txid:indice:valor:endereco"; aSaidas: "valor:endereco" (ate XO_IDX_LISTA de cada).
User Function XoIdxTx(cTxid)
    Local aR := Nil
    Local aE := Nil
    Local aS := Nil
    Local cOnde := ""
    Local nI := Nil
    Local aEnt := {}
    Local aSai := {}
    If ValType(cTxid) != "C" .Or. !EhHex64(cTxid)
        Return Nil
    EndIf
    aR := TCSqlQuery("SELECT t.altura AS A, t.pos AS P, b.ts AS T FROM idx_tx t JOIN idx_blocos b ON b.altura = t.altura WHERE t.txid = '" + cTxid + "'")
    If Len(aR) == 0
        Return Nil
    EndIf
    cOnde := " FROM idx_sai WHERE gasta_alt = " + cValToChar(aR[1]["A"]) + " AND gasta_pos = " + cValToChar(aR[1]["P"])
    aE := TCSqlQuery("SELECT txid AS X, indice AS I, valor AS V, endereco AS E" + cOnde + " LIMIT " + Num(XO_IDX_LISTA))
    For nI := 1 To Len(aE)
        aAdd(aEnt, aE[nI]["X"] + ":" + cValToChar(aE[nI]["I"]) + ":" + cValToChar(aE[nI]["V"]) + ":" + aE[nI]["E"])
    Next
    aS := TCSqlQuery("SELECT valor AS V, endereco AS E FROM idx_sai WHERE txid = '" + cTxid + "' ORDER BY indice LIMIT " + Num(XO_IDX_LISTA))
    For nI := 1 To Len(aS)
        aAdd(aSai, cValToChar(aS[nI]["V"]) + ":" + aS[nI]["E"])
    Next
Return { Val(cValToChar(aR[1]["A"])), Val(cValToChar(aR[1]["P"])), cValToChar(aR[1]["T"]), aEnt, aSai, ;
    Numero("SELECT COUNT(*) AS N" + cOnde), Numero("SELECT COUNT(*) AS N FROM idx_sai WHERE txid = '" + cTxid + "'") }

// Movimentos de cEnd, do mais novo ao mais antigo: { aLinhas, cProximo }, ou Nil se o endereco ou
// o cursor for invalido. Linha: "altura:pos:timestamp:txid:recebido:gasto". cAntes e o cProximo da
// pagina anterior ("altura:pos"), ou "".
User Function XoIdxHistorico(cEnd, cAntes)
    Local aP := Nil
    Local aR := Nil
    Local aL := {}
    Local cFiltro := ""
    Local cProximo := ""
    Local nI := Nil
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd) .Or. ValType(cAntes) != "C" .Or. Len(cAntes) > 31
        Return Nil
    EndIf
    If !Empty(cAntes)
        aP := StrTokArr2(cAntes, ":", .T.)
        If Len(aP) != 2 .Or. !EhNum(aP[1]) .Or. !EhNum(aP[2])
            Return Nil
        EndIf
        cFiltro := " AND (m.altura, m.pos) < (" + aP[1] + ", " + aP[2] + ")"
    EndIf
    aR := TCSqlQuery("SELECT m.altura AS A, m.pos AS P, b.ts AS T, t.txid AS X, m.recebido AS R, m.gasto AS G " + ;
        "FROM idx_mov m JOIN idx_blocos b ON b.altura = m.altura JOIN idx_tx t ON t.altura = m.altura AND t.pos = m.pos " + ;
        "WHERE m.endereco = '" + cEnd + "'" + cFiltro + " ORDER BY m.altura DESC, m.pos DESC LIMIT " + Num(XO_IDX_PAGINA + 1))
    For nI := 1 To Min(Len(aR), XO_IDX_PAGINA)
        aAdd(aL, cValToChar(aR[nI]["A"]) + ":" + cValToChar(aR[nI]["P"]) + ":" + cValToChar(aR[nI]["T"]) + ":" + aR[nI]["X"] + ":" + ;
            cValToChar(aR[nI]["R"]) + ":" + cValToChar(aR[nI]["G"]))
    Next
    If Len(aR) > XO_IDX_PAGINA
        cProximo := cValToChar(aR[XO_IDX_PAGINA]["A"]) + ":" + cValToChar(aR[XO_IDX_PAGINA]["P"])
    EndIf
Return { aL, cProximo }

Static Function Quedas()
    Local aR := TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'idx_quedas'")
    If Len(aR) == 0
        Return 0
    EndIf
Return Val(cValToChar(aR[1]["V"]))

Static Function ZeraQuedas()
Return Grava("DELETE FROM config WHERE chave = 'idx_quedas'")

// Maior altura em que o bloco indexado ainda e o da cadeia ativa, ou -1.
Static Function IdxComum()
    Local aR := TCSqlQuery("SELECT i.altura AS A FROM idx_blocos i JOIN cadeia c ON c.altura = i.altura AND c.hash = i.hash ORDER BY i.altura DESC LIMIT 1")
    If Len(aR) == 0
        Return -1
    EndIf
Return Val(cValToChar(aR[1]["A"]))

// { nAltura, cHash, cTimestamp, aTxs, aIds }
Static Function IdxLe(aB)
    Local aIds := {}
    Local nI := Nil
    For nI := 1 To Len(aB[B_TXS])
        aAdd(aIds, U_XoTxId(aB[B_TXS][nI]))
    Next
Return { aB[B_ALT], U_XoBlocoHash(aB), aB[B_TS], aB[B_TXS], aIds }

Static Function IdxGrava(aL)
    Local cAlt := Num(aL[1])
    Local cId := ""
    Local aTx := Nil
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aL[4])
        aTx := aL[4][nI]
        cId := aL[5][nI]
        If !Grava("INSERT INTO idx_tx (txid, altura, pos) VALUES ('" + cId + "', " + cAlt + ", " + Num(nI) + ")")
            Return .F.
        EndIf
        For nJ := 1 To Len(aTx[TX_ENT])
            If !Grava("UPDATE idx_sai SET gasta_alt = " + cAlt + ", gasta_pos = " + Num(nI) + " WHERE txid = '" + ;
                    aTx[TX_ENT][nJ][E_TXID] + "' AND indice = " + Num(aTx[TX_ENT][nJ][E_IDX]))
                Return .F.
            EndIf
        Next
        For nJ := 1 To Len(aTx[TX_SAI])
            If !Grava("INSERT INTO idx_sai (txid, indice, endereco, valor, altura, pos) VALUES ('" + cId + "', " + Num(nJ - 1) + ", '" + ;
                    aTx[TX_SAI][nJ][S_END] + "', " + Num(aTx[TX_SAI][nJ][S_VALOR]) + ", " + cAlt + ", " + Num(nI) + ")")
                Return .F.
            EndIf
        Next
    Next
Return Grava("INSERT INTO idx_blocos (altura, hash, ts) VALUES (" + cAlt + ", '" + aL[2] + "', '" + aL[3] + "')")
