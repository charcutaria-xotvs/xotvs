#include "afirma.prw"
#include "../nucleo.prw"
#include "../tokens_formato.prw"

// Testes do formato dos comandos de token (TOKENS.md).
User Function TesteTokensFormato()
    Local nF := 0
    Local cAb := Replicate("ab", 18)
    Local cRef := ""
    Local cEmite := ""
    Local cMove := ""
    Local cQueima := ""
    Local cA := Replicate("1", 64)
    Local cB := Replicate("2", 64)
    Local aEnt := { { Replicate("3", 64), 0, "chaveA", "" }, { Replicate("4", 64), 0, "chaveB", "" } }
    Local aC := Nil

    // --- codifica
    cRef := U_XoTokRef("PRESUNTO", 2)
    cEmite := U_XoTokDado("01", 100000, cRef)
    cMove := U_XoTokDado("02", 2500, cAb)
    cQueima := U_XoTokDado("03", 1, cAb)
    nF += U_XoChk(cRef == "0250524553554e544f000000000000000000", "referencia da emissao")
    nF += U_XoChk(cEmite == "584f544b010100000000000186a00250524553554e544f000000000000000000", "dado da emissao")
    nF += U_XoChk(cMove == "584f544b010200000000000009c4" + cAb, "dado da transferencia")
    nF += U_XoChk(U_XoTokRef("XOTVS", 2) == "" .And. U_XoTokRef("AB", 2) == "" .And. U_XoTokRef("abc", 2) == "" .And. ;
        U_XoTokRef("ABCDEFGHIJKLM", 2) == "" .And. U_XoTokRef("A-C", 2) == "", "simbolos invalidos")
    nF += U_XoChk(U_XoTokRef("ABC", 9) == "" .And. U_XoTokRef("ABC", -1) == "" .And. U_XoTokRef("ABC", 1.5) == "", "casas invalidas")
    nF += U_XoChk(Len(U_XoTokRef("ABC", 0)) == 36 .And. Len(U_XoTokRef("ABCDEFGHIJ12", 8)) == 36, "limites do simbolo e das casas")
    nF += U_XoChk(U_XoTokDado("01", 0, cRef) == "" .And. U_XoTokDado("01", 1000000000000000, cRef) == "" .And. ;
        U_XoTokDado("01", 1.5, cRef) == "", "quantidades invalidas")
    nF += U_XoChk(U_XoTokDado("04", 1, cAb) == "" .And. U_XoTokDado("02", 1, "ab") == "" .And. ;
        U_XoTokDado("02", 1, Replicate("g", 36)) == "", "operacao ou referencia invalida")

    // --- le
    aC := U_XoTokLe(cMove)
    nF += U_XoChk(aC != Nil .And. aC[1] == "02" .And. aC[2] == 2500 .And. aC[3] == cAb, "le a transferencia")
    nF += U_XoChk(U_XoTokLe(U_XoTokDado("02", 999999999999999, cAb))[2] == 999999999999999, "quantidade maxima exata")
    nF += U_XoChk(U_XoTokLe(cA) == Nil .And. U_XoTokLe("abc") == Nil .And. U_XoTokLe(Nil) == Nil, "endereco comum nao e comando")
    nF += U_XoChk(U_XoTokLe("584f544b0102" + "00038d7ea4c68000" + cAb) == Nil, "quantidade 10^15 -> Nil")
    nF += U_XoChk(U_XoTokLe("584f544b0102" + "ffffffffffffffff" + cAb) == Nil, "quantidade ffff... -> Nil")
    nF += U_XoChk(U_XoTokLe("584f544b0102" + Replicate("0", 16) + cAb) == Nil, "quantidade zero -> Nil")
    nF += U_XoChk(U_XoTokLe("584f544b0104" + "0000000000000001" + cAb) == Nil, "operacao desconhecida -> Nil")
    nF += U_XoChk(U_XoTokEhDado(cMove) .And. U_XoTokEhDado("584f544b01" + Replicate("f", 54)) .And. !U_XoTokEhDado(cA), "prefixo de saida de dado")
    nF += U_XoChk(U_XoTokSimbolo(cRef)[1] == "PRESUNTO" .And. U_XoTokSimbolo(cRef)[2] == 2, "le simbolo e casas")
    nF += U_XoChk(U_XoTokSimbolo("02" + "41424300" + "41" + Replicate("0", 24)) == Nil, "lixo depois do simbolo -> Nil")
    nF += U_XoChk(U_XoTokSimbolo("09" + "414243" + Replicate("0", 28)) == Nil .And. ;
        U_XoTokSimbolo("00" + "584f545653" + Replicate("0", 24)) == Nil .And. ;
        U_XoTokSimbolo("00" + "612743" + Replicate("0", 28)) == Nil, "casas 9, XOTVS e aspas -> Nil")
    nF += U_XoChk(U_XoTokId(Replicate("ab", 32)) == cAb, "id do token")

    // --- comando de uma tx
    aC := U_XoTokComando({ aEnt, { { 1, cMove }, { 1, cB }, { 9, cA } }, 0 })
    nF += U_XoChk(aC != Nil .And. aC[1] == "02" .And. aC[2] == 2500 .And. aC[3] == cAb .And. ;
        aC[4] == U_XoEndereco("chaveA") .And. aC[5] == cB, "comando: dono da entrada 1 e destinatario")
    aC := U_XoTokComando({ aEnt, { { 9, cA }, { 1, cMove }, { 1, cB } }, 0 })
    nF += U_XoChk(aC != Nil .And. aC[5] == cB, "destinatario e a saida seguinte, em qualquer posicao")
    aC := U_XoTokComando({ aEnt, { { 1, cQueima } }, 0 })
    nF += U_XoChk(aC != Nil .And. aC[1] == "03" .And. aC[5] == "", "queima sem destinatario")
    nF += U_XoChk(U_XoTokComando({ {}, { { 1, cQueima } }, 7 }) == Nil, "coinbase nao e comando")
    nF += U_XoChk(U_XoTokComando({ aEnt, { { 1, cMove }, { 1, cB }, { 1, cQueima } }, 0 }) == Nil, "duas saidas de dado -> Nil")
    nF += U_XoChk(U_XoTokComando({ aEnt, { { 1, cB }, { 1, cMove } }, 0 }) == Nil, "transferencia sem destinatario -> Nil")
    nF += U_XoChk(U_XoTokComando({ aEnt, { { 1, cEmite }, { 1, cB } }, 0 }) != Nil, "emissao valida")
    nF += U_XoChk(U_XoTokComando({ aEnt, { { 1, U_XoTokDado("01", 5, cAb) }, { 1, cB } }, 0 }) == Nil, "emissao com simbolo invalido -> Nil")
    nF += U_XoChk(U_XoTokComando({ aEnt, { { 1, cB } }, 0 }) == Nil, "pagamento comum -> Nil")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return
