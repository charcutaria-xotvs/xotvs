// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - indexador de tokens (TOKENS.md). So le a cadeia ativa e escreve nas
// proprias tabelas (tok_blocos, tokens, tok_mov): nada aqui participa do consenso.
#include "cadeia.prw"
#include "tokens_formato.prw"

#define XO_TOK_LOTE 1000000   // bytes de blocos lidos por chamada: o job nao fica preso num lote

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
// seguintes (menos, se forem grandes). Devolve quantos aplicou; 0 tambem se a gravacao falhou, e
// ai nada muda e a proxima chamada tenta de novo. Os blocos sao lidos antes da transacao: ler e
// lento, e a trava de escrita do banco barraria os pedidos que chegam as rotas.
User Function XoTokIndexa(nMax)
    Local nComum := AlturaComum("tok_blocos")
    Local lDesfaz := nComum < U_XoTokAltura()
    Local aLidos := LeLote(nComum + 1, nMax, {|aB| LeBloco(aB) })
    Local lOk := .T.
    Local nI := Nil
    If !lDesfaz .And. Len(aLidos) == 0
        Return 0
    EndIf
    If !Grava("BEGIN IMMEDIATE")
        Return 0
    EndIf
    If lDesfaz
        lOk := Grava("DELETE FROM tok_blocos WHERE altura > " + Num(nComum)) .And. ;
            Grava("DELETE FROM tokens WHERE altura > " + Num(nComum)) .And. ;
            Grava("DELETE FROM tok_mov WHERE altura > " + Num(nComum))
    EndIf
    For nI := 1 To Len(aLidos)
        lOk := lOk .And. IndexaBloco(aLidos[nI])
    Next
    If !lOk .Or. !Grava("COMMIT")
        TCSqlExec("ROLLBACK")
        Return 0
    EndIf
Return Len(aLidos)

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

// { { cToken, cSimbolo, nCasas, nQuantidade, lRepetido }, ... } com saldo positivo, por id. Simbolo nao
// e unico: lRepetido avisa que outro token o usou antes.
User Function XoTokSaldosDe(cEnd)
    Local aR := Nil
    Local aS := {}
    Local nQtd := 0
    Local nI := Nil
    If ValType(cEnd) != "C" .Or. !EhHex64(cEnd)
        Return {}
    EndIf
    aR := TCSqlQuery("SELECT id AS I, simbolo AS S, casas AS C, EXISTS (SELECT 1 FROM tokens v WHERE v.simbolo = tokens.simbolo AND v.rowid < tokens.rowid) AS R FROM tokens WHERE id IN (SELECT token FROM tok_mov WHERE para = '" + cEnd + "') ORDER BY id")
    For nI := 1 To Len(aR)
        nQtd := U_XoTokSaldo(aR[nI]["I"], cEnd)
        If nQtd > 0
            aAdd(aS, { aR[nI]["I"], cValToChar(aR[nI]["S"]), Val(cValToChar(aR[nI]["C"])), nQtd, Val(cValToChar(aR[nI]["R"])) == 1 })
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

// O que bLe tira de cada bloco ativo a partir de nAltura: ate nMax blocos ou XO_TOK_LOTE bytes.
Static Function LeLote(nAltura, nMax, bLe)
    Local aT := U_XoBlocosDesde(nAltura, nMax)
    Local aLidos := {}
    Local nBytes := 0
    Local nI := Nil
    For nI := 1 To Len(aT)
        If nBytes >= XO_TOK_LOTE
            Exit
        EndIf
        nBytes += Len(aT[nI])
        aAdd(aLidos, Eval(bLe, U_XoBlocoDeTexto(aT[nI])))
    Next
Return aLidos

// Maior altura em que o bloco indexado em cTabela ainda e o da cadeia ativa, ou -1.
Static Function AlturaComum(cTabela)
    Local aR := TCSqlQuery("SELECT t.altura AS A FROM " + cTabela + " t JOIN cadeia c ON c.altura = t.altura AND c.hash = t.hash ORDER BY t.altura DESC LIMIT 1")
    If Len(aR) == 0
        Return -1
    EndIf
Return Val(cValToChar(aR[1]["A"]))

// { nAltura, cHash, { { aComando, cTxid, nPosicao }, ... } }
Static Function LeBloco(aB)
    Local aCs := {}
    Local aC := Nil
    Local nI := Nil
    For nI := 1 To Len(aB[B_TXS])
        aC := U_XoTokComando(aB[B_TXS][nI])
        If aC != Nil
            aAdd(aCs, { aC, U_XoTxId(aB[B_TXS][nI]), nI })
        EndIf
    Next
Return { aB[B_ALT], U_XoBlocoHash(aB), aCs }

Static Function Grava(cSql)
Return TCSqlExec(cSql) >= 0

Static Function IndexaBloco(aLido)
    Local nI := Nil
    For nI := 1 To Len(aLido[3])
        If !Executa(aLido[3][nI][1], aLido[3][nI][2], aLido[1], aLido[3][nI][3])
            Return .F.
        EndIf
    Next
Return Grava("INSERT INTO tok_blocos (altura, hash) VALUES (" + Num(aLido[1]) + ", '" + aLido[2] + "')")

// Aplica um comando; sem efeito se a regra de TOKENS.md nao for cumprida neste ponto.
// .F. so se a gravacao falhar.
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
            Return .T.
        EndIf
        aS := U_XoTokSimbolo(aC[K_REF])
        If !Grava("INSERT INTO tokens (id, simbolo, casas, emitido, emissor, altura, txid) VALUES ('" + cToken + "', '" + aS[1] + "', " + ;
            Num(aS[2]) + ", " + Num(aC[K_QTD]) + ", '" + aC[K_DE] + "', " + Num(nAlt) + ", '" + cTxid + "')")
            Return .F.
        EndIf
    Else
        nDe := U_XoTokSaldo(cToken, cDe) - aC[K_QTD]
        // Token inexistente cai aqui tambem: saldo zero.
        If nDe < 0
            Return .T.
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
Return Grava("INSERT INTO tok_mov (altura, pos, token, de, para, quantidade, saldo_de, saldo_para) VALUES (" + Num(nAlt) + ", " + Num(nPos) + ", '" + ;
        cToken + "', '" + cDe + "', '" + aC[K_PARA] + "', " + Num(aC[K_QTD]) + ", " + Num(nDe) + ", " + Num(nPara) + ")")

Static Function Numero(cSql)
Return Val(cValToChar(TCSqlQuery(cSql)[1]["N"]))
