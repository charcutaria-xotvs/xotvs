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
    jRet["taxa"] := U_XoCartTaxa(oSt) * (XO_TAM_ENT + 3 * XO_TAM_SAI)
    jRet["condicoes"] := 0
    If ValType(oSt["condicoes"]) == "N"
        jRet["condicoes"] := oSt["condicoes"]
    EndIf
    jRet["saldo"] := 0
    jRet["confirmado"] := 0
    If !Empty(cEnd)
        aU := U_XoCartUtxos(cNo, cEnd)
        If aU != Nil
            jRet["saldo"] := U_XoCartSoma(aU)
            jRet["confirmado"] := U_XoCartConfirmado(aU, oSt)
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

// Varios destinos: "pagamentos" = "endereco:fatias,...". Se nao couber numa transacao, responde
// "partes" com quantas seriam; o envio so sai quando o pedido volta com esse numero em "partes".
@Post("/api/pagar")
User Function XoWPagar(oParam)
    If !Autorizado()
        Return Negado()
    EndIf
Return Enviado(U_XoCartPaga(GetEnv("XOTVS_NO"), Chave(), oParam["PAGAMENTOS"], oParam["PARTES"]))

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
    jRet["ok"] := .T.
    jRet["tokens"] := ListaTokens(aR[2])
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

// Contratos guardados nesta maquina, com o que cada um tem agora.
@Get("/api/contratos")
User Function XoWContratos(oParam)
    Local jRet := JsonObject():New()
    Local cNo := GetEnv("XOTVS_NO")
    Local aC := Nil
    Local aL := {}
    Local aU := Nil
    Local jC := Nil
    Local nI := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    aC := U_XoCartContratos(GetEnv("XOTVS_CARTEIRA"))
    For nI := 1 To Len(aC)
        aU := U_XoCartUtxos(cNo, U_XoDono(aC[nI][1]))
        If aU == Nil
            Return Erro("no_indisponivel")
        EndIf
        jC := JsonObject():New()
        jC["condicao"] := aC[nI][1]
        jC["segredo"] := aC[nI][2]
        jC["nome"] := aC[nI][3]
        jC["endereco"] := U_XoDono(aC[nI][1])
        jC["saldo"] := U_XoCartSoma(aU)
        jC["tokens"] := ListaTokens(U_XoCartTokens(cNo, jC["endereco"])[2])
        aAdd(aL, jC)
    Next
    jRet["ok"] := .T.
    jRet["contratos"] := aL
Return jRet

// Guarda um contrato (novo ou recebido de alguem). So depois da ativacao: antes, moeda enviada ficaria presa.
@Post("/api/contrato")
User Function XoWContrato(oParam)
    Local jRet := JsonObject():New()
    Local cErro := ""
    If !Autorizado()
        Return Negado()
    EndIf
    cErro := U_XoCartCondErro(U_XoCartStatus(GetEnv("XOTVS_NO")), oParam["CONDICAO"])
    If Empty(cErro)
        cErro := U_XoCartGuarda(GetEnv("XOTVS_CARTEIRA"), oParam["CONDICAO"], oParam["SEGREDO"], oParam["NOME"])
    EndIf
    If !Empty(cErro)
        Return Erro(cErro)
    EndIf
    jRet["ok"] := .T.
    jRet["endereco"] := U_XoDono(oParam["CONDICAO"])
Return jRet

@Post("/api/propor")
User Function XoWPropor(oParam)
    Local jRet := JsonObject():New()
    Local aR := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    aR := U_XoCartPropoe(GetEnv("XOTVS_NO"), oParam["CONDICAO"], oParam["DESTINO"], oParam["VALOR"], oParam["ID"], oParam["QUANTIDADE"])
    If !Empty(aR[1])
        Return Erro(aR[1])
    EndIf
    jRet["ok"] := .T.
    jRet["proposta"] := aR[2]
Return jRet

// O que a proposta paga e quem ja assinou. "confere" volta em /api/assinar: so se assina o que foi mostrado.
@Post("/api/proposta")
User Function XoWProposta(oParam)
    Local jRet := JsonObject():New()
    Local cNo := GetEnv("XOTVS_NO")
    Local aProp := Nil
    Local cProva := ""
    Local cPaga := ""
    Local aAss := Nil
    Local aLista := {}
    Local jT := Nil
    Local nI := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    aProp := U_XoCartProposta(cNo, oParam["PROPOSTA"])
    If !Empty(aProp[1])
        Return Erro(aProp[1])
    EndIf
    For nI := 1 To Len(aProp[2][TX_SAI])
        If nI > 1
            cPaga += ","
        EndIf
        cPaga += aProp[2][TX_SAI][nI][S_END] + ":" + Num(aProp[2][TX_SAI][nI][S_VALOR])
    Next
    cProva := aProp[2][TX_ENT][1][E_ASS]
    aAss := U_XoCartAssinaram(cProva)
    For nI := 1 To Len(aAss)
        aAdd(aLista, aAss[nI][1])
    Next
    jRet["ok"] := .T.
    jRet["condicao"] := aProp[3]
    jRet["endereco"] := U_XoDono(aProp[3])
    jRet["confere"] := aProp[4]
    jRet["paga"] := cPaga
    jRet["taxa"] := aProp[5]
    jRet["assinaram"] := aLista
    jRet["alternativa"] := Val(Left(cProva, 1))
    If aProp[6] != Nil
        jT := JsonObject():New()
        jT["op"] := { "emitir", "transferir", "queimar" }[Val(aProp[6][K_OP])]
        jT["quantidade"] := Num(aProp[6][K_QTD])
        jT["id"] := aProp[6][K_REF]
        jT["destino"] := aProp[6][K_PARA]
        jRet["token"] := jT
        jRet["tokens"] := ListaTokens(U_XoCartTokens(cNo, jRet["endereco"])[2])
    EndIf
Return jRet

@Post("/api/assinar")
User Function XoWAssinar(oParam)
    Local jRet := JsonObject():New()
    Local cNo := GetEnv("XOTVS_NO")
    Local aProp := Nil
    Local aR := Nil
    If !Autorizado()
        Return Negado()
    EndIf
    aProp := U_XoCartProposta(cNo, oParam["PROPOSTA"])
    If !Empty(aProp[1])
        Return Erro(aProp[1])
    EndIf
    If ValType(oParam["CONFERE"]) != "C" .Or. !(oParam["CONFERE"] == aProp[4])
        Return Erro("confira")
    EndIf
    aR := U_XoCartAssina(cNo, GetEnv("XOTVS_CARTEIRA"), aProp, oParam["ALTERNATIVA"], oParam["SEGREDO"])
    jRet["ok"] := Empty(aR[1])
    jRet["erro"] := aR[1]
    jRet["proposta"] := aR[2]
    jRet["feitas"] := aR[3]
    jRet["precisa"] := aR[4]
    jRet["txid"] := aR[5]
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

Static Function ListaTokens(aT)
    Local aL := {}
    Local jT := Nil
    Local nI := Nil
    For nI := 1 To Len(aT)
        jT := JsonObject():New()
        jT["id"] := aT[nI][1]
        jT["simbolo"] := aT[nI][2]
        jT["casas"] := aT[nI][3]
        jT["quantidade"] := Num(aT[nI][4])
        jT["repetido"] := aT[nI][5]
        aAdd(aL, jT)
    Next
Return aL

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
        jRet := Erro(aR[1])
        If aR[1] == "tamanho" .And. Len(aR) > 2
            jRet["cabe"] := aR[3]
        ElseIf aR[1] == "partes"
            jRet["taxa"] := aR[3]
            jRet["partes"] := aR[4]
        ElseIf aR[1] == "parcial"
            jRet["valor"] := aR[3]
            jRet["enviadas"] := aR[4]
            jRet["motivo"] := aR[5]
            jRet["partes"] := aR[6]
        EndIf
        Return jRet
    EndIf
    jRet["ok"] := .T.
    jRet["txid"] := aR[2]
    If Len(aR) > 3
        jRet["partes"] := aR[4]
    EndIf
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
