#include "afirma.prw"
#include "../cadeia.prw"

// Testes de escolha de cadeia por maior esforco e reorganizacao.
User Function TesteReorg()
    Local cUtxo := ""
    Local cPerdeu := ""
    Local nF := 0
    Local cA := Nil
    Local cB := Nil
    Local aG := U_XoGenese()
    Local a1A := Nil
    Local a2A := Nil
    Local a1B := Nil
    Local a2B := Nil
    Local a3B := Nil
    Local a3C := Nil
    Local a4C := Nil
    Local a1 := Nil
    Local aTx := Nil
    Local aRuim := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    PQCKeyGen("ML-DSA-65+Ed25519", "bob")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cB := U_XoEndereco(U_XoChavePub("bob"))

    // Caso 1: o ramo B vence e a tx do ramo A some (gastava a coinbase de 1A).
    U_XoBancoInicia()
    a1A := Sobre(aG, { U_XoCoinbase(1, cA) })
    aTx := U_XoAssina({ { { U_XoTxId(a1A[7][1]), 0, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    a2A := Sobre(a1A, { U_XoCoinbase(2, cA), aTx })
    a1B := Sobre(aG, { U_XoCoinbase(1, cB) })
    a2B := Sobre(a1B, { U_XoCoinbase(2, cB) })
    a3B := Sobre(a2B, { U_XoCoinbase(3, cB) })
    U_XoAceitaBloco(U_XoBlocoTexto(a1A))
    U_XoAceitaBloco(U_XoBlocoTexto(a2A))
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a1B)) == "aceito", "1B aceito como ramo lateral")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a2B)) == "aceito", "2B aceito como ramo lateral")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a2A), "empate: fica o ramo que chegou primeiro")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a3B)) == "aceito", "3B aceito")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a3B), "3B vira o topo")
    nF += U_XoChk(U_XoTopo()[3] == 4 * U_XoEsforco(12), "esforco do ramo B")
    nF += U_XoChk(Len(U_XoUtxosDe(cA)) == 0, "alice sem saldo no ramo B")
    nF += U_XoChk(Soma(U_XoUtxosDe(cB)) == 15000000000, "bob com as 3 coinbases do ramo B")
    nF += U_XoChk(Len(U_XoMempool(100)) == 0, "tx do ramo A nao volta (gastava 1A)")
    nF += U_XoChk(U_XoBlocoTexto(U_XoBlocoNaAltura(1)) == U_XoBlocoTexto(a1B), "cadeia ativa refeita")

    // Ramo que nasceu antes do ponto final nao assume, mesmo com mais esforco.
    TCSqlExec("INSERT INTO config (chave, valor) VALUES ('final', '1')")
    a1 := Sobre(a2A, { U_XoCoinbase(3, cA) })
    U_XoAceitaBloco(U_XoBlocoTexto(a1))
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(Sobre(a1, { U_XoCoinbase(4, cA) }))) == "finalizado", "ramo mais forte abaixo do final recusado")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a3B) .And. Soma(U_XoUtxosDe(cB)) == 15000000000, "cadeia e saldos intactos")
    TCSqlExec("DELETE FROM config WHERE chave = 'final'")
    TCSqlExec("DELETE FROM blocos WHERE altura = 4")

    // Caso 3: ramo C invalido (tx adulterada em 3C) com mais esforco nao assume.
    aRuim := U_XoAssina({ { { U_XoTxId(a1B[7][1]), 0, "", "" } }, { { 5000000000, cA } }, 0 }, "bob")
    aRuim[2] := { { 4999999999, cA }, { 1, cB } }
    a3C := Sobre(a2B, { U_XoCoinbase(3, cA), aRuim })
    a4C := Sobre(a3C, { U_XoCoinbase(4, cA) })
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a3C)) == "aceito", "3C aceito como ramo lateral (empate)")
    nF += U_XoChk(U_XoAceitaBloco(U_XoBlocoTexto(a4C)) == "assinatura", "4C dispara reorganizacao que falha em 3C")
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a3B), "topo volta a 3B")
    nF += U_XoChk(Len(TCSqlQuery("SELECT hash FROM blocos WHERE hash IN ('" + U_XoBlocoHash(a3C) + "', '" + U_XoBlocoHash(a4C) + "')")) == 0, "3C e 4C apagados")
    nF += U_XoChk(Soma(U_XoUtxosDe(cB)) == 15000000000, "UTXO intacto apos falha")

    // Caso 2: tx que gasta saida comum aos dois ramos volta para a mempool.
    Zera()
    a1 := Sobre(aG, { U_XoCoinbase(1, cA) })
    aTx := U_XoAssina({ { { U_XoTxId(a1[7][1]), 0, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    a2A := Sobre(a1, { U_XoCoinbase(2, cA), aTx })
    a2B := Sobre(a1, { U_XoCoinbase(2, cB) })
    a3B := Sobre(a2B, { U_XoCoinbase(3, cB) })
    U_XoAceitaBloco(U_XoBlocoTexto(a1))
    U_XoAceitaBloco(U_XoBlocoTexto(a2A))
    U_XoAceitaBloco(U_XoBlocoTexto(a2B))
    U_XoAceitaBloco(U_XoBlocoTexto(a3B))
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a3B), "caso 2: 3B vira o topo")
    nF += U_XoChk(Len(U_XoMempool(100)) == 1 .And. U_XoTxId(U_XoMempool(100)[1]) == U_XoTxId(aTx), "tx comum volta para a mempool")

    // Desfazer e aplicar so o ramo tem de dar o mesmo UTXO que refazer tudo desde a genese; e, sem
    // os dados para desfazer (banco de versao anterior), o no cai sozinho no caminho completo.
    a2A := Poe(a3B, { U_XoCoinbase(4, cB), aTx })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a2A) .And. Len(U_XoMempool(100)) == 0, "caso 3: tx confirmada no ramo B")
    a1 := Poe(Poe(a3B, { U_XoCoinbase(4, cA) }), { U_XoCoinbase(5, cA) })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a1), "bloco com gasto desfeito")
    nF += U_XoChk(Len(U_XoMempool(100)) == 1, "gasto desfeito volta para a mempool")
    cUtxo := Utxo()
    U_XoReconstroi(U_XoTopo()[2], .T.)
    nF += U_XoChk(!Empty(cUtxo) .And. Utxo() == cUtxo, "UTXO incremental igual ao refeito desde a genese")
    a2A := Poe(Poe(a2A, { U_XoCoinbase(5, cB) }), { U_XoCoinbase(6, cB) })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a2A) .And. Len(U_XoMempool(100)) == 0, "volta ao ramo com a tx: mempool limpa")
    cUtxo := Utxo()
    U_XoReconstroi(U_XoTopo()[2], .T.)
    nF += U_XoChk(Utxo() == cUtxo, "UTXO igual depois de ida e volta")
    TCSqlExec("DELETE FROM desfaz")
    a1 := Poe(Poe(a1, { U_XoCoinbase(6, cA) }), { U_XoCoinbase(7, cA) })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a1), "sem dados para desfazer: troca de ramo pelo caminho completo")
    cUtxo := Utxo()
    U_XoReconstroi(U_XoTopo()[2], .T.)
    nF += U_XoChk(Utxo() == cUtxo, "e com o mesmo UTXO")

    // Gasto duplo: a tx que perdeu sai da mempool quando o bloco com a outra entra.
    aTx := U_XoAssina({ { { U_XoTxId(a1[7][1]), 0, "", "" } }, { { 5000000000, cB } }, 0 }, "alice")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "aceito", "tx na mempool")
    cPerdeu := U_XoTxId(aTx)
    aTx := U_XoAssina({ { { U_XoTxId(a1[7][1]), 0, "", "" } }, { { 5000000000, cA } }, 0 }, "alice")
    nF += U_XoChk(U_XoAceitaTx(U_XoTxTexto(aTx)) == "duplo", "gasto duplo recusado na mempool")
    a1 := Poe(a1, { U_XoCoinbase(8, cA), aTx })
    nF += U_XoChk(U_XoTopo()[2] == U_XoBlocoHash(a1) .And. Len(TCSqlQuery("SELECT id FROM mempool WHERE id = '" + cPerdeu + "'")) == 0 ;
        .And. Len(TCSqlQuery("SELECT id FROM mem_gastos WHERE id = '" + cPerdeu + "'")) == 0, "tx vencida pelo bloco sai da mempool")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Bloco minerado (12 bits) sobre aAnt.
Static Function Sobre(aAnt, aTxs)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), 12, U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 10000000)
Return aB

// Minera com a dificuldade exigida nessa altura e entrega ao no.
Static Function Poe(aAnt, aTxs)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), U_XoBitsPara(aAnt), U_XoRaizTx(aTxs), 0, aTxs }
    aB[6] := U_XoMinera(aB, 0, 100000000)
    U_XoAceitaBloco(U_XoBlocoTexto(aB))
Return aB

Static Function Soma(aU)
    Local nS := 0
    Local nI := Nil
    For nI := 1 To Len(aU)
        nS += aU[nI][3]
    Next
Return nS

Static Function Utxo()
Return TCSqlQuery("SELECT group_concat(t, ',') AS G FROM (SELECT txid || ':' || indice || ':' || valor || ':' || endereco || ':' || altura AS t FROM utxo ORDER BY txid, indice)")[1]["G"]

Static Function Zera()
    TCSqlExec("DROP TABLE blocos")
    TCSqlExec("DROP TABLE cadeia")
    TCSqlExec("DROP TABLE utxo")
    TCSqlExec("DROP TABLE mempool")
    TCSqlExec("DROP TABLE desfaz")
    U_XoBancoInicia()
Return
