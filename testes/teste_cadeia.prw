#include "afirma.prw"
#include "../cadeia.prw"

// Testes da cadeia em SQLite: blocos, UTXO, mempool, aceitar bloco e tx na ponta.
User Function TesteCadeia()
    Local nF := 0
    Local cA := Nil
    Local cB := Nil
    Local aB1 := Nil
    Local aB := Nil
    Local cB1 := ""
    Local aTx := Nil
    Local aTx2 := Nil
    Local aCont := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    PQCKeyGen("ML-DSA-65+Ed25519", "bob")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cB := U_XoEndereco(U_XoChavePub("bob"))

    U_XoBancoInicia()
    U_XoBancoInicia()
    aCont := TCSqlQuery("SELECT COUNT(*) AS N FROM blocos")
    nF += U_XoChk(U_XoTopo()[1] == 0 .And. Val(cValToChar(aCont[1]["N"])) == 1, "inicia duas vezes: so a genese")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(U_XoGenese()), "topo e a genese")
    TCSqlExec("UPDATE config SET valor = 'outra' WHERE chave = 'rede'")
    nF += U_XoChk(U_XoBancoInicia() == "rede", "banco de outra rede: recusa")
    TCSqlExec("UPDATE config SET valor = '" + U_XoRede()[1] + "' WHERE chave = 'rede'")
    nF += U_XoChk(U_XoBancoInicia() == "", "mesma rede: ok")

    aB1 := Proximo({ U_XoCoinbase(1, cA) })
    cB1 := U_XoBlocoTexto(aB1)
    nF += U_XoChk(U_XoAceitaBloco(cB1) == "aceito", "bloco 1 aceito")
    nF += U_XoChk(U_XoTopo()[1] == 1, "topo altura 1")
    nF += U_XoChk(Soma(U_XoUtxosDe(cA)) == 5000000000 .And. Len(U_XoUtxosDe(cA)) == 1, "alice com 50 XOTVS")
    nF += U_XoChk(Len(U_XoUtxosDe(cA)[1]) == 4 .And. U_XoUtxosDe(cA)[1][4] == 1, "utxo guarda a altura do bloco")
    TCSqlExec("ALTER TABLE utxo DROP COLUMN altura")
    nF += U_XoChk(U_XoBancoInicia() == "" .And. U_XoUtxosDe(cA)[1][4] == 1, "banco antigo sem altura no utxo: coluna criada e preenchida")
    nF += U_XoChk(U_XoAceitaBloco(cB1) == "conhecido", "mesmo bloco de novo: conhecido")
    nF += U_XoChk(U_XoBlocosDesde(0, 50)[1] == U_XoBlocoTexto(U_XoGenese()) .And. Len(U_XoBlocosDesde(0, 50)) == 2, "blocos desde 0")
    nF += U_XoChk(U_XoBlocoTexto(U_XoBlocoNaAltura(1)) == cB1, "bloco na altura 1")

    aB := Proximo({ U_XoCoinbase(2, cA) })
    aB[2] := SHA256("inventado")
    aB[6] := U_XoMinera(aB, 0, 10000000)
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aB)) == "orfao", "anterior desconhecido: orfao")
    aB := Proximo({ U_XoCoinbase(2, cA) })
    While U_XoEsforcoOk(U_XoBlocoHash(aB), 12)
        aB[6]++
    EndDo
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aB)) == "esforco", "nonce errado: esforco")
    nF += U_XoChk(U_XoTopo()[1] == 1, "topo nao mudou")
    aB := Proximo({ U_XoCoinbase(2, cA) })
    aB[3] := "20990101000000"
    aB[6] := U_XoMinera(aB, 0, 10000000)
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aB)) == "futuro", "timestamp mais de 2 h a frente: futuro")
    nF += U_XoChk(U_XoAceitaBloco("a'b") == "charset" .And. U_XoAceitaTx("a'b") == "charset", "lixo: charset")
    nF += U_XoChk(U_XoAceitaBloco("abc") == "formato" .And. U_XoAceitaTx("abc") == "formato", "malformado: formato")

    aTx := U_XoAssina({ { { U_XoTxId(aB1[7][1]), 0, "", "" } }, { { 100000000, cB }, { 4900000000, cA } }, 0 }, "alice")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito", "tx alice->bob aceita")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "conhecido", "mesma tx de novo: conhecido")
    nF += U_XoChk(Len(U_XoGastosMempool()) == 1 .And. U_XoGastosMempool()[1] == aTx[1][1][1] + ":" + cValToChar(aTx[1][1][2]), "saida gasta pela tx da mempool")
    aTx2 := U_XoAssina({ { { U_XoTxId(aB1[7][1]), 0, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx2)) == "duplo", "outra tx gastando a mesma utxo: duplo")
    nF += U_XoChk(Len(U_XoMempool(100)) == 1, "mempool com 1 tx")

    aB := Proximo({ U_XoCoinbase(2, cA), U_XoMempool(100)[1] })
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(aB)) == "aceito", "bloco 2 com a tx aceito")
    nF += U_XoChk(Len(U_XoMempool(100)) == 0, "mempool vazia")
    nF += U_XoChk(Soma(U_XoUtxosDe(cB)) == 100000000, "bob com 1 XOTVS")
    nF += U_XoChk(Len(U_XoGastosMempool()) == 0, "mempool vazia: nada gasto")
    nF += U_XoChk(Soma(U_XoUtxosDe(cA)) == 9900000000, "alice com 99 XOTVS")
    nF += U_XoChk(U_XoTopo()[3] == 3 * U_XoEsforco(12), "esforco acumulado")
    nF += U_XoChk(Len(U_XoUtxosDe("x'y")) == 0, "endereco invalido: lista vazia")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Bloco minerado (12 bits) sobre o topo atual.
Static Function Proximo(aTxs)
    Local aTopo := U_XoTopo()
    Local aB := { aTopo[1] + 1, aTopo[2], U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB

Static Function Soma(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS
