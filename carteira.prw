// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira. Parametros por ambiente:
//   XOTVS_ACAO      gerar | endereco | saldo | enviar
//   XOTVS_CARTEIRA  nome da chave em ~/.advpp/keys
//   XOTVS_NO        no: host:porta ou https://host (saldo, enviar)
//   XOTVS_DESTINO   endereco de destino (enviar)
//   XOTVS_VALOR     valor em fatias, 1 XOTVS = 100000000 (enviar)
// Senha da chave: <NOME>_PQ_PASS ou ADVPP_PQ_PASS.
// Saida: uma linha chave=valor; em erro, erro=<codigo> e codigo de saida 1.
#include "nucleo.prw"

User Function Carteira()
    Local cAcao := GetEnv("XOTVS_ACAO")
    Local cNome := GetEnv("XOTVS_CARTEIRA")
    Local cNo := GetEnv("XOTVS_NO")
    Local cEnd := ""
    Local aU := Nil
    If Empty(cNome)
        Erro("carteira")
    EndIf
    If cAcao == "gerar"
        If !Empty(U_XoChavePub(cNome))
            Erro("chave_existe")
        EndIf
        If !PQCKeyGen(XO_ALGORITMO, cNome)
            Erro("chave")
        EndIf
    ElseIf !(cAcao $ "endereco|saldo|enviar")
        Erro("acao")
    EndIf
    cEnd := U_XoEndereco(U_XoChavePub(cNome))
    If Empty(U_XoChavePub(cNome))
        Erro("chave")
    EndIf
    If cAcao == "gerar" .Or. cAcao == "endereco"
        ConOut("endereco=" + cEnd)
        Return
    EndIf
    aU := Utxos(cNo, cEnd)
    If cAcao == "saldo"
        ConOut("saldo=" + Num(SomaU(aU)))
        ConOut("confirmado=" + Num(Confirmado(aU, AlturaDo(cNo))))
        Return
    EndIf
    Envia(cNo, cNome, cEnd, aU, GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"))
Return

Static Function Envia(cNo, cNome, cEnd, aU, cDestino, cValor)
    Local nValor := 0
    Local nJunto := 0
    Local aEnt := {}
    Local aSai := {}
    Local aTx := Nil
    Local oJ := JsonObject():New()
    Local nI := Nil
    If !EhHex64(cDestino)
        Erro("destino_invalido")
    EndIf
    If !EhNum(cValor) .Or. Val(cValor) <= 0
        Erro("valor_invalido")
    EndIf
    nValor := Val(cValor)
    For nI := 1 To Len(aU)
        If nJunto >= nValor
            Exit
        EndIf
        aAdd(aEnt, { aU[nI][1], aU[nI][2], "", "" })
        nJunto += aU[nI][3]
    Next
    If nJunto < nValor
        Erro("saldo_insuficiente")
    EndIf
    aAdd(aSai, { nValor, cDestino })
    If nJunto > nValor
        aAdd(aSai, { nJunto - nValor, cEnd })
    EndIf
    aTx := U_XoAssina({ aEnt, aSai, 0 }, cNome)
    If FWHttpPost(U_XoUrl(cNo) + "/tx", '{"tx":"' + U_XoTxTexto(aTx) + '"}', "application/json") != 200
        Erro("no_indisponivel")
    EndIf
    oJ:FromJson(FWHttpBody())
    If oJ["ok"] != .T.
        Erro(cValToChar(oJ["erro"]))
    EndIf
    ConOut("enviado=" + U_XoTxId(aTx))
Return

// { { cTxid, nIndice, nValor }, ... } de cEnd segundo o no.
Static Function Utxos(cNo, cEnd)
    Local oJ := JsonObject():New()
    Local aU := {}
    Local aIt := Nil
    Local aP := Nil
    Local nI := Nil
    If FWHttpGet(U_XoUrl(cNo) + "/utxos/" + cEnd) != 200
        Erro("no_indisponivel")
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["utxos"]) != "C"
        Erro("no_indisponivel")
    EndIf
    If Empty(oJ["utxos"])
        Return {}
    EndIf
    aIt := StrTokArr2(oJ["utxos"], ",", .T.)
    For nI := 1 To Len(aIt)
        aP := StrTokArr2(aIt[nI], ":", .T.)
        If Len(aP) < 4
            Erro("no_indisponivel")
        EndIf
        aAdd(aU, { aP[1], Val(aP[2]), Val(aP[3]), Val(aP[4]) })
    Next
Return aU

// Soma das saidas com pelo menos XO_CONFIRMACOES blocos (o da propria saida conta como 1).
Static Function Confirmado(aU, nTopo)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        If nTopo - aU[nI][4] + 1 >= XO_CONFIRMACOES
            nS += aU[nI][3]
        EndIf
    Next
Return nS

Static Function AlturaDo(cNo)
    Local oJ := JsonObject():New()
    If FWHttpGet(U_XoUrl(cNo) + "/status") != 200
        Erro("no_indisponivel")
    EndIf
    oJ:FromJson(FWHttpBody())
    If ValType(oJ["altura"]) != "N"
        Erro("no_indisponivel")
    EndIf
Return oJ["altura"]

Static Function SomaU(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS

Static Function Erro(cCodigo)
    ConOut("erro=" + cCodigo)
    UserException(cCodigo)
Return
