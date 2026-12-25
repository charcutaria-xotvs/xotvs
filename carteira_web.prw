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
