// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira de terminal. Parametros por ambiente:
//   XOTVS_ACAO      gerar | endereco | saldo | enviar | pagar | documento | registrar |
//                   tokens | emitir | transferir | queimar | condicao | propor | assinar
//   XOTVS_CARTEIRA  nome da chave em ~/.advpp/keys
//   XOTVS_NO        no: host:porta ou https://host (todas menos gerar e endereco)
//   XOTVS_DESTINO   endereco de destino (enviar, transferir)
//   XOTVS_VALOR     valor em fatias, 1 XOTVS = 100000000 (enviar)
//   XOTVS_PAGAMENTOS  <endereco>:<fatias>,<endereco>:<fatias>,... ate 100 (pagar)
//   XOTVS_HASH      SHA-256 do arquivo, 64 hex minusculos (documento: confere; registrar: grava)
// Tokens (TOKENS.md):
//   XOTVS_ID_TOKEN    id do token, 36 hex (transferir, queimar)
//   XOTVS_QUANTIDADE  na menor unidade do token (emitir, transferir, queimar)
//   XOTVS_SIMBOLO     3 a 12 caracteres A-Z e 0-9 (emitir)
//   XOTVS_CASAS       casas decimais, 0 a 8, padrao 0 (emitir)
// Condicoes (PROTOCOLO.md, exemplos no README):
//   XOTVS_CONDICAO    texto da condicao (condicao: mostra endereco e tokens; propor)
//   XOTVS_ARQUIVO     arquivo da proposta (propor: cria; assinar: le e regrava)
//   XOTVS_CONFERE     codigo mostrado por assinar, repetido por quem conferiu (assinar)
//   XOTVS_ALTERNATIVA, XOTVS_SEGREDO   so na primeira assinatura (assinar)
//   propor com XOTVS_ID_TOKEN e XOTVS_QUANTIDADE move tokens da condicao em vez de XOTVS_VALOR
// Senha da chave: <NOME>_PQ_PASS ou ADVPP_PQ_PASS.
// Saida: linhas chave=valor; em erro, erro=<codigo> e codigo de saida 1.
// Carteira no navegador: sh carteira.sh
#include "carteira_comum.prw"

User Function Carteira()
    Local cAcao := GetEnv("XOTVS_ACAO")
    Local cNome := GetEnv("XOTVS_CARTEIRA")
    Local cNo := GetEnv("XOTVS_NO")
    Local cEnd := ""
    Local aU := Nil
    Local oSt := Nil
    Local aR := Nil
    Local nI := Nil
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
    ElseIf aScan({ "endereco", "saldo", "enviar", "pagar", "documento", "registrar", "tokens", "emitir", "transferir", "queimar", "condicao", "propor", "assinar" }, cAcao) == 0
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
    If cAcao == "saldo"
        aU := U_XoCartUtxos(cNo, cEnd)
        oSt := U_XoCartStatus(cNo)
        If aU == Nil .Or. oSt == Nil
            Erro("no_indisponivel")
        EndIf
        ConOut("saldo=" + Num(U_XoCartSoma(aU)))
        ConOut("confirmado=" + Num(U_XoCartConfirmado(aU, oSt)))
        Return
    EndIf
    If cAcao == "condicao"
        cEnd := U_XoDono(CondOk(cNo, GetEnv("XOTVS_CONDICAO")))
        ConOut("endereco_condicao=" + cEnd)
        MostraTokens(U_XoCartTokens(cNo, cEnd)[2])
        Return
    EndIf
    If cAcao == "propor"
        Propoe(cNo, CondOk(cNo, GetEnv("XOTVS_CONDICAO")), GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"))
        Return
    EndIf
    If cAcao == "assinar"
        AssinaCond(cNo, cNome, cEnd)
        Return
    EndIf
    If cAcao == "documento"
        aR := U_XoCartDocumento(cNo, GetEnv("XOTVS_HASH"))
        If !Empty(aR[1])
            Erro(aR[1])
        EndIf
        If aR[2] == Nil
            Erro("sem_registro")
        EndIf
        ConOut("txid=" + aR[2][1])
        ConOut("altura=" + Num(aR[2][2]))
        ConOut("horario=" + aR[2][3])
        ConOut("confirmacoes=" + Num(aR[2][4]))
        Return
    EndIf
    If cAcao == "tokens"
        aR := U_XoCartTokens(cNo, cEnd)
        If !Empty(aR[1])
            Erro(aR[1])
        EndIf
        MostraTokens(aR[2])
        Return
    EndIf
    If cAcao == "emitir"
        aR := U_XoCartToken(cNo, cNome, XO_TOK_EMITIR, GetEnv("XOTVS_QUANTIDADE"), U_XoTokRef(GetEnv("XOTVS_SIMBOLO"), Casas()), "")
    ElseIf cAcao == "transferir"
        aR := U_XoCartToken(cNo, cNome, XO_TOK_TRANSFERIR, GetEnv("XOTVS_QUANTIDADE"), GetEnv("XOTVS_ID_TOKEN"), GetEnv("XOTVS_DESTINO"))
    ElseIf cAcao == "queimar"
        aR := U_XoCartToken(cNo, cNome, XO_TOK_QUEIMAR, GetEnv("XOTVS_QUANTIDADE"), GetEnv("XOTVS_ID_TOKEN"), "")
    ElseIf cAcao == "pagar"
        aR := U_XoCartPaga(cNo, cNome, GetEnv("XOTVS_PAGAMENTOS"))
    ElseIf cAcao == "registrar"
        aR := U_XoCartEnvia(cNo, cNome, GetEnv("XOTVS_HASH"), "1")
    Else
        aR := U_XoCartEnvia(cNo, cNome, GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"))
    EndIf
    If !Empty(aR[1])
        Erro(aR[1])
    EndIf
    ConOut("enviado=" + aR[2])
    If Len(aR) > 2 .And. aR[3] > 0
        ConOut("taxa=" + Num(aR[3]))
    EndIf
    If cAcao == "emitir"
        ConOut("id_token=" + U_XoTokId(aR[2]))
    EndIf
Return

Static Function MostraTokens(aT)
    Local nI := Nil
    For nI := 1 To Len(aT)
        ConOut("token=" + aT[nI][1] + ":" + aT[nI][2] + ":" + Num(aT[nI][3]) + ":" + Num(aT[nI][4]))
    Next
Return

// Devolve cCond se for valida e a rede ja aceitar condicoes: antes disso, moeda enviada a ela ficaria presa.
Static Function CondOk(cNo, cCond)
    Local oSt := U_XoCartStatus(cNo)
    If U_XoCondLe(cCond) == Nil
        Erro("condicao_invalida")
    EndIf
    If oSt == Nil
        Erro("no_indisponivel")
    EndIf
    If ValType(oSt["condicoes"]) != "N" .Or. oSt["condicoes"] <= 0 .Or. oSt["altura"] + 1 < oSt["condicoes"]
        Erro("condicoes_desligadas")
    EndIf
Return cCond

// Grava em XOTVS_ARQUIVO um pagamento sem assinaturas saindo do endereco da condicao; o troco volta a ela.
// Com XOTVS_ID_TOKEN, transfere tokens dela (gasta 2 fatias, como na carteira comum).
Static Function Propoe(cNo, cCond, cDestino, cValor)
    Local aU := U_XoCartUtxos(cNo, U_XoDono(cCond))
    Local cToken := GetEnv("XOTVS_ID_TOKEN")
    Local cQtd := GetEnv("XOTVS_QUANTIDADE")
    Local cDado := ""
    Local aSai := Nil
    Local aT := Nil
    Local aP := Nil
    Local oSt := U_XoCartStatus(cNo)
    Local aAlts := U_XoCondLe(cCond)
    Local nM := 0
    Local nI := Nil
    If !DestinoOk(cDestino)
        Erro("destino_invalido")
    EndIf
    If !Empty(cToken)
        If !EhNum(cQtd)
            Erro("quantidade_invalida")
        EndIf
        cDado := U_XoTokDado(XO_TOK_TRANSFERIR, Val(cQtd), cToken)
        If Empty(cDado)
            Erro("token_invalido")
        EndIf
        aT := U_XoCartTokens(cNo, U_XoDono(cCond))[2]
        If aScan(aT, {|x| x[1] == cToken .And. x[4] >= Val(cQtd) }) == 0
            Erro("saldo_token_insuficiente")
        EndIf
        cValor := "2"
    EndIf
    If !EhNum(cValor) .Or. Val(cValor) <= 0
        Erro("valor_invalido")
    EndIf
    If aU == Nil .Or. oSt == Nil
        Erro("no_indisponivel")
    EndIf
    // Quem assina escolhe a alternativa depois: taxa pela que pede mais assinaturas.
    For nI := 1 To Len(aAlts)
        nM := Max(nM, aAlts[nI][C_M])
    Next
    aP := U_XoPagamento(U_XoCartMaiores(aU), {}, cDestino, Val(cValor), U_XoDono(cCond), U_XoCartTaxa(oSt), 4 * XO_TAM_SAI, ;
        Len(cCond) + nM * XO_TAM_ENT + 150)
    If aP == Nil
        Erro("saldo_insuficiente")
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
    If !MemoWrite(GetEnv("XOTVS_ARQUIVO"), U_XoTxTexto({ aP[1], aP[2], 0 }))
        Erro("arquivo")
    EndIf
    ConOut("proposta=" + GetEnv("XOTVS_ARQUIVO"))
Return

// Mostra a proposta e, com XOTVS_CONFERE = id mostrado, assina; com as assinaturas completas, envia.
Static Function AssinaCond(cNo, cNome, cEnd)
    Local cArq := GetEnv("XOTVS_ARQUIVO")
    Local aTx := U_XoTxDeTexto(AllTrim(MemoRead(cArq)))
    Local oSt := U_XoCartStatus(cNo)
    Local aU := Nil
    Local cCond := ""
    Local cId := ""
    Local cProva := ""
    Local aAlts := Nil
    Local aP := Nil
    Local aPares := {}
    Local nAlt := 0
    Local nTam := XO_TAM_CHAVE + XO_TAM_ASS
    Local nTaxa := 0
    Local cErro := ""
    Local aR := Nil
    Local nI := Nil
    If aTx == Nil .Or. Len(aTx[TX_ENT]) == 0
        Erro("proposta_invalida")
    EndIf
    cCond := CondOk(cNo, aTx[TX_ENT][1][E_CHAVE])
    aAlts := U_XoCondLe(cCond)
    aU := U_XoCartUtxos(cNo, U_XoDono(cCond))
    If aU == Nil
        Erro("no_indisponivel")
    EndIf
    // A assinatura vale para a tx inteira: uma entrada estranha poderia ser moeda de quem assina.
    For nI := 1 To Len(aTx[TX_ENT])
        If !(aTx[TX_ENT][nI][E_CHAVE] == cCond) .Or. !(aTx[TX_ENT][nI][E_ASS] == aTx[TX_ENT][1][E_ASS]) .Or. ;
                aScan(aU, {|x| x[1] == aTx[TX_ENT][nI][E_TXID] .And. x[2] == aTx[TX_ENT][nI][E_IDX] }) == 0
            Erro("entrada_estranha")
        EndIf
        nTaxa += aU[aScan(aU, {|x| x[1] == aTx[TX_ENT][nI][E_TXID] .And. x[2] == aTx[TX_ENT][nI][E_IDX] })][3]
    Next
    cId := U_XoTxId(aTx, oSt["rede"])
    For nI := 1 To Len(aTx[TX_SAI])
        ConOut("paga=" + Num(aTx[TX_SAI][nI][S_VALOR]) + ":" + aTx[TX_SAI][nI][S_END])
        nTaxa -= aTx[TX_SAI][nI][S_VALOR]
    Next
    ConOut("taxa=" + Num(nTaxa))
    // Comando de token parece um endereco qualquer: quem assina precisa ver o que ele faz.
    aP := U_XoTokComando(aTx)
    If aP != Nil
        ConOut("token_" + { "emite", "transfere", "queima" }[Val(aP[K_OP])] + "=" + Num(aP[K_QTD]) + ":" + aP[K_REF] + ":" + aP[K_PARA])
    EndIf
    ConOut("confere=" + cId)
    If !(GetEnv("XOTVS_CONFERE") == cId)
        Erro("confira")
    EndIf
    cProva := aTx[TX_ENT][1][E_ASS]
    If Empty(cProva)
        cProva := Padrao("XOTVS_ALTERNATIVA", "1") + "=" + Padrao("XOTVS_SEGREDO", "0") + "="
    EndIf
    aP := StrTokArr2(Left(cProva, 70), "=", .T.)
    If Len(aP) < 3 .Or. !EhNum(aP[1]) .Or. Val(aP[1]) < 1 .Or. Val(aP[1]) > Len(aAlts)
        Erro("alternativa_invalida")
    EndIf
    nAlt := Val(aP[1])
    If aScan(aAlts[nAlt][C_ENDS], cEnd) == 0
        Erro("fora_da_condicao")
    EndIf
    cProva := SubStr(cProva, Len(aP[1]) + Len(aP[2]) + 3)
    For nI := 1 To Len(cProva) Step nTam
        aAdd(aPares, { U_XoEndereco(SubStr(cProva, nI, XO_TAM_CHAVE)), SubStr(cProva, nI, nTam) })
    Next
    If aScan(aPares, {|x| x[1] == cEnd }) == 0
        aAdd(aPares, { cEnd, U_XoChavePub(cNome) + PQCSign(cNome, cId) })
    EndIf
    aPares := aSort(aPares, , , {|x, y| x[1] < y[1] })
    cProva := aP[1] + "=" + aP[2] + "="
    For nI := 1 To Len(aPares)
        cProva += aPares[nI][2]
    Next
    For nI := 1 To Len(aTx[TX_ENT])
        aTx[TX_ENT][nI][E_ASS] := cProva
    Next
    If !MemoWrite(cArq, U_XoTxTexto(aTx))
        Erro("arquivo")
    EndIf
    ConOut("assinaturas=" + Num(Len(aPares)) + " de " + Num(aAlts[nAlt][C_M]))
    If Len(aPares) < aAlts[nAlt][C_M]
        Return
    EndIf
    cErro := U_XoCondErro(cCond, cProva, cId, oSt["altura"] + 1)
    If !Empty(cErro)
        Erro(cErro)
    EndIf
    aR := U_XoCartPosta(cNo, aTx, oSt["rede"])
    If !Empty(aR[1])
        Erro(aR[1])
    EndIf
    ConOut("enviado=" + aR[2])
Return

Static Function Padrao(cVar, cSem)
    If Empty(GetEnv(cVar))
        Return cSem
    EndIf
Return GetEnv(cVar)

// XOTVS_CASAS como numero; -1 (recusado por XoTokRef) se nao for so digitos.
Static Function Casas()
    Local cCasas := GetEnv("XOTVS_CASAS")
    If Empty(cCasas)
        Return 0
    EndIf
    If !EhNum(cCasas)
        Return -1
    EndIf
Return Val(cCasas)

Static Function Erro(cCodigo)
    ConOut("erro=" + cCodigo)
    UserException(cCodigo)
Return
