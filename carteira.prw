// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira de terminal. Parametros por ambiente:
//   XOTVS_ACAO      gerar | endereco | saldo | enviar | pagar | documento | registrar |
//                   tokens | emitir | transferir | queimar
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
    ElseIf aScan({ "endereco", "saldo", "enviar", "pagar", "documento", "registrar", "tokens", "emitir", "transferir", "queimar" }, cAcao) == 0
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
        ConOut("confirmado=" + Num(U_XoCartConfirmado(aU, oSt["altura"])))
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
        For nI := 1 To Len(aR[2])
            ConOut("token=" + aR[2][nI][1] + ":" + aR[2][nI][2] + ":" + Num(aR[2][nI][3]) + ":" + Num(aR[2][nI][4]))
        Next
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
    If cAcao == "emitir"
        ConOut("id_token=" + U_XoTokId(aR[2]))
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
