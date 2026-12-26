#include "afirma.prw"
#include "../nucleo.prw"
#include "../tokens_formato.prw"

// Condicoes de gasto: multiassinatura, trava por altura, segredo, e as tentativas de burlar cada uma.
// Precisa de XOTVS_CONDICOES=10 (rodar.sh define).
User Function TesteCondicao()
    Local nF := 0
    Local aN := { "ana", "bia", "caio", "davi" }
    Local aK := {}
    Local cSeg := Replicate("5e", 32)
    Local cH := SHA256(cSeg)
    Local c23 := ""
    Local cTroca := ""
    Local cAss := ""
    Local cUm := ""
    Local aTx := Nil
    Local nI := Nil
    For nI := 1 To 4
        PQCKeyGen(XO_ALGORITMO, aN[nI])
        aAdd(aK, { U_XoEndereco(U_XoChavePub(aN[nI])), aN[nI], U_XoChavePub(aN[nI]) })
    Next
    aK := aSort(aK, , , {|x, y| x[1] < y[1] })
    nF += U_XoChk(Len(aK[1][3]) == XO_TAM_CHAVE .And. Len(PQCSign("ana", "x")) == XO_TAM_ASS, "tamanhos fixos de chave e assinatura")

    // --- formato
    c23 := "C1=2=0=0=" + aK[1][1] + "=" + aK[2][1] + "=" + aK[3][1]
    nF += U_XoChk(Len(U_XoCondLe(c23)) == 1 .And. Len(U_XoCondLe(c23)[1][4]) == 3, "2 de 3 lida")
    nF += U_XoChk(U_XoCondLe("C1=2=0=0=" + aK[1][1] + "=" + aK[1][1]) == Nil, "chave repetida recusada")
    nF += U_XoChk(U_XoCondLe("C1=1=0=0=" + aK[2][1] + "=" + aK[1][1]) == Nil, "chaves fora de ordem recusadas")
    nF += U_XoChk(U_XoCondLe("C1=3=0=0=" + aK[1][1] + "=" + aK[2][1]) == Nil .And. U_XoCondLe("C1=0=0=0=" + aK[1][1]) == Nil, "M acima de N ou zero recusado")
    nF += U_XoChk(U_XoCondLe("C1=") == Nil .And. U_XoCondLe("C1=1=0=0=") == Nil .And. U_XoCondLe("C1=1=0=0") == Nil .And. U_XoCondLe("C1=1=0=xx=" + aK[1][1]) == Nil .And. ;
        U_XoCondLe(c23 + "/") == Nil .And. U_XoCondLe("C1=-1=0=0=" + aK[1][1]) == Nil .And. U_XoCondLe("C1=1=1e3=0=" + aK[1][1]) == Nil, "lixo recusado")
    nF += U_XoChk(U_XoCondLe("C1=" + Replicate("1=0=0=" + aK[1][1] + "/", 4) + "1=0=0=" + aK[1][1]) == Nil, "mais de 4 alternativas recusadas")

    // --- 2 de 3
    aTx := Paga()
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[3], aTx, c23, "1"), 10) == "", "2 de 3: primeira e terceira")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[3], aTx, c23, "1"), 9) == "endereco", "antes da ativacao: recusada como hoje")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[3], aTx, c23, "1"), Nil) == "endereco", "sem altura: recusada")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1"), 10) == "condicao", "uma assinatura so")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[1], aTx, c23, "1"), 10) == "endereco", "a mesma chave duas vezes")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[3], aTx, c23, "1") + Par(aK[1], aTx, c23, "1"), 10) == "endereco", "assinaturas fora de ordem")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[4], aTx, c23, "1"), 10) == "endereco", "chave de fora")
    cAss := Par(aK[1], aTx, c23, "1") + Par(aK[2], aTx, c23, "1")
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + cAss + "A", 10) == "condicao", "sobra no fim da prova")
    nF += U_XoChk(Tenta(aTx, c23, "1=" + cSeg + "=" + cAss, 10) == "segredo", "segredo que ninguem pediu")
    nF += U_XoChk(Tenta(aTx, c23, "2=0=" + cAss, 10) == "condicao" .And. Tenta(aTx, c23, "0=0=" + cAss, 10) == "condicao" .And. ;
        Tenta(aTx, c23, "", 10) == "condicao" .And. Tenta(aTx, c23, "=", 10) == "condicao" .And. Tenta(aTx, c23, "x=0=" + cAss, 10) == "condicao", "alternativa inexistente ou prova vazia")
    aTx[TX_SAI][1][S_END] := Replicate("b", 64)
    nF += U_XoChk(Tenta(aTx, c23, "1=0=" + cAss, 10) == "assinatura", "destino trocado depois de assinar")
    // Trocar a condicao por uma mais fraca muda o endereco.
    aTx := Paga()
    cUm := "C1=1=0=0=" + aK[4][1]
    aTx[TX_ENT][1][E_CHAVE] := cUm
    aTx[TX_ENT][1][E_ASS] := "1=0=" + Par(aK[4], aTx, cUm, "1")
    nF += U_XoChk(U_XoValidaTx(aTx, {|t, i| { 100, U_XoDono(c23) } }, 10) == "endereco", "condicao trocada por outra")
    nF += U_XoChk(U_XoValidaTx(aTx, {|t, i| { 100, U_XoDono(cUm) } }, 10) == "", "condicao de uma chave so")
    nF += U_XoChk(U_XoValidaTx(aTx, {|t, i| { 100, aK[4][1] } }, 10) == "endereco", "condicao nao gasta endereco comum da mesma chave")

    // --- troca: caio com o segredo, ou ana de volta a partir do bloco 50
    cTroca := "C1=1=0=" + cH + "=" + aK[2][1] + "/1=50=0=" + aK[1][1]
    nF += U_XoChk(Tenta(aTx, cTroca, "1=" + cSeg + "=" + Par(aK[2], aTx, cTroca, "1"), 10) == "", "troca: quem tem o segredo recebe")
    nF += U_XoChk(Tenta(aTx, cTroca, "1=" + cH + "=" + Par(aK[2], aTx, cTroca, "1"), 10) == "segredo" .And. Tenta(aTx, cTroca, "1=0=" + Par(aK[2], aTx, cTroca, "1"), 10) == "segredo", "segredo errado ou ausente")
    nF += U_XoChk(Tenta(aTx, cTroca, "1=" + cSeg + "=" + Par(aK[1], aTx, cTroca, "1"), 60) == "endereco" .And. Tenta(aTx, cTroca, "1=" + cSeg + "=" + Par(aK[4], aTx, cTroca, "1"), 60) == "endereco", "segredo visto por outro nao serve")
    nF += U_XoChk(Tenta(aTx, cTroca, "2=0=" + Par(aK[1], aTx, cTroca, "2"), 49) == "cedo", "devolucao antes da hora")
    nF += U_XoChk(Tenta(aTx, cTroca, "2=0=" + Par(aK[1], aTx, cTroca, "2"), 50) == "", "devolucao na altura marcada")
    nF += U_XoChk(Tenta(aTx, cTroca, "2=0=" + Par(aK[2], aTx, cTroca, "2"), 60) == "endereco", "devolucao pedida pelo outro lado")

    // --- a assinatura so vale para o contrato e a alternativa em que foi dada
    aTx := Paga()
    cUm := "C1=1=0=0=" + aK[1][1]
    cAss := Par(aK[1], aTx, cUm, "1")
    nF += U_XoChk(Tenta(aTx, cUm, "1=0=" + cAss, 10) == "", "assinatura dada a este contrato")
    aTx[TX_ENT][1][E_CHAVE] := Left(cAss, XO_TAM_CHAVE)
    aTx[TX_ENT][1][E_ASS] := SubStr(cAss, XO_TAM_CHAVE + 1)
    nF += U_XoChk(U_XoValidaTx(aTx, {|t, i| { 100, aK[1][1] } }, 10) == "assinatura" .And. U_XoValidaTx(aTx, {|t, i| { 100, aK[1][1] } }) == "assinatura", "assinatura de contrato nao gasta moeda pessoal")
    nF += U_XoChk(Tenta(aTx, cUm, "1=0=" + aK[1][3] + PQCSign(aK[1][2], U_XoTxId(aTx)), 10) == "assinatura", "assinatura de pagamento comum nao gasta contrato")
    nF += U_XoChk(Tenta(aTx, "C1=1=5=0=" + aK[1][1], "1=0=" + cAss, 10) == "assinatura", "assinatura de um contrato nao gasta outro")
    cTroca := "C1=1=0=0=" + aK[1][1] + "/1=8=0=" + aK[1][1]
    nF += U_XoChk(Tenta(aTx, cTroca, "2=0=" + Par(aK[1], aTx, cTroca, "1"), 10) == "assinatura" .And. Tenta(aTx, cTroca, "2=0=" + Par(aK[1], aTx, cTroca, "2"), 10) == "", "assinatura de uma alternativa nao serve na outra")

    // --- caminho comum intacto, ida e volta do texto e dono de token
    aTx := U_XoAssina(Paga(), aK[1][2])
    nF += U_XoChk(U_XoValidaTx(aTx, {|t, i| { 100, aK[1][1] } }, 10) == "" .And. U_XoValidaTx(aTx, {|t, i| { 100, aK[1][1] } }) == "", "pagamento comum antes e depois da ativacao")
    aTx := Paga()
    aTx[TX_ENT][1][E_CHAVE] := c23
    aTx[TX_ENT][1][E_ASS] := "1=0=" + Par(aK[1], aTx, c23, "1") + Par(aK[2], aTx, c23, "1")
    nF += U_XoChk(U_XoCharsetOk(U_XoTxTexto(aTx)) .And. U_XoValidaTx(U_XoTxDeTexto(U_XoTxTexto(aTx)), {|t, i| { 100, U_XoDono(c23) } }, 10) == "", "ida e volta pelo texto da rede")
    aTx[TX_SAI] := { { 1, U_XoTokDado(XO_TOK_TRANSFERIR, 5, Replicate("a", 36)) }, { 99, aK[4][1] } }
    nF += U_XoChk(U_XoTokComando(aTx)[K_DE] == U_XoDono(c23), "token pertence ao endereco da condicao")
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

Static Function Paga()
Return { { { Replicate("a", 64), 0, "", "" } }, { { 100, Replicate("c", 64) } }, 0 }

Static Function Par(aQuem, aTx, cCond, cAlt)
Return aQuem[3] + PQCSign(aQuem[2], U_XoCondMsg(U_XoTxId(aTx), cCond, cAlt))

Static Function Tenta(aTx, cCond, cProva, nAltura)
    Local cDono := U_XoDono(cCond)
    aTx[TX_ENT][1][E_CHAVE] := cCond
    aTx[TX_ENT][1][E_ASS] := cProva
Return U_XoValidaTx(aTx, {|t, i| { 100, cDono } }, nAltura)
