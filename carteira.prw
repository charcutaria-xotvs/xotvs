// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira de terminal. Parametros por ambiente:
//   XOTVS_ACAO      gerar | endereco | saldo | enviar | pagar | documento | registrar |
//                   tokens | emitir | transferir | queimar | condicao | propor | assinar
//   XOTVS_CARTEIRA  nome da chave em ~/.advpp/keys
//   XOTVS_NO        no: host:porta ou https://host (todas menos gerar e endereco)
//   XOTVS_DESTINO   endereco de destino (enviar, transferir)
//   XOTVS_VALOR     valor em fatias, 1 XOTVS = 100000000 (enviar, propor; propor aceita "tudo")
//   XOTVS_PAGAMENTOS  <endereco>:<fatias>,<endereco>:<fatias>,... ate 100 (pagar)
//   XOTVS_PARTES    quantas transferencias aceitar, se o valor nao couber numa so: sem ela, o erro
//                   "partes" diz quantas seriam e nada sai (enviar, pagar)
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
        aR := U_XoCartPropoe(cNo, GetEnv("XOTVS_CONDICAO"), GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"), GetEnv("XOTVS_ID_TOKEN"), GetEnv("XOTVS_QUANTIDADE"))
        If !Empty(aR[1])
            Erro(aR[1])
        EndIf
        If !MemoWrite(GetEnv("XOTVS_ARQUIVO"), aR[2])
            Erro("arquivo")
        EndIf
        ConOut("proposta=" + GetEnv("XOTVS_ARQUIVO"))
        Return
    EndIf
    If cAcao == "assinar"
        AssinaCond(cNo, cNome)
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
        aR := U_XoCartPaga(cNo, cNome, GetEnv("XOTVS_PAGAMENTOS"), GetEnv("XOTVS_PARTES"))
    ElseIf cAcao == "registrar"
        aR := U_XoCartEnvia(cNo, cNome, GetEnv("XOTVS_HASH"), "1")
    Else
        aR := U_XoCartEnvia(cNo, cNome, GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"), GetEnv("XOTVS_PARTES"))
    EndIf
    If !Empty(aR[1])
        If aR[1] == "tamanho" .And. Len(aR) > 2
            ConOut("cabe=" + Num(aR[3]))
        ElseIf aR[1] == "partes"
            ConOut("partes=" + Num(aR[4]))
            ConOut("taxa=" + Num(aR[3]))
        ElseIf aR[1] == "parcial"
            ConOut("enviado=" + aR[2])
            ConOut("valor_enviado=" + Num(aR[3]))
            ConOut("motivo=" + aR[5])
        EndIf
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

// Devolve cCond se for valida e a rede ja aceitar condicoes.
Static Function CondOk(cNo, cCond)
    Local cErro := U_XoCartCondErro(U_XoCartStatus(cNo), cCond)
    If !Empty(cErro)
        Erro(cErro)
    EndIf
Return cCond

// Mostra a proposta e, com XOTVS_CONFERE = id mostrado, assina; com as assinaturas completas, envia.
Static Function AssinaCond(cNo, cNome)
    Local cArq := GetEnv("XOTVS_ARQUIVO")
    Local aProp := U_XoCartProposta(cNo, MemoRead(cArq))
    Local aSai := Nil
    Local aR := Nil
    Local nI := Nil
    If !Empty(aProp[1])
        Erro(aProp[1])
    EndIf
    aSai := aProp[2][TX_SAI]
    For nI := 1 To Len(aSai)
        ConOut("paga=" + Num(aSai[nI][S_VALOR]) + ":" + aSai[nI][S_END])
    Next
    ConOut("taxa=" + Num(aProp[5]))
    // Comando de token parece um endereco qualquer: quem assina precisa ver o que ele faz.
    If aProp[6] != Nil
        ConOut("token_" + { "emite", "transfere", "queima" }[Val(aProp[6][K_OP])] + "=" + Num(aProp[6][K_QTD]) + ":" + aProp[6][K_REF] + ":" + aProp[6][K_PARA])
    EndIf
    ConOut("confere=" + aProp[4])
    If !(GetEnv("XOTVS_CONFERE") == aProp[4])
        Erro("confira")
    EndIf
    aR := U_XoCartAssina(cNo, cNome, aProp, GetEnv("XOTVS_ALTERNATIVA"), GetEnv("XOTVS_SEGREDO"))
    If !Empty(aR[2])
        If !MemoWrite(cArq, aR[2])
            Erro("arquivo")
        EndIf
        ConOut("assinaturas=" + Num(aR[3]) + " de " + Num(aR[4]))
    EndIf
    If !Empty(aR[1])
        Erro(aR[1])
    EndIf
    If !Empty(aR[5])
        ConOut("enviado=" + aR[5])
    EndIf
Return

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
