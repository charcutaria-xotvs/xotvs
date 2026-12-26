// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - formato puro dos comandos de token (TOKENS.md), usado pelo indexador e
// pela carteira. Quem usa inclui nucleo.prw antes deste arquivo.

#define XO_TOK_PREFIXO   "584f544b01"       // "XOTK" + versao 1
#define XO_TOK_EMITIR     "01"
#define XO_TOK_TRANSFERIR "02"
#define XO_TOK_QUEIMAR    "03"
#define XO_TOK_MAX_QTD    999999999999999
#define XO_TOK_MAX_CASAS  8

// comando = { cOperacao, nQuantidade, cReferencia, cDe, cPara }
#define K_OP    1
#define K_QTD   2
#define K_REF   3
#define K_DE    4
#define K_PARA  5

// .T. se cEnd e uma saida de dado desta versao, mesmo que o comando seja invalido.
User Function XoTokEhDado(cEnd)
Return ValType(cEnd) == "C" .And. Left(cEnd, 10) == XO_TOK_PREFIXO

// Id do token emitido pela tx cTxid.
User Function XoTokId(cTxid)
Return Left(cTxid, 36)

// Endereco de 64 hex com o comando, ou "" se algum campo for invalido.
User Function XoTokDado(cOp, nQtd, cRef)
    If !OpOk(cOp) .Or. !QtdOk(nQtd) .Or. !EhHex36(cRef)
        Return ""
    EndIf
Return XO_TOK_PREFIXO + cOp + Hex(nQtd, 16) + cRef

// { cOperacao, nQuantidade, cReferencia } de uma saida de dado, ou Nil.
User Function XoTokLe(cEnd)
    Local nQtd := 0
    If !U_XoTokEhDado(cEnd) .Or. !EhHex64(cEnd) .Or. !OpOk(SubStr(cEnd, 11, 2))
        Return Nil
    EndIf
    // Os 3 primeiros hex zerados mantem o numero abaixo de 2^52, exato em float64.
    If SubStr(cEnd, 13, 3) != "000"
        Return Nil
    EndIf
    nQtd := DeHex(SubStr(cEnd, 13, 16))
    If !QtdOk(nQtd)
        Return Nil
    EndIf
Return { SubStr(cEnd, 11, 2), nQtd, SubStr(cEnd, 29, 36) }

// Referencia de emissao: casas decimais + simbolo em hex, ou "".
User Function XoTokRef(cSimbolo, nCasas)
    Local cHex := ""
    Local nI := Nil
    If !SimboloOk(cSimbolo) .Or. ValType(nCasas) != "N" .Or. nCasas < 0 .Or. nCasas > XO_TOK_MAX_CASAS .Or. nCasas != Int(nCasas)
        Return ""
    EndIf
    For nI := 1 To Len(cSimbolo)
        cHex += Hex(Asc(SubStr(cSimbolo, nI, 1)), 2)
    Next
Return Hex(nCasas, 2) + cHex + Replicate("0", 34 - Len(cHex))

// { cSimbolo, nCasas } de uma referencia de emissao, ou Nil.
User Function XoTokSimbolo(cRef)
    Local cSimbolo := ""
    Local nCasas := 0
    Local nI := Nil
    If !EhHex36(cRef)
        Return Nil
    EndIf
    nCasas := DeHex(Left(cRef, 2))
    For nI := 3 To 35 Step 2
        If SubStr(cRef, nI, 2) == "00"
            Exit
        EndIf
        cSimbolo += Chr(DeHex(SubStr(cRef, nI, 2)))
    Next
    // Refazer a referencia pega tudo: simbolo ou casas invalidos e lixo depois do simbolo.
    If !(U_XoTokRef(cSimbolo, nCasas) == cRef)
        Return Nil
    EndIf
Return { cSimbolo, nCasas }

// Comando de token de uma tx ja validada pelo consenso, ou Nil. O dono e o endereco (de chave
// ou de condicao) da primeira entrada. Existencia do token e saldo sao com o indexador (tokens.prw).
User Function XoTokComando(aTx)
    Local aLido := Nil
    Local nDado := 0
    Local cPara := ""
    Local nI := Nil
    If Len(aTx[TX_ENT]) == 0
        Return Nil
    EndIf
    For nI := 1 To Len(aTx[TX_SAI])
        If U_XoTokEhDado(aTx[TX_SAI][nI][S_END])
            If nDado > 0
                Return Nil
            EndIf
            nDado := nI
        EndIf
    Next
    If nDado == 0
        Return Nil
    EndIf
    aLido := U_XoTokLe(aTx[TX_SAI][nDado][S_END])
    If aLido == Nil
        Return Nil
    EndIf
    If aLido[K_OP] == XO_TOK_EMITIR .And. U_XoTokSimbolo(aLido[K_REF]) == Nil
        Return Nil
    EndIf
    If aLido[K_OP] != XO_TOK_QUEIMAR
        If nDado == Len(aTx[TX_SAI])
            Return Nil
        EndIf
        cPara := aTx[TX_SAI][nDado + 1][S_END]
    EndIf
Return { aLido[K_OP], aLido[K_QTD], aLido[K_REF], U_XoDono(aTx[TX_ENT][1][E_CHAVE]), cPara }

Static Function OpOk(cOp)
Return ValType(cOp) == "C" .And. (cOp == XO_TOK_EMITIR .Or. cOp == XO_TOK_TRANSFERIR .Or. cOp == XO_TOK_QUEIMAR)

Static Function QtdOk(nQtd)
Return ValType(nQtd) == "N" .And. nQtd >= 1 .And. nQtd <= XO_TOK_MAX_QTD .And. nQtd == Int(nQtd)

// 3 a 12 caracteres A-Z e 0-9, menos o nome da propria moeda.
Static Function SimboloOk(cSimbolo)
    Local nI := Nil
    Local nC := Nil
    If ValType(cSimbolo) != "C" .Or. Len(cSimbolo) < 3 .Or. Len(cSimbolo) > 12 .Or. cSimbolo == "XOTVS"
        Return .F.
    EndIf
    For nI := 1 To Len(cSimbolo)
        nC := Asc(SubStr(cSimbolo, nI, 1))
        If !((nC >= 48 .And. nC <= 57) .Or. (nC >= 65 .And. nC <= 90))
            Return .F.
        EndIf
    Next
Return .T.

Static Function EhHex36(c)
Return ValType(c) == "C" .And. Len(c) == 36 .And. EhHex64(c + Replicate("0", 28))

Static Function Hex(nVal, nTam)
    Local cRet := ""
    While Len(cRet) < nTam
        cRet := SubStr("0123456789abcdef", nVal - Int(nVal / 16) * 16 + 1, 1) + cRet
        nVal := Int(nVal / 16)
    EndDo
Return cRet

Static Function DeHex(cHex)
    Local nVal := 0
    Local nI := Nil
    For nI := 1 To Len(cHex)
        nVal := nVal * 16 + At(SubStr(cHex, nI, 1), "0123456789abcdef") - 1
    Next
Return nVal
