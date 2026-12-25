// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - indexador de tokens (TOKENS.md). So le a cadeia ativa e escreve nas
// proprias tabelas (tok_blocos, tokens, tok_mov): nada aqui participa do consenso.
#include "cadeia.prw"
#include "tokens_formato.prw"

User Function XoTokInicia()
    TCSqlExec("CREATE TABLE IF NOT EXISTS tok_blocos (altura INTEGER PRIMARY KEY, hash TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS tokens (id TEXT PRIMARY KEY, simbolo TEXT, casas INTEGER, emitido INTEGER, emissor TEXT, altura INTEGER, txid TEXT)")
    // Emissao tem de = ''; queima tem para = ''. Cada movimento guarda o saldo das duas contas
    // depois dele: desfazer e so apagar linhas, e nenhuma soma do historico estoura o inteiro.
    TCSqlExec("CREATE TABLE IF NOT EXISTS tok_mov (altura INTEGER, pos INTEGER, token TEXT, de TEXT, para TEXT, quantidade INTEGER, " + ;
        "saldo_de INTEGER, saldo_para INTEGER, PRIMARY KEY (altura, pos))")
    TCSqlExec("CREATE INDEX IF NOT EXISTS tok_mov_para ON tok_mov (para, token, altura, pos)")
    TCSqlExec("CREATE INDEX IF NOT EXISTS tok_mov_de ON tok_mov (de, token, altura, pos)")
Return

// Ultima altura indexada, ou -1.
User Function XoTokAltura()
Return Numero("SELECT COALESCE(MAX(altura), -1) AS N FROM tok_blocos")

// Alcanca a cadeia ativa: desfaz os blocos indexados que sairam dela e aplica ate nMax dos
// seguintes. Devolve quantos aplicou.
User Function XoTokIndexa(nMax)
    Local nComum := AlturaComum()
    Local lDesfaz := nComum < U_XoTokAltura()
    Local aT := U_XoBlocosDesde(nComum + 1, nMax)
    Local nI := Nil
    If !lDesfaz .And. Len(aT) == 0
        Return 0
    EndIf
    TCSqlExec("BEGIN IMMEDIATE")
    If lDesfaz
        TCSqlExec("DELETE FROM tok_blocos WHERE altura > " + Num(nComum))
        TCSqlExec("DELETE FROM tokens WHERE altura > " + Num(nComum))
        TCSqlExec("DELETE FROM tok_mov WHERE altura > " + Num(nComum))
    EndIf
    For nI := 1 To Len(aT)
        IndexaBloco(U_XoBlocoDeTexto(aT[nI]))
    Next
    TCSqlExec("COMMIT")
Return Len(aT)

// Saldo gravado no ultimo movimento da conta, como origem ou destino.
User Function XoTokSaldo(cToken, cEnd)
    Local aR := Nil
    If !EhHex36(cToken) .Or. ValType(cEnd) != "C" .Or. !EhHex64(cEnd)
        Return 0
    EndIf
    aR := TCSqlQuery("SELECT N FROM (" + Ultimo("de", cToken, cEnd) + " UNION ALL " + Ultimo("para", cToken, cEnd) + ") ORDER BY altura DESC, pos DESC LIMIT 1")
    If Len(aR) == 0
        Return 0
    EndIf
Return Val(cValToChar(aR[1]["N"]))

// { { cToken, cSimbolo, nCasas, nQuantidade }, ... } com saldo positivo, por id.
User Function XoTokSaldosDe(cEnd)
    Local aR := Nil
    Local aS := {}
    Local nQtd := 0
    Local nI := Nil
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd)
        Return {}
    EndIf
    aR := TCSqlQuery("SELECT id AS I, simbolo AS S, casas AS C FROM tokens WHERE id IN (SELECT token FROM tok_mov WHERE para = '" + cEnd + "') ORDER BY id")
    For nI := 1 To Len(aR)
        nQtd := U_XoTokSaldo(aR[nI]["I"], cEnd)
        If nQtd > 0
            aAdd(aS, { aR[nI]["I"], cValToChar(aR[nI]["S"]), Val(cValToChar(aR[nI]["C"])), nQtd })
        EndIf
    Next
Return aS

// { cId, cSimbolo, nCasas, nEmitido, nQueimado, cEmissor, nAltura, cTxid } ou Nil.
User Function XoTokInfo(cToken)
    Local aR := Nil
    If !EhHex36(cToken)
        Return Nil
    EndIf
    aR := TCSqlQuery("SELECT simbolo AS S, casas AS C, emitido AS Q, emissor AS E, altura AS A, txid AS T FROM tokens WHERE id = '" + cToken + "'")
    If Len(aR) == 0
        Return Nil
    EndIf
Return { cToken, cValToChar(aR[1]["S"]), Val(cValToChar(aR[1]["C"])), Val(cValToChar(aR[1]["Q"])), ;
    Numero("SELECT COALESCE(SUM(quantidade), 0) AS N FROM tok_mov WHERE de <> '' AND para = '' AND token = '" + cToken + "'"), ;
    aR[1]["E"], Val(cValToChar(aR[1]["A"])), aR[1]["T"] }

// Ultimo movimento de cEnd no lado cLado ("de" ou "para"), com o saldo depois dele.
Static Function Ultimo(cLado, cToken, cEnd)
Return "SELECT * FROM (SELECT altura, pos, saldo_" + cLado + " AS N FROM tok_mov WHERE " + cLado + " = '" + cEnd + ;
    "' AND token = '" + cToken + "' ORDER BY altura DESC, pos DESC LIMIT 1)"

// Maior altura em que o bloco indexado ainda e o da cadeia ativa, ou -1.
Static Function AlturaComum()
    Local aR := TCSqlQuery("SELECT t.altura AS A FROM tok_blocos t JOIN cadeia c ON c.altura = t.altura AND c.hash = t.hash ORDER BY t.altura DESC LIMIT 1")
    If Len(aR) == 0
        Return -1
    EndIf
Return Val(cValToChar(aR[1]["A"]))

Static Function IndexaBloco(aB)
    Local aC := Nil
    Local nI := Nil
    For nI := 1 To Len(aB[B_TXS])
        aC := U_XoTokComando(aB[B_TXS][nI])
        If aC != Nil
            Executa(aC, U_XoTxId(aB[B_TXS][nI]), aB[B_ALT], nI)
        EndIf
    Next
    TCSqlExec("INSERT INTO tok_blocos (altura, hash) VALUES (" + Num(aB[B_ALT]) + ", '" + U_XoBlocoHash(aB) + "')")
Return

// Aplica um comando; sem efeito se a regra de TOKENS.md nao for cumprida neste ponto.
Static Function Executa(aC, cTxid, nAlt, nPos)
    Local cToken := aC[K_REF]
    Local cDe := aC[K_DE]
    Local aS := Nil
    Local nDe := 0
    Local nPara := 0
    If aC[K_OP] == XO_TOK_EMITIR
        cToken := U_XoTokId(cTxid)
        cDe := ""
        If U_XoTokInfo(cToken) != Nil
            Return
        EndIf
        aS := U_XoTokSimbolo(aC[K_REF])
        TCSqlExec("INSERT INTO tokens (id, simbolo, casas, emitido, emissor, altura, txid) VALUES ('" + cToken + "', '" + aS[1] + "', " + ;
            Num(aS[2]) + ", " + Num(aC[K_QTD]) + ", '" + aC[K_DE] + "', " + Num(nAlt) + ", '" + cTxid + "')")
    Else
        nDe := U_XoTokSaldo(cToken, cDe) - aC[K_QTD]
        // Token inexistente cai aqui tambem: saldo zero.
        If nDe < 0
            Return
        EndIf
    EndIf
    If !Empty(aC[K_PARA])
        If aC[K_PARA] == cDe
            nDe += aC[K_QTD]
            nPara := nDe
        Else
            nPara := U_XoTokSaldo(cToken, aC[K_PARA]) + aC[K_QTD]
        EndIf
    EndIf
    TCSqlExec("INSERT INTO tok_mov (altura, pos, token, de, para, quantidade, saldo_de, saldo_para) VALUES (" + Num(nAlt) + ", " + Num(nPos) + ", '" + ;
        cToken + "', '" + cDe + "', '" + aC[K_PARA] + "', " + Num(aC[K_QTD]) + ", " + Num(nDe) + ", " + Num(nPara) + ")")
Return

Static Function Numero(cSql)
Return Val(cValToChar(TCSqlQuery(cSql)[1]["N"]))
