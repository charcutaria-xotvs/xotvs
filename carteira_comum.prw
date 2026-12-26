// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - logica da carteira usada pela de terminal (carteira.prw) e pela do
// navegador (carteira_web.prw). Nenhuma funcao encerra o processo: erros voltam como codigo.
#include "nucleo.prw"
#include "tokens_formato.prw"

#define XO_MAX_DESTINOS 100

// { {txid, indice, valor, altura}, ... } de cEnd segundo o no, ou Nil se o no nao respondeu.
User Function XoCartUtxos(cNo, cEnd)
    Local oJ := JsonObject():New()
    Local aU := {}
    Local aIt := Nil
    Local aP := Nil
    Local nI := Nil
    If FWHttpGet(U_XoUrl(cNo) + "/utxos/" + cEnd) != 200
        Return Nil
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["utxos"]) != "C"
        Return Nil
    EndIf
    If Empty(oJ["utxos"])
        Return {}
    EndIf
    aIt := StrTokArr2(oJ["utxos"], ",", .T.)
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], ":", .T.)
        If Len(aP) < 4
            Return Nil
        EndIf
        aAdd(aU, { aP[1], Val(aP[2]), Val(aP[3]), Val(aP[4]) })
    Next
Return aU

// /status do no (JsonObject) ou Nil.
User Function XoCartStatus(cNo)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cNo) + "/status") != 200
        Return Nil
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["altura"]) != "N"
        Return Nil
    EndIf
Return oJ

// Fatias por byte que o no pede agora; 0 se a taxa ainda nao vale (ou no de antes da 2.3.1).
User Function XoCartTaxa(oSt)
    If ValType(oSt["taxa"]) != "N"
        Return 0
    EndIf
Return Max(0, Int(oSt["taxa"]))

User Function XoCartSoma(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS

// Soma das saidas com pelo menos XO_CONFIRMACOES blocos (o da propria saida conta como 1) ou ja seladas.
User Function XoCartConfirmado(aU, oSt)
    Local nTopo := oSt["altura"]
    Local nSelado := -1
    Local nS := 0
    Local nI := Nil
    If ValType(oSt["selado"]) == "N"
        nSelado := oSt["selado"]
    EndIf
    For nI := 1 To Len(aU)
        If nTopo - aU[nI][4] + 1 >= XO_CONFIRMACOES .Or. aU[nI][4] <= nSelado
            nS += aU[nI][3]
        EndIf
    Next
Return nS

// Paga cValor fatias (texto so de digitos) de cNome para cDestino pelo no cNo.
// Devolve { "", txid } ou { codigo_de_erro, "" }.
User Function XoCartEnvia(cNo, cNome, cDestino, cValor)
    If !DestinoOk(cDestino)
        Return { "destino_invalido", "" }
    EndIf
    If ValType(cValor) != "C" .Or. !EhNum(cValor) .Or. Val(cValor) <= 0
        Return { "valor_invalido", "" }
    EndIf
Return U_XoCartManda(cNo, cNome, { { Val(cValor), cDestino } })

// Paga varios destinos numa transacao so. cPagamentos: "endereco:fatias,endereco:fatias" (ate
// XO_MAX_DESTINOS). Uma linha invalida recusa tudo. Mesmo retorno de XoCartEnvia.
User Function XoCartPaga(cNo, cNome, cPagamentos)
    Local aFixas := {}
    Local aL := Nil
    Local aP := Nil
    Local nTotal := 0
    Local nI := Nil
    If ValType(cPagamentos) != "C" .Or. Empty(cPagamentos) .Or. Len(cPagamentos) > XO_MAX_DESTINOS * 81
        Return { "pagamentos_invalidos", "" }
    EndIf
    aL := StrTokArr2(cPagamentos, ",", .T.)
    If Len(aL) > XO_MAX_DESTINOS
        Return { "pagamentos_invalidos", "" }
    EndIf
    For nI := 1 To Len(aL)
        aP := StrTokArr2(aL[nI], ":", .T.)
        If Len(aP) != 2
            Return { "pagamentos_invalidos", "" }
        EndIf
        If !DestinoOk(aP[1])
            Return { "destino_invalido", "" }
        EndIf
        If !EhNum(aP[2]) .Or. Len(aP[2]) > 15 .Or. Val(aP[2]) <= 0
            Return { "valor_invalido", "" }
        EndIf
        nTotal += Val(aP[2])
        aAdd(aFixas, { Val(aP[2]), aP[1] })
    Next
    If nTotal > 999999999999999
        Return { "valor_invalido", "" }
    EndIf
Return U_XoCartManda(cNo, cNome, aFixas)

// Registro de documento (DOCUMENTOS.md): o mais antigo pagamento a cHash, o SHA-256 do arquivo.
// { "", { cTxid, nAltura, cTimestamp, nConfirmacoes } }, { "", Nil } sem registro, ou { erro, Nil }.
User Function XoCartDocumento(cNo, cHash)
    Local aU := Nil
    Local oSt := Nil
    Local oJ := JsonObject():New()
    Local aB := Nil
    Local nMin := 1
    Local nI := Nil
    If !DestinoOk(cHash)
        Return { "documento_invalido", Nil }
    EndIf
    aU := U_XoCartUtxos(cNo, cHash)
    oSt := U_XoCartStatus(cNo)
    If aU == Nil .Or. oSt == Nil
        Return { "no_indisponivel", Nil }
    EndIf
    If Len(aU) == 0
        Return { "", Nil }
    EndIf
    For nI := 2 To Len(aU)
        If aU[nI][4] < aU[nMin][4]
            nMin := nI
        EndIf
    Next
    If FWHttpGet(U_XoUrl(cNo) + "/bloco/" + Num(aU[nMin][4])) != 200
        Return { "no_indisponivel", Nil }
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["bloco"]) != "C"
        Return { "no_indisponivel", Nil }
    EndIf
    aB := StrTokArr2(Left(oJ["bloco"], 400), "|", .T.)
    If Len(aB) < 3 .Or. Len(aB[3]) != 14 .Or. !EhNum(aB[3])
        Return { "no_indisponivel", Nil }
    EndIf
Return { "", { aU[nMin][1], aU[nMin][4], aB[3], oSt["altura"] - aU[nMin][4] + 1 } }

// As saidas da maior para a menor. Cada entrada custa ~7 KB na tx: juntar centenas de saidas de
// 1 fatia (vem uma em cada token recebido) passaria do limite de tamanho.
User Function XoCartMaiores(aU)
Return aSort(aU, , , {|x, y| x[3] > y[3] })

// Monta, assina e envia uma tx de cNome com as saidas aFixas ({ {nValor, cEndereco}, ... }),
// nessa ordem, e o troco no fim. Mesmo retorno de XoCartEnvia, mais a taxa paga.
User Function XoCartManda(cNo, cNome, aFixas)
    Local aR := Nil
    Local nTaxa := 0
    Local nTam := (Len(aFixas) + 2) * XO_TAM_SAI
    Local cEnd := U_XoEndereco(U_XoChavePub(cNome))
    Local aU := Nil
    Local aP := Nil
    Local aSai := {}
    Local oSt := Nil
    Local cRede := ""
    Local nTotal := 0
    Local nI := Nil
    If Empty(U_XoChavePub(cNome))
        Return { "chave", "" }
    EndIf
    // A carteira nao tem XOTVS_REDE: assina para a rede do no (o id da tx depende dela).
    oSt := U_XoCartStatus(cNo)
    If oSt == Nil .Or. ValType(oSt["rede"]) != "C" .Or. Empty(oSt["rede"])
        Return { "no_indisponivel", "" }
    EndIf
    cRede := oSt["rede"]
    aU := U_XoCartUtxos(cNo, cEnd)
    If aU == Nil
        Return { "no_indisponivel", "" }
    EndIf
    For nI := 1 To Len(aFixas)
        nTotal += aFixas[nI][S_VALOR]
        aAdd(aSai, aFixas[nI])
    Next
    nTaxa := U_XoCartTaxa(oSt)
    aP := U_XoPagamento(U_XoCartMaiores(aU), {}, aFixas[1][S_END], nTotal, cEnd, nTaxa, nTam)
    If aP == Nil
        Return { "saldo_insuficiente", "" }
    EndIf
    // XoPagamento devolve o total numa saida so e, se houver, o troco na segunda.
    If Len(aP[2]) > 1
        aAdd(aSai, aP[2][2])
    EndIf
    aR := U_XoCartPosta(cNo, U_XoAssina({ aP[1], aSai, 0 }, cNome, cRede), cRede)
    aAdd(aR, nTaxa * (Len(aP[1]) * XO_TAM_ENT + nTam))
Return aR

// Entrega a tx assinada ao no: { codigo_de_erro, txid }.
User Function XoCartPosta(cNo, aTx, cRede)
    Local oJ := JsonObject():New()
    If FWHttpPost(U_XoUrl(cNo) + "/tx", '{"tx":"' + U_XoTxTexto(aTx) + '"}', "application/json") != 200
        Return { "no_indisponivel", "" }
    EndIf
    oJ:FromJson(FWHttpBody())
    If oJ["ok"] != .T.
        Return { cValToChar(oJ["erro"]), "" }
    EndIf
Return { "", U_XoTxId(aTx, cRede) }

// { "", { { cToken, cSimbolo, nCasas, nQuantidade, lRepetido }, ... } } de cEnd, ou { codigo_de_erro, {} }.
User Function XoCartTokens(cNo, cEnd)
    Local oJ := JsonObject():New()
    Local aS := {}
    Local aIt := Nil
    Local aP := Nil
    Local nI := Nil
    If FWHttpGet(U_XoUrl(cNo) + "/tokens/saldo/" + cEnd) != 200
        Return { "no_indisponivel", {} }
    EndIf
    // No anterior a 2.1.0 responde outra coisa (404 ou a pagina do explorador).
    If Left(AllTrim(FWHttpBody()), 1) != "{"
        Return { "sem_tokens", {} }
    EndIf
    oJ:FromJson(FWHttpBody())
    If oJ["ok"] != .T. .Or. ValType(oJ["tokens"]) != "C"
        If ValType(oJ["erro"]) == "C"
            Return { oJ["erro"], {} }
        EndIf
        Return { "sem_tokens", {} }
    EndIf
    If Empty(oJ["tokens"])
        Return { "", {} }
    EndIf
    aIt := StrTokArr2(oJ["tokens"], ",", .T.)
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], ":", .T.)
        If Len(aP) != 4 .Or. !EhNum(aP[3]) .Or. !EhNum(aP[4])
            Return { "no_indisponivel", {} }
        EndIf
        aAdd(aS, { aP[1], aP[2], Val(aP[3]), Val(aP[4]), ValType(oJ["repetidos"]) == "C" .And. aP[1] $ oJ["repetidos"] })
    Next
Return { "", aS }

// Envia o comando cOp (XO_TOK_*) de cQtd unidades (texto so de digitos). cRef: U_XoTokRef na
// emissao, id do token nas outras. A emissao vai para a propria carteira; a queima ignora
// cDestino. Mesmo retorno de XoCartEnvia.
User Function XoCartToken(cNo, cNome, cOp, cQtd, cRef, cDestino)
    Local cEnd := U_XoEndereco(U_XoChavePub(cNome))
    Local aT := Nil
    Local cDado := ""
    Local nTem := 0
    Local nI := Nil
    If ValType(cQtd) != "C" .Or. !EhNum(cQtd) .Or. Val(cQtd) <= 0
        Return { "quantidade_invalida", "" }
    EndIf
    cDado := U_XoTokDado(cOp, Val(cQtd), cRef)
    If Empty(cDado)
        If cOp == XO_TOK_EMITIR
            Return { "simbolo_invalido", "" }
        EndIf
        Return { "token_invalido", "" }
    EndIf
    If cOp == XO_TOK_EMITIR
        cDestino := cEnd
    ElseIf cOp == XO_TOK_TRANSFERIR .And. !DestinoOk(cDestino)
        Return { "destino_invalido", "" }
    EndIf
    aT := U_XoCartTokens(cNo, cEnd)
    If !Empty(aT[1])
        Return { aT[1], "" }
    EndIf
    If cOp != XO_TOK_EMITIR
        For nI := 1 To Len(aT[2])
            If aT[2][nI][1] == cRef
                nTem := aT[2][nI][4]
            EndIf
        Next
        If nTem < Val(cQtd)
            Return { "saldo_token_insuficiente", "" }
        EndIf
    EndIf
    If cOp == XO_TOK_QUEIMAR
        Return U_XoCartManda(cNo, cNome, { { 1, cDado } })
    EndIf
Return U_XoCartManda(cNo, cNome, { { 1, cDado }, { 1, cDestino } })

// Endereco de verdade: um "endereco" que e comando de token faria quem paga mover ou queimar
// os proprios tokens.
Static Function DestinoOk(cDestino)
Return ValType(cDestino) == "C" .And. EhHex64(cDestino) .And. !U_XoTokEhDado(cDestino)
