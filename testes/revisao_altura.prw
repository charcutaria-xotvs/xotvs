#include "../nucleo.prw"

User Function XoRevAlt()
    Local cNome := "revisao"
    Local cDono := ""
    Local cErro := ""
    Local aTx := Nil
    If !PQCKeyGen(XO_ALGORITMO, cNome)
        UserException("controle: nao gerou chave de teste")
    EndIf
    cDono := U_XoEndereco(U_XoChavePub(cNome))
    aTx := { { { Replicate("a", 64), 0, "", "" } }, { { 100, cDono } }, 0 }
    aTx := U_XoAssina(aTx, cNome)
    cErro := U_XoValidaTx(aTx, {|t, i| { 100, cDono } }, 3)
    If !Empty(cErro)
        UserException("controle ALTURA_CB=0: " + cErro)
    EndIf
    ConOut("controle_altura_cb_0=aceito")
    aTx[TX_ALT] := 7
    aTx := U_XoAssina(aTx, cNome)
    cErro := U_XoValidaTx(aTx, {|t, i| { 100, cDono } }, 3)
    ConOut("altura_cb_7_erro=" + cErro)
    // PROTOCOLO.md: o campo nao tem efeito em tx comum, e recusa-lo separaria os nos ja instalados.
    If !Empty(cErro)
        UserException("ALTURA_CB=7 em tx comum tem de continuar aceita: " + cErro)
    EndIf
Return
