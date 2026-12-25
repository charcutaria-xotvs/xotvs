// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira no navegador. Servidor local (so 127.0.0.1) que serve
// carteira.html e assina com a chave desta maquina; o no so recebe a tx pronta.
// Uso normal: sh carteira.sh. A mao:
//   XOTVS_CARTEIRA=<nome> XOTVS_NO=<no> XOTVS_TOKEN=<64 hex aleatorios> [XOTVS_PORTA=18899]
//   ADVPP_PQ_PASS=<senha> advplc run carteira_web.prw
// Toda rota /api exige o cabecalho X-Carteira-Token com o token da sessao (so a aba aberta com
// http://127.0.0.1:<porta>/#<token> o conhece) e recusa pedido vindo de outra origem (outro site aberto no navegador).
#include "carteira_comum.prw"

User Function CarteiraWeb()
    Local oRest := Nil
    If Len(GetEnv("XOTVS_TOKEN")) < 32 .Or. Empty(GetEnv("XOTVS_CARTEIRA")) .Or. Empty(GetEnv("XOTVS_NO"))
        UserException("defina XOTVS_CARTEIRA, XOTVS_NO e XOTVS_TOKEN (use sh carteira.sh)")
    EndIf
    ConOut("charcutaria XOTVS: carteira " + GetEnv("XOTVS_CARTEIRA") + " em http://127.0.0.1:" + Porta() + "/")
    oRest := WSRestServer():New("carteira", "1")
    oRest:Serve("127.0.0.1:" + Porta())
    UserException("carteira nao subiu na porta " + Porta())
Return

@Get("/")
// A pagina NAO leva o token: ele vai no fragmento da URL aberta por carteira.sh (#<token>).
User Function XoWPagina(oParam)
Return { "__RAW_HTTP__", "text/html; charset=utf-8", MemoRead("carteira.html") }

// Codigo do QR, servido daqui (a pagina nao carrega nada da internet). Rotas fixas: so estes tres.
@Get("/js/qr.js")
User Function XoWJsQr(oParam)
Return Js("qr.js")

@Get("/js/qrcode.js")
User Function XoWJsGera(oParam)
Return Js("vendor/qrcode.js")

@Get("/js/jsQR.js")
User Function XoWJsLe(oParam)
Return Js("vendor/jsQR.js")

@Get("/api/estado")
User Function XoWEstado(oParam)
    Local jRet := JsonObject():New()
    Local cNome := GetEnv("XOTVS_CARTEIRA")
    Local cNo := GetEnv("XOTVS_NO")
    Local cEnd := ""
    Local oSt := Nil
    Local aU := Nil
    Local oT := JsonObject():New()
    If !Autorizado()
        Return Negado()
    EndIf
    If !Empty(U_XoChavePub(cNome))
        cEnd := U_XoEndereco(U_XoChavePub(cNome))
    EndIf
    jRet["nome"] := cNome
    jRet["no"] := cNo
    jRet["endereco"] := cEnd
    oSt := U_XoCartStatus(cNo)
    If oSt == Nil
        jRet["ok"] := .F.
        jRet["erro"] := "no_indisponivel"
        Return jRet
    EndIf
    jRet["ok"] := .T.
    jRet["rede"] := oSt["rede"]
    jRet["altura"] := oSt["altura"]
    jRet["saldo"] := 0
    jRet["confirmado"] := 0
    If !Empty(cEnd)
        aU := U_XoCartUtxos(cNo, cEnd)
        If aU != Nil
            jRet["saldo"] := U_XoCartSoma(aU)
            jRet["confirmado"] := U_XoCartConfirmado(aU, oSt["altura"])
        EndIf
    EndIf
    jRet["torneira"] := 0
    If FWHttpGet(U_XoUrl(cNo) + "/torneira") == 200
        oT:FromJson(FWHttpBody())
        If oT["ativa"] == .T.
            jRet["torneira"] := oT["valor"]
        EndIf
    EndIf
Return jRet

@Post("/api/gerar")
User Function XoWGerar(oParam)
    Local cNome := GetEnv("XOTVS_CARTEIRA")
    Local jRet := JsonObject():New()
    If !Autorizado()
        Return Negado()
    EndIf
    If !Empty(U_XoChavePub(cNome))
        Return Erro("chave_existe")
    EndIf
    If !PQCKeyGen(XO_ALGORITMO, cNome)
        Return Erro("chave")
    EndIf
    jRet["ok"] := .T.
    jRet["endereco"] := U_XoEndereco(U_XoChavePub(cNome))
Return jRet

@Post("/api/enviar")
User Function XoWEnviar(oParam)
    Local jRet := JsonObject():New()
    Local aR := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    If Empty(U_XoChavePub(GetEnv("XOTVS_CARTEIRA")))
        Return Erro("chave")
    EndIf
    aR := U_XoCartEnvia(GetEnv("XOTVS_NO"), GetEnv("XOTVS_CARTEIRA"), oParam["DESTINO"], oParam["VALOR"])
    If !Empty(aR[1])
        Return Erro(aR[1])
    EndIf
    jRet["ok"] := .T.
    jRet["txid"] := aR[2]
Return jRet

// Varios destinos numa transacao: "pagamentos" = "endereco:fatias,...".
@Post("/api/pagar")
User Function XoWPagar(oParam)
    If !Autorizado()
        Return Negado()
    EndIf
Return Enviado(U_XoCartPaga(GetEnv("XOTVS_NO"), Chave(), oParam["PAGAMENTOS"]))

// Registro do SHA-256 de um arquivo; o arquivo em si nunca chega aqui.
@Get("/api/documento")
User Function XoWDocumento(oParam)
    Local jRet := JsonObject():New()
    Local aR := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    aR := U_XoCartDocumento(GetEnv("XOTVS_NO"), oParam["HASH"])
    If !Empty(aR[1])
        Return Erro(aR[1])
    EndIf
    jRet["ok"] := .T.
    jRet["registrado"] := aR[2] != Nil
    If aR[2] != Nil
        jRet["txid"] := aR[2][1]
        jRet["altura"] := aR[2][2]
        jRet["horario"] := aR[2][3]
        jRet["confirmacoes"] := aR[2][4]
    EndIf
Return jRet

@Post("/api/documento")
User Function XoWRegistra(oParam)
    If !Autorizado()
        Return Negado()
    EndIf
Return Enviado(U_XoCartEnvia(GetEnv("XOTVS_NO"), Chave(), oParam["HASH"], "1"))

@Get("/api/tokens")
User Function XoWTokens(oParam)
    Local jRet := JsonObject():New()
    Local aR := Nil
    Local aL := {}
    Local jT := Nil
    Local nI := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    If Empty(Chave())
        Return Erro("chave")
    EndIf
    aR := U_XoCartTokens(GetEnv("XOTVS_NO"), U_XoEndereco(U_XoChavePub(Chave())))
    If !Empty(aR[1])
        Return Erro(aR[1])
    EndIf
    For nI := 1 To Len(aR[2])
        jT := JsonObject():New()
        jT["id"] := aR[2][nI][1]
        jT["simbolo"] := aR[2][nI][2]
        jT["casas"] := aR[2][nI][3]
        jT["quantidade"] := Num(aR[2][nI][4])
        aAdd(aL, jT)
    Next
    jRet["ok"] := .T.
    jRet["tokens"] := aL
Return jRet

// "op": emitir (simbolo, casas), transferir (id, destino) ou queimar (id); "quantidade" e "casas"
// em texto so de digitos.
@Post("/api/token")
User Function XoWToken(oParam)
    Local cNo := GetEnv("XOTVS_NO")
    Local cOp := oParam["OP"]
    Local cQtd := oParam["QUANTIDADE"]
    Local cCasas := oParam["CASAS"]
    If !Autorizado()
        Return Negado()
    EndIf
    If ValType(cOp) != "C"
        Return Erro("operacao")
    EndIf
    If cOp == "emitir"
        If ValType(oParam["SIMBOLO"]) != "C" .Or. ValType(cCasas) != "C" .Or. Len(cCasas) != 1 .Or. !EhNum(cCasas)
            Return Erro("simbolo_invalido")
        EndIf
        Return Enviado(U_XoCartToken(cNo, Chave(), XO_TOK_EMITIR, cQtd, U_XoTokRef(oParam["SIMBOLO"], Val(cCasas)), ""))
    EndIf
    If cOp != "transferir" .And. cOp != "queimar"
        Return Erro("operacao")
    EndIf
    If ValType(oParam["ID"]) != "C"
        Return Erro("token_invalido")
    EndIf
    If cOp == "transferir"
        Return Enviado(U_XoCartToken(cNo, Chave(), XO_TOK_TRANSFERIR, cQtd, oParam["ID"], oParam["DESTINO"]))
    EndIf
Return Enviado(U_XoCartToken(cNo, Chave(), XO_TOK_QUEIMAR, cQtd, oParam["ID"], ""))

// Pede moedas a torneira do no para o endereco desta carteira.
@Post("/api/torneira")
User Function XoWTorneira(oParam)
    Local cNome := GetEnv("XOTVS_CARTEIRA")
    Local jRet := JsonObject():New()
    If !Autorizado()
        Return Negado()
    EndIf
    If Empty(U_XoChavePub(cNome))
        Return Erro("chave")
    EndIf
    If FWHttpPost(U_XoUrl(GetEnv("XOTVS_NO")) + "/torneira", '{"endereco":"' + U_XoEndereco(U_XoChavePub(cNome)) + '"}', ;
            "application/json") != 200
        Return Erro("no_indisponivel")
    EndIf
    jRet:FromJson(FWHttpBody())
    If ValType(jRet["ok"]) != "L"
        Return Erro("no_indisponivel")
    EndIf
Return jRet

// Token da sessao no cabecalho e, se o navegador mandou Origin, a origem desta carteira.
Static Function Autorizado()
    Local oH := oRest:getHeaderRequest()
    Local cOrigem := ""
    If !(ValType(oH) $ "JO") .Or. ValType(oH["X-Carteira-Token"]) != "C" .Or. oH["X-Carteira-Token"] != GetEnv("XOTVS_TOKEN")
        Return .F.
    EndIf
    If ValType(oH["Origin"]) == "C"
        cOrigem := oH["Origin"]
        If cOrigem != "http://127.0.0.1:" + Porta() .And. cOrigem != "http://localhost:" + Porta()
            Return .F.
        EndIf
    EndIf
Return .T.

// Nome da carteira, ou "" se a chave ainda nao existe.
Static Function Chave()
    If Empty(U_XoChavePub(GetEnv("XOTVS_CARTEIRA")))
        Return ""
    EndIf
Return GetEnv("XOTVS_CARTEIRA")

// Resposta de um envio: aR = { codigo_de_erro, txid }.
Static Function Enviado(aR)
    Local jRet := JsonObject():New()
    If !Empty(aR[1])
        Return Erro(aR[1])
    EndIf
    jRet["ok"] := .T.
    jRet["txid"] := aR[2]
Return jRet

Static Function Js(cArq)
Return { "__RAW_HTTP__", "application/javascript; charset=utf-8", MemoRead(cArq) }

Static Function Negado()
Return { "__RAW_HTTP__", "application/json", '{"ok":false,"erro":"acesso"}', 403 }

Static Function Erro(cCodigo)
    Local jRet := JsonObject():New()
    jRet["ok"] := .F.
    jRet["erro"] := cCodigo
Return jRet

Static Function Porta()
    Local cP := AllTrim(GetEnv("XOTVS_PORTA"))
    If Empty(cP) .Or. !EhNum(cP)
        cP := "18899"
    EndIf
Return cP
