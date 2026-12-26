#include "afirma.prw"
#include "../cadeia.prw"

// Regras da taxa e do selo. Rodado por cenario_selo.sh: precisa das chaves "selo" e "ladrao",
// XOTVS_SELO = endereco de "selo" e XOTVS_CONDICOES=3.
User Function ProvaTaxaSelo()
    Local aP := Nil
    Local aX := Nil
    Local nF := 0
    Local cA := ""
    Local cB := Replicate("b", 64)
    Local aG := U_XoGenese()
    Local a1 := Nil
    Local a2 := Nil
    Local a3 := Nil
    Local b2 := Nil
    Local aTx := Nil
    Local aVelha := Nil
    Local cSelo := ""
    PQCKeyGen(XO_ALGORITMO, "alice")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    U_XoBancoInicia()

    // --- taxa
    a1 := Sobre(aG, { U_XoCoinbase(1, cA) })
    U_XoAceitaBloco(U_XoBlocoTexto(a1))
    nF += U_XoChk(U_XoTaxa() == 0 .And. U_XoAceitaTx(U_XoTxTexto(Paga(a1, cB, 1000000))) == "soma", "antes da ativacao: taxa recusada")
    aVelha := Paga(a1, cB, 0)
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aVelha)) == "aceito", "antes da ativacao: sem taxa, como hoje")
    a2 := Sobre(a1, { U_XoCoinbase(2, cA) })
    U_XoAceitaBloco(U_XoBlocoTexto(a2))
    nF += U_XoChk(Len(U_XoMempool(100)) == 0, "na ativacao, a tx sem taxa sai da fila")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aVelha)) == "taxa_baixa" .And. U_XoAceitaTx(U_XoTxTexto(Paga(a1, cB, 1000))) == "taxa_baixa", "sem taxa ou com pouca: recusada")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(a1, cB, XO_TAXA_MAX + 1))) == "taxa", "taxa acima do teto recusada")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(Paga(a1, cB, -1))) == "soma", "saidas maiores que entradas recusadas")
    aTx := Paga(a1, cB, 1000000)
    nF += U_XoChk(U_XoTaxa() == XO_TAXA_MIN .And. U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito", "com taxa: aceita")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(Sobre(a2, { U_XoCoinbase(3, cA), aTx }))) == "coinbase", "bloco que nao recolhe a taxa recusado")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(Sobre(a2, { U_XoCoinbase(3, cA, 1000001), aTx }))) == "coinbase", "bloco que recolhe uma fatia a mais recusado")
    a3 := Sobre(a2, { U_XoCoinbase(3, cA, 1000000), aTx })
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a3)) == "aceito", "bloco com a taxa exata aceito")
    nF += U_XoChk(Total() == U_XoEmitido(3), "a taxa nao cria nem destroi moeda")

    // --- selo
    b2 := Sobre(a1, { U_XoCoinbase(2, cB) })
    cSelo := U_XoSeloFaz(2, U_XoBlocoHash(b2), "selo")
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(2, U_XoBlocoHash(b2), "ladrao")) == "selo", "selo de outra chave recusado")
    // cada parte do selo estragada sozinha
    aP := StrTokArr2(cSelo, "|", .T.)
    aX := U_XoSeloLe(cSelo)
    nF += U_XoChk(aX != Nil .And. aX[1] == 2 .And. aX[2] == U_XoBlocoHash(b2) .And. SeloId(2, "x") == SHA256("selo|local-12|2|x"), "selo bom lido")
    nF += U_XoChk(U_XoSeloLe("3|" + aP[2] + "|" + aP[3] + "|" + aP[4]) == Nil .And. U_XoSeloLe("x|" + aP[2] + "|" + aP[3] + "|" + aP[4]) == Nil .And. U_XoSeloLe("|" + aP[2] + "|" + aP[3] + "|" + aP[4]) == Nil, "selo com altura trocada")
    nF += U_XoChk(U_XoSeloLe("2|" + Replicate("0", 64) + "|" + aP[3] + "|" + aP[4]) == Nil .And. U_XoSeloLe("2|x|" + aP[3] + "|" + aP[4]) == Nil, "selo com hash trocado")
    nF += U_XoChk(U_XoSeloLe("2|" + aP[2] + "|" + U_XoChavePub("ladrao") + "|" + aP[4]) == Nil .And. U_XoSeloLe("2|" + aP[2] + "|" + aP[3] + "|" + Replicate("A", 4500)) == Nil, "selo com chave ou assinatura trocada")
    nF += U_XoChk(U_XoSeloLe(cSelo + "|") == Nil .And. U_XoSeloLe("2|" + aP[2] + "|" + aP[3]) == Nil .And. U_XoSeloLe("") == Nil .And. U_XoSeloLe(Nil) == Nil .And. U_XoSeloLe(Replicate("|", 9000)) == Nil, "selo com parte a mais, a menos ou vazio")
    // Assinado de verdade pela chave do selo, mas com altura que nao e numero ou hash que nao e hash.
    nF += U_XoChk(U_XoSeloLe("2x|" + aP[2] + "|" + aP[3] + "|" + aP[4]) == Nil .And. U_XoSeloLe("2|x|" + aP[3] + "|" + PQCSign("selo", SeloId(2, "x"))) == Nil, "selo assinado com conteudo malformado")
    nF += U_XoChk(U_XoSela(StrTran(cSelo, U_XoBlocoHash(b2), U_XoBlocoHash(a2))) == "selo" .And. U_XoSela("3" + SubStr(cSelo, 2)) == "selo", "selo adulterado recusado")
    nF += U_XoChk(U_XoSela("9|x") == "selo" .And. U_XoSela("") == "selo" .And. U_XoSela(Nil) == "conhecido", "lixo recusado")
    nF += U_XoChk(U_XoSela(cSelo) == "orfao" .And. U_XoTopo()[2] == U_XoBlocoHash(a3), "selo de bloco que falta: espera o bloco")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(b2)) == "aceito" .And. U_XoTopo()[2] == U_XoBlocoHash(a3), "ramo selado, mais fraco, guardado")
    nF += U_XoChk(U_XoSela(cSelo) == "aceito" .And. U_XoTopo()[2] == U_XoBlocoHash(b2) .And. Total() == U_XoEmitido(2), "com o selo ele assume; saldos exatos")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(Sobre(a3, { U_XoCoinbase(4, cA) }))) == "finalizado" .And. U_XoTopo()[2] == U_XoBlocoHash(b2), "o rival com o dobro do esforco nao assume")
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(1, U_XoBlocoHash(a1), "selo")) == "conhecido", "selo nao anda para tras")
    nF += U_XoChk(U_XoSela(U_XoSeloFaz(3, U_XoBlocoHash(a3), "selo")) == "selo_invalido" .And. U_XoTopo()[2] == U_XoBlocoHash(b2) .And. U_XoSelado()[1] == 2 .And. U_XoFinal() == 2, ;
        "nem a chave do selo desfaz o que ja foi selado")
    If nF > 0
        UserException(cValToChar(nF) + " falhas")
    EndIf
    ConOut("PROVA TAXA E SELO PASSOU")
Return

Static Function Total()
Return Val(cValToChar(TCSqlQuery("SELECT SUM(valor) AS N FROM utxo")[1]["N"]))

Static Function Paga(aBloco, cPara, nTaxa)
Return U_XoAssina({ { { U_XoTxId(aBloco[7][1]), 0, "", "" } }, { { 5000000000 - nTaxa, cPara } }, 0 }, "alice")

Static Function Sobre(aAnt, aTxs)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB

// Minera com a dificuldade exigida nessa altura e entrega ao no.
