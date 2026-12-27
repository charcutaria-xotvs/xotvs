// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - logica da carteira usada pela de terminal (carteira.prw) e pela do
// navegador (carteira_web.prw). Nenhuma funcao encerra o processo: erros voltam como codigo.
#include "nucleo.prw"
#include "tokens_formato.prw"

#define XO_MAX_DESTINOS 100
#define XO_MAX_TX       1000000  // bytes de uma tx que o no aceita (XO_MAX_CAND em xotvs.prw)
#define XO_MAX_PARTES   20       // txs num envio dividido: cada uma cheia ocupa um bloco
#define XO_ESPERA_USO   60       // blocos que uma saida gasta fica reservada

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
User Function XoCartEnvia(cNo, cNome, cDestino, cValor, cPartes)
    If !DestinoOk(cDestino)
        Return { "destino_invalido", "" }
    EndIf
    If ValType(cValor) != "C" .Or. !EhNum(cValor) .Or. Val(cValor) <= 0
        Return { "valor_invalido", "" }
    EndIf
Return U_XoCartManda(cNo, cNome, { { Val(cValor), cDestino } }, Partes(cPartes))

// Paga varios destinos numa transacao so. cPagamentos: "endereco:fatias,endereco:fatias" (ate
// XO_MAX_DESTINOS). Uma linha invalida recusa tudo. Mesmo retorno de XoCartEnvia.
User Function XoCartPaga(cNo, cNome, cPagamentos, cPartes)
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
Return U_XoCartManda(cNo, cNome, aFixas, Partes(cPartes))

// Quantas txs o dono aceitou; 0 = ainda nao perguntado.
Static Function Partes(cPartes)
    If ValType(cPartes) != "C" .Or. !EhNum(cPartes) .Or. Len(cPartes) > 3
        Return 0
    EndIf
Return Val(cPartes)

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

// Divide os pagamentos aFixas nas txs necessarias, com as saidas aU da maior para a menor: cada tx leva
// ate 1 MB, que e o que o no aceita, e paga no maximo o teto de taxa. Nenhuma saida entra em duas.
// { { aEntradas, aSaidas, taxa, valor pago, valor que caberia }, ... }, ou Nil se o saldo nao alcanca.
User Function XoCartReparte(aU, aFixas, nTaxa, cTroco)
    Local aPartes := {}
    Local nCusta := nTaxa * XO_TAM_ENT
    Local nResto := 0
    Local nFalta := aFixas[1][S_VALOR]
    Local nF := 1
    Local nU := 1
    Local nTam := 0
    Local nMax := 0
    Local aEnt := Nil
    Local aSai := Nil
    Local nPode := 0
    Local nPaga := 0
    Local nUsa := 0
    Local nV := 0
    Local nI := Nil
    For nI := 1 To Len(aFixas)
        nResto += aFixas[nI][S_VALOR]
    Next
    While nResto > 0
        nTam := (Len(aFixas) - nF + 3) * XO_TAM_SAI
        nMax := Int((XO_MAX_TX - nTam) / XO_TAM_ENT)
        If nTaxa > 0
            nMax := Min(nMax, Int((XO_TAXA_MAX - nTaxa * nTam) / nCusta))
        EndIf
        aEnt := {}
        nPode := 0 - nTaxa * nTam
        While nU <= Len(aU) .And. Len(aEnt) < nMax .And. nPode < nResto
            // Saida que nao paga a propria entrada so encareceria a tx.
            If aU[nU][3] > nCusta
                aAdd(aEnt, { aU[nU][1], aU[nU][2], "", "" })
                nPode += aU[nU][3] - nCusta
            EndIf
            nU++
        EndDo
        If nPode <= 0 .Or. (nPode < nResto .And. Len(aEnt) < nMax)
            Return Nil
        EndIf
        nPaga := Min(nPode, nResto)
        nResto -= nPaga
        nUsa := nPaga
        aSai := {}
        While nUsa > 0
            nV := Min(nUsa, nFalta)
            aAdd(aSai, { nV, aFixas[nF][S_END] })
            nUsa -= nV
            nFalta -= nV
            If nFalta == 0 .And. nF < Len(aFixas)
                nF++
                nFalta := aFixas[nF][S_VALOR]
            EndIf
        EndDo
        If nPode > nPaga
            aAdd(aSai, { nPode - nPaga, cTroco })
        EndIf
        aAdd(aPartes, { aEnt, aSai, nTaxa * (Len(aEnt) * XO_TAM_ENT + nTam), nPaga, nPode })
    EndDo
Return aPartes

// Monta, assina e envia as saidas aFixas ({ {nValor, cEndereco}, ... }) de cNome, nessa ordem, com o
// troco no fim. nAceita = quantas txs o dono aceitou; Nil = so pode ser uma (tokens, documentos).
//   { "", txids separados por virgula, taxa total, quantas }
//   { "partes", "", taxa total, quantas }     precisa de mais txs que as aceitas; nada foi enviado
//   { "tamanho", "", o maior valor que cabe }  nada foi enviado
//   { "parcial", txids, valor enviado, quantas sairam, erro da que falhou, quantas eram }
User Function XoCartManda(cNo, cNome, aFixas, nAceita)
    Local cEnd := U_XoEndereco(U_XoChavePub(cNome))
    Local aU := Nil
    Local aLivres := {}
    Local oUsadas := Nil
    Local aP := Nil
    Local aR := Nil
    Local oSt := Nil
    Local cIds := ""
    Local nTaxa := 0
    Local nPago := 0
    Local nCabe := 0
    Local nTeto := 1
    Local nI := Nil
    If Empty(U_XoChavePub(cNome))
        Return { "chave", "" }
    EndIf
    // A carteira nao tem XOTVS_REDE: assina para a rede do no (o id da tx depende dela).
    oSt := U_XoCartStatus(cNo)
    If oSt == Nil .Or. ValType(oSt["rede"]) != "C" .Or. Empty(oSt["rede"])
        Return { "no_indisponivel", "" }
    EndIf
    aU := U_XoCartUtxos(cNo, cEnd)
    If aU == Nil
        Return { "no_indisponivel", "" }
    EndIf
    oUsadas := Usadas(cEnd, oSt["altura"])
    For nI := 1 To Len(aU)
        If !oUsadas:HasProperty(aU[nI][1] + ":" + Num(aU[nI][2]))
            aAdd(aLivres, aU[nI])
        EndIf
    Next
    aP := U_XoCartReparte(U_XoCartMaiores(aLivres), aFixas, U_XoCartTaxa(oSt), cEnd)
    If aP == Nil
        If Len(aLivres) < Len(aU)
            Return { "duplo", "" }
        EndIf
        Return { "saldo_insuficiente", "" }
    EndIf
    If nAceita != Nil
        nTeto := XO_MAX_PARTES
    EndIf
    If Len(aP) > nTeto
        For nI := 1 To nTeto
            nCabe += aP[nI][5]
        Next
        Return { "tamanho", "", nCabe }
    EndIf
    For nI := 1 To Len(aP)
        nTaxa += aP[nI][3]
    Next
    If Len(aP) > 1 .And. nAceita < Len(aP)
        Return { "partes", "", nTaxa, Len(aP) }
    EndIf
    // Assina tudo antes de enviar: falha de chave nao deixa o pagamento pela metade.
    For nI := 1 To Len(aP)
        aAdd(aP[nI], U_XoAssina({ aP[nI][1], aP[nI][2], 0 }, cNome, oSt["rede"]))
    Next
    For nI := 1 To Len(aP)
        aR := U_XoCartPosta(cNo, aP[nI][6], oSt["rede"])
        If !Empty(aR[1])
            If nI == 1
                Return aR
            EndIf
            Return { "parcial", cIds, nPago, nI - 1, aR[1], Len(aP) }
        EndIf
        Usou(cEnd, aP[nI][1], oSt["altura"])
        nPago += aP[nI][4]
        If nI > 1
            cIds += ","
        EndIf
        cIds += aR[2]
    Next
Return { "", cIds, nTaxa, Len(aP) }

// Saidas ja gastas por esta carteira e ainda sem bloco: o no continua listando-as em /utxos, e gasta-las
// de novo faria o envio seguinte sumir depois de aceito. So na memoria deste processo; vencem em
// XO_ESPERA_USO blocos, para uma tx perdida nao prender moeda.
// ponytail: a carteira de terminal e um processo por envio, entao la continua valendo esperar o bloco.
Static Function Usadas(cEnd, nAltura)
    Local oU := JsonObject():New()
    Local oVale := JsonObject():New()
    Local aN := Nil
    Local nI := Nil
    If !Empty(GetGlbValue("XO_USADAS" + cEnd))
        oU:FromJson(GetGlbValue("XO_USADAS" + cEnd))
    EndIf
    aN := oU:GetNames()
    For nI := 1 To Len(aN)
        If oU[aN[nI]] + XO_ESPERA_USO > nAltura
            oVale[aN[nI]] := oU[aN[nI]]
        EndIf
    Next
Return oVale

Static Function Usou(cEnd, aEnt, nAltura)
    Local oU := Usadas(cEnd, nAltura)
    Local nI := Nil
    For nI := 1 To Len(aEnt)
        oU[aEnt[nI][1] + ":" + Num(aEnt[nI][2])] := nAltura
    Next
    PutGlbValue("XO_USADAS" + cEnd, oU:ToJson())
Return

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

// ---------------------------------------------------------------- condicoes (PROTOCOLO.md)

// "" se cCond e valida e a rede ja aceita condicoes: antes disso, moeda enviada a ela ficaria presa.
User Function XoCartCondErro(oSt, cCond)
    If U_XoCondLe(cCond) == Nil
        Return "condicao_invalida"
    EndIf
    If oSt == Nil
        Return "no_indisponivel"
    EndIf
    If ValType(oSt["condicoes"]) != "N" .Or. oSt["condicoes"] <= 0 .Or. oSt["altura"] + 1 < oSt["condicoes"]
        Return "condicoes_desligadas"
    EndIf
Return ""

// Pagamento ainda sem assinaturas saindo do endereco da condicao; o troco volta a ela. cValor: fatias ou
// "tudo". Com cToken, transfere cQtd dele (gasta 2 fatias). { codigo_de_erro, cProposta }.
User Function XoCartPropoe(cNo, cCond, cDestino, cValor, cToken, cQtd)
    Local oSt := U_XoCartStatus(cNo)
    Local cErro := U_XoCartCondErro(oSt, cCond)
    Local cDado := ""
    Local aAlts := U_XoCondLe(cCond)
    Local aU := Nil
    Local aT := Nil
    Local aP := Nil
    Local aSai := Nil
    Local nTaxa := 0
    Local nTam := 0
    Local nM := 0
    Local nTudo := 0
    Local nMax := 0
    Local nI := Nil
    If !Empty(cErro)
        Return { cErro, "" }
    EndIf
    If !DestinoOk(cDestino)
        Return { "destino_invalido", "" }
    EndIf
    If ValType(cToken) == "C" .And. !Empty(cToken)
        If ValType(cQtd) != "C" .Or. !EhNum(cQtd)
            Return { "quantidade_invalida", "" }
        EndIf
        cDado := U_XoTokDado(XO_TOK_TRANSFERIR, Val(cQtd), cToken)
        If Empty(cDado)
            Return { "token_invalido", "" }
        EndIf
        aT := U_XoCartTokens(cNo, U_XoDono(cCond))[2]
        If aScan(aT, {|x| x[1] == cToken .And. x[4] >= Val(cQtd) }) == 0
            Return { "saldo_token_insuficiente", "" }
        EndIf
        cValor := "2"
    EndIf
    If ValType(cValor) != "C" .Or. (!(cValor == "tudo") .And. (!EhNum(cValor) .Or. Val(cValor) <= 0))
        Return { "valor_invalido", "" }
    EndIf
    aU := U_XoCartUtxos(cNo, U_XoDono(cCond))
    If aU == Nil
        Return { "no_indisponivel", "" }
    EndIf
    aU := U_XoCartMaiores(aU)
    // Quem assina escolhe a alternativa depois: taxa pela que pede mais assinaturas.
    For nI := 1 To Len(aAlts)
        nM := Max(nM, aAlts[nI][C_M])
    Next
    nTaxa := U_XoCartTaxa(oSt)
    nTam := Len(cCond) + nM * XO_TAM_ENT + 150
    If cValor == "tudo"
        // Ate 900 KB e ate o teto de taxa por vez, que e o que o no aceita; sobrando, propor de novo.
        nMax := Int(900000 / nTam)
        If nTaxa > 0
            nMax := Min(nMax, Int((XO_TAXA_MAX - nTaxa * 4 * XO_TAM_SAI) / (nTaxa * nTam)))
        EndIf
        For nI := 1 To Min(Len(aU), nMax)
            nTudo += Max(0, aU[nI][3] - nTaxa * nTam)
        Next
        nTudo -= nTaxa * 4 * XO_TAM_SAI
        If nTudo <= 0
            Return { "saldo_insuficiente", "" }
        EndIf
        cValor := Num(nTudo)
    EndIf
    aP := U_XoPagamento(aU, {}, cDestino, Val(cValor), U_XoDono(cCond), nTaxa, 4 * XO_TAM_SAI, nTam)
    If aP == Nil
        Return { "saldo_insuficiente", "" }
    EndIf
    For nI := 1 To Len(aP[1])
        aP[1][nI][E_CHAVE] := cCond
    Next
    If !Empty(cDado)
        aSai := { { 1, cDado }, { 1, cDestino } }
        If Len(aP[2]) > 1
            aAdd(aSai, aP[2][2])
        EndIf
        aP[2] := aSai
    EndIf
Return { "", U_XoTxTexto({ aP[1], aP[2], 0 }) }

// O que a proposta faz, conferido no no: { codigo_de_erro, aTx, cCond, cId, nTaxa, comando de token ou Nil, status }.
User Function XoCartProposta(cNo, cTexto)
    Local oSt := U_XoCartStatus(cNo)
    Local aTx := Nil
    Local aU := Nil
    Local cCond := ""
    Local cErro := ""
    Local nTaxa := 0
    Local nPos := 0
    Local aAss := Nil
    Local cMsg := ""
    Local nI := Nil
    If ValType(cTexto) == "C"
        aTx := U_XoTxDeTexto(AllTrim(cTexto))
    EndIf
    If aTx == Nil .Or. Len(aTx[TX_ENT]) == 0
        Return { "proposta_invalida" }
    EndIf
    cCond := aTx[TX_ENT][1][E_CHAVE]
    cErro := U_XoCartCondErro(oSt, cCond)
    If !Empty(cErro)
        Return { cErro }
    EndIf
    aU := U_XoCartUtxos(cNo, U_XoDono(cCond))
    If aU == Nil
        Return { "no_indisponivel" }
    EndIf
    // A assinatura vale para a tx inteira: uma entrada estranha poderia ser moeda de quem assina.
    For nI := 1 To Len(aTx[TX_ENT])
        nPos := aScan(aU, {|x| x[1] == aTx[TX_ENT][nI][E_TXID] .And. x[2] == aTx[TX_ENT][nI][E_IDX] })
        If nPos == 0 .Or. !(aTx[TX_ENT][nI][E_CHAVE] == cCond) .Or. !(aTx[TX_ENT][nI][E_ASS] == aTx[TX_ENT][1][E_ASS])
            Return { "entrada_estranha" }
        EndIf
        nTaxa += aU[nPos][3]
    Next
    For nI := 1 To Len(aTx[TX_SAI])
        nTaxa -= aTx[TX_SAI][nI][S_VALOR]
    Next
    If nTaxa > XO_TAXA_MAX
        Return { "taxa" }
    EndIf
    // Saida de dado nao tem dono: o que passar de 1 fatia nela esta perdido, e a tela a mostra como comando de token.
    For nI := 1 To Len(aTx[TX_SAI])
        If U_XoTokEhDado(aTx[TX_SAI][nI][S_END]) .And. (aTx[TX_SAI][nI][S_VALOR] != 1 .Or. U_XoTokComando(aTx) == Nil)
            Return { "queima" }
        EndIf
    Next
    // Quem abre a proposta decide vendo quem ja assinou: assinatura forjada nao pode aparecer como de verdade.
    aAss := U_XoCartAssinaram(aTx[TX_ENT][1][E_ASS])
    If Len(aAss) > 0
        cMsg := U_XoCondMsg(U_XoTxId(aTx, oSt["rede"]), cCond, StrTokArr2(Left(aTx[TX_ENT][1][E_ASS], 70), "=", .T.)[1])
    EndIf
    For nI := 1 To Len(aAss)
        If !AssinaturaOk(Left(aAss[nI][2], XO_TAM_CHAVE), cMsg, SubStr(aAss[nI][2], XO_TAM_CHAVE + 1))
            Return { "assinatura" }
        EndIf
    Next
Return { "", aTx, cCond, U_XoTxId(aTx, oSt["rede"]), nTaxa, U_XoTokComando(aTx), oSt }

// Quem ja assinou: { { endereco, chave e assinatura }, ... }.
User Function XoCartAssinaram(cProva)
    Local aP := StrTokArr2(Left(cProva, 70), "=", .T.)
    Local aPares := {}
    Local nTam := XO_TAM_CHAVE + XO_TAM_ASS
    Local nI := Nil
    If Len(aP) < 3
        Return {}
    EndIf
    cProva := SubStr(cProva, Len(aP[1]) + Len(aP[2]) + 3)
    For nI := 1 To Len(cProva) Step nTam
        aAdd(aPares, { U_XoEndereco(SubStr(cProva, nI, XO_TAM_CHAVE)), SubStr(cProva, nI, nTam) })
    Next
Return aPares

// Assina a proposta aProp (de XoCartProposta) com a chave cNome e, com as assinaturas completas, envia.
// cAlt e cSegredo so valem na primeira assinatura. { codigo_de_erro, cProposta, nFeitas, nPrecisa, txid }:
// com cProposta preenchida, a assinatura foi feita mesmo que o envio tenha falhado.
User Function XoCartAssina(cNo, cNome, aProp, cAlt, cSegredo)
    Local aTx := aProp[2]
    Local cEnd := U_XoEndereco(U_XoChavePub(cNome))
    Local aAlts := U_XoCondLe(aProp[3])
    Local cProva := aTx[TX_ENT][1][E_ASS]
    Local aPares := Nil
    Local aP := Nil
    Local aAlt := Nil
    Local cErro := ""
    Local aR := Nil
    Local nI := Nil
    If Empty(U_XoChavePub(cNome))
        Return { "chave", "", 0, 0, "" }
    EndIf
    If Empty(cProva)
        If ValType(cAlt) != "C" .Or. Empty(cAlt)
            cAlt := "1"
        EndIf
        If ValType(cSegredo) != "C" .Or. Empty(cSegredo)
            cSegredo := "0"
        EndIf
        cProva := cAlt + "=" + cSegredo + "="
    EndIf
    aP := StrTokArr2(Left(cProva, 70), "=", .T.)
    If Len(aP) < 3 .Or. !EhNum(aP[1]) .Or. Val(aP[1]) < 1 .Or. Val(aP[1]) > Len(aAlts)
        Return { "alternativa_invalida", "", 0, 0, "" }
    EndIf
    aAlt := aAlts[Val(aP[1])]
    If aScan(aAlt[C_ENDS], cEnd) == 0
        Return { "fora_da_condicao", "", 0, 0, "" }
    EndIf
    aPares := U_XoCartAssinaram(cProva)
    If aScan(aPares, {|x| x[1] == cEnd }) == 0
        aAdd(aPares, { cEnd, U_XoChavePub(cNome) + PQCSign(cNome, U_XoCondMsg(aProp[4], aProp[3], aP[1])) })
    EndIf
    aPares := aSort(aPares, , , {|x, y| x[1] < y[1] })
    cProva := aP[1] + "=" + aP[2] + "="
    For nI := 1 To Len(aPares)
        cProva += aPares[nI][2]
    Next
    For nI := 1 To Len(aTx[TX_ENT])
        aTx[TX_ENT][nI][E_ASS] := cProva
    Next
    aR := { "", U_XoTxTexto(aTx), Len(aPares), aAlt[C_M], "" }
    If Len(aPares) < aAlt[C_M]
        Return aR
    EndIf
    cErro := U_XoCondErro(aProp[3], cProva, aProp[4], aProp[7]["altura"] + 1)
    If Empty(cErro)
        aP := U_XoCartPosta(cNo, aTx, aProp[7]["rede"])
        cErro := aP[1]
        aR[5] := aP[2]
    EndIf
    aR[1] := cErro
Return aR

// Contratos guardados ao lado da chave, para entrarem na mesma copia de seguranca: sem o texto da condicao
// ninguem gasta as moedas. Uma linha por contrato: condicao|segredo|nome. { { cond, segredo, nome }, ... }.
User Function XoCartContratos(cNome)
    Local aL := StrTokArr2(StrTran(MemoRead(ArqContratos(cNome)), Chr(13), ""), Chr(10), .T.)
    Local aC := {}
    Local aP := Nil
    Local nI := Nil
    For nI := 1 To Len(aL)
        aP := StrTokArr2(aL[nI], "|", .T.)
        If Len(aP) == 3 .And. U_XoCondLe(aP[1]) != Nil
            aAdd(aC, aP)
        EndIf
    Next
Return aC

// Guarda ou renomeia. cSegredo "" mantem o que ja havia. Devolve codigo de erro ou "".
User Function XoCartGuarda(cNome, cCond, cSegredo, cTitulo)
    Local cErro := ""
    Local nI := 0
    // Le, muda e grava o arquivo inteiro: dois ao mesmo tempo (duas abas) apagariam o contrato um do outro.
    While !LockByName("xotvs-contratos")
        nI++
        If nI > 100
            Return "arquivo"
        EndIf
        Sleep(50)
    EndDo
    cErro := Guarda(cNome, cCond, cSegredo, cTitulo)
    UnLockByName("xotvs-contratos")
Return cErro

Static Function Guarda(cNome, cCond, cSegredo, cTitulo)
    Local cArq := ArqContratos(cNome)
    Local cAntes := MemoRead(cArq)
    Local aC := U_XoCartContratos(cNome)
    Local cTexto := ""
    Local nPos := 0
    Local nI := Nil
    If U_XoCondLe(cCond) == Nil
        Return "condicao_invalida"
    EndIf
    If ValType(cTitulo) != "C" .Or. Empty(cTitulo) .Or. Len(cTitulo) > 120 .Or. "|" $ cTitulo .Or. Chr(10) $ cTitulo .Or. Chr(13) $ cTitulo
        Return "nome_invalido"
    EndIf
    If ValType(cSegredo) != "C"
        cSegredo := ""
    EndIf
    If !Empty(cSegredo) .And. !EhHex64(cSegredo)
        Return "segredo"
    EndIf
    nPos := aScan(aC, {|x| x[1] == cCond })
    If nPos == 0
        aAdd(aC, { cCond, cSegredo, cTitulo })
    Else
        aC[nPos][3] := cTitulo
        If !Empty(cSegredo)
            aC[nPos][2] := cSegredo
        EndIf
    EndIf
    For nI := 1 To Len(aC)
        cTexto += aC[nI][1] + "|" + aC[nI][2] + "|" + aC[nI][3] + Chr(10)
    Next
    If (!Empty(cAntes) .And. !MemoWrite(cArq + ".antes", cAntes)) .Or. !MemoWrite(cArq, cTexto) .Or. !(MemoRead(cArq) == cTexto)
        Return "arquivo"
    EndIf
Return ""

Static Function ArqContratos(cNome)
Return GetEnv("HOME") + "/.advpp/keys/" + cNome + ".contratos.txt"

// Endereco de verdade: um "endereco" que e comando de token faria quem paga mover ou queimar
// os proprios tokens.
Static Function DestinoOk(cDestino)
Return ValType(cDestino) == "C" .And. EhHex64(cDestino) .And. !U_XoTokEhDado(cDestino)
