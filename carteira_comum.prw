// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - logica da carteira usada pela de terminal (carteira.prw) e pela do
// navegador (carteira_web.prw). Nenhuma funcao encerra o processo: erros voltam como codigo.
#include "nucleo.prw"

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

User Function XoCartSoma(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS

// Soma das saidas com pelo menos XO_CONFIRMACOES blocos (o da propria saida conta como 1).
User Function XoCartConfirmado(aU, nTopo)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        If nTopo - aU[nI][4] + 1 >= XO_CONFIRMACOES
            nS += aU[nI][3]
        EndIf
    Next
Return nS

// Paga cValor fatias (texto so de digitos) de cNome para cDestino pelo no cNo.
// Devolve { "", txid } ou { codigo_de_erro, "" }.
User Function XoCartEnvia(cNo, cNome, cDestino, cValor)
    Local cEnd := U_XoEndereco(U_XoChavePub(cNome))
    Local aU := Nil
    Local aP := Nil
    Local aTx := Nil
    Local oJ := JsonObject():New()
    Local oSt := Nil
    Local cRede := ""
    If ValType(cDestino) != "C" .Or. !EhHex64(cDestino)
        Return { "destino_invalido", "" }
    EndIf
    If ValType(cValor) != "C" .Or. !EhNum(cValor) .Or. Val(cValor) <= 0
        Return { "valor_invalido", "" }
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
    aP := U_XoPagamento(aU, {}, cDestino, Val(cValor), cEnd)
    If aP == Nil
        Return { "saldo_insuficiente", "" }
    EndIf
    aTx := U_XoAssina({ aP[1], aP[2], 0 }, cNome, cRede)
    If FWHttpPost(U_XoUrl(cNo) + "/tx", '{"tx":"' + U_XoTxTexto(aTx) + '"}', "application/json") != 200
        Return { "no_indisponivel", "" }
    EndIf
    oJ:FromJson(FWHttpBody())
    If oJ["ok"] != .T.
        Return { cValToChar(oJ["erro"]), "" }
    EndIf
Return { "", U_XoTxId(aTx, cRede) }
