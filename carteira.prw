// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - carteira de terminal. Parametros por ambiente:
//   XOTVS_ACAO      gerar | endereco | saldo | enviar
//   XOTVS_CARTEIRA  nome da chave em ~/.advpp/keys
//   XOTVS_NO        no: host:porta ou https://host (saldo, enviar)
//   XOTVS_DESTINO   endereco de destino (enviar)
//   XOTVS_VALOR     valor em fatias, 1 XOTVS = 100000000 (enviar)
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
    aR := U_XoCartEnvia(cNo, cNome, GetEnv("XOTVS_DESTINO"), GetEnv("XOTVS_VALOR"))
    If !Empty(aR[1])
        Erro(aR[1])
    EndIf
    ConOut("enviado=" + aR[2])
Return

Static Function Erro(cCodigo)
    ConOut("erro=" + cCodigo)
    UserException(cCodigo)
Return
