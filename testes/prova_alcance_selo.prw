#include "afirma.prw"
#include "../cadeia.prw"

// Ate onde vai quem rouba a chave do selo: desfaz o que veio depois do ultimo selo que o no tem, nunca antes.
// Rodado por cenario_selo.sh (XOTVS_SELO = endereco de "selo").
User Function ProvaAlcanceSelo()
    Local nF := 0
    Local aA := Ramo(U_XoGenese(), 8, "a")
    Local aB := {}
    Local aC := {}
    Local cSelo := ""
    Local cR := ""
    U_XoBancoInicia()
    aEval(aA, {|b| U_XoAceitaBloco(U_XoBlocoTexto(b)) })
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(5, U_XoBlocoHash(aA[5]), "selo")) == "aceito" .And. U_XoFinal() == 5, "bloco 5 selado, ponta no 8")
    cSelo := TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'selo'")[1]["V"]
    // Ramo do ladrao abaixo do selo: nasce no 3, passa da ponta em altura e em esforco e vem selado.
    aB := Ramo(aA[3], 8, "b")
    aEval(aB, {|b| U_XoAceitaBloco(U_XoBlocoTexto(b)) })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(aA[8]), "ramo maior que nasce abaixo do selo nao assume")
    cR := U_XoSela(U_XoSeloFaz(11, U_XoBlocoHash(aB[8]), "selo"))
    nF += U_XoChk(cR == "orfao", "nem com selo assinado pela chave roubada: o no nem guardou esse ramo (" + cR + ")")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(aA[8]) .And. U_XoFinal() == 5, "a ponta e o final ficam onde estavam")
    nF += U_XoChk(TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'selo'")[1]["V"] == cSelo, "o selo gravado fica o mesmo")
    // Acima do selo ela manda: e o limite do modelo.
    aC := Ramo(aA[5], 2, "c")
    aEval(aC, {|b| U_XoAceitaBloco(U_XoBlocoTexto(b)) })
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(7, U_XoBlocoHash(aC[2]), "selo")) == "aceito" .And. U_XoTopo()[2] == U_XoBlocoHash(aC[2]), "acima do ultimo selo, a chave roubada desfaz os blocos 6 a 8")
    nF += U_XoChk(Val(cValToChar(TCSqlQuery("SELECT SUM(valor) AS N FROM utxo")[1]["N"])) == U_XoEmitido(7), "saldos exatos")
    If nF > 0
        UserException(cValToChar(nF) + " falhas")
    EndIf
    ConOut("PROVA ALCANCE DO SELO PASSOU")
Return

Static Function Ramo(aBase, nQuantos, cDono)
    Local aR := {}
    Local aAnt := aBase
    Local aB := Nil
    Local aTxs := Nil
    Local nI := Nil
    For nI := 1 To nQuantos
        aTxs := { U_XoCoinbase(aAnt[1] + 1, Replicate(cDono, 64)) }
        aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
        aB[6] := U_XoMinera(aB, 0, 10000000)
        aAdd(aR, aB)
        aAnt := aB
    Next
Return aR
