#include "afirma.prw"
#include "../tokens.prw"
#include "../indice.prw"

// Testes do indice de transacoes: tx, historico, paginas, reorganizacao, falha de gravacao.
User Function TesteIndice()
    Local nF := 0
    Local cA := ""
    Local cB := ""
    Local cId := ""
    Local cAntes := ""
    Local aG := U_XoGenese()
    Local aTx := Nil
    Local aI := Nil
    Local aH := Nil
    Local aH2 := Nil
    Local a1 := Nil
    Local a2 := Nil
    Local a3 := Nil
    Local nI := Nil

    PQCKeyGen("ML-DSA-65+Ed25519", "alice")
    PQCKeyGen("ML-DSA-65+Ed25519", "bob")
    cA := U_XoEndereco(U_XoChavePub("alice"))
    cB := U_XoEndereco(U_XoChavePub("bob"))
    U_XoBancoInicia()
    U_XoIdxInicia()
    U_XoIdxInicia()
    nF += U_XoChk(U_XoIdxAltura() == -1, "nada indexado no inicio")

    // --- coinbase, pagamento com duas saidas para o mesmo endereco e troco
    a1 := Poe(aG, { U_XoCoinbase(1, cA) })
    aTx := U_XoAssina({ { { U_XoTxId(a1[7][1]), 0, "", "" } }, { { 100, cB }, { 50, cB }, { 5000000000 - 150, cA } }, 0 }, "alice")
    cId := U_XoTxId(aTx)
    a2 := Poe(a1, { U_XoCoinbase(2, cB), aTx })
    nF += U_XoChk(U_XoIdxIndexa(50) == 3 .And. U_XoIdxAltura() == 2, "indexa genese e 2 blocos")
    aI := U_XoIdxTx(cId)
    nF += U_XoChk(aI != Nil .And. aI[1] == 2 .And. aI[2] == 2 .And. aI[3] == a2[3], "tx: altura, posicao e horario")
    nF += U_XoChk(Len(aI[4]) == 1 .And. aI[4][1] == U_XoTxId(a1[7][1]) + ":0:5000000000:" + cA .And. aI[6] == 1, "tx: entrada com valor e dono")
    nF += U_XoChk(Len(aI[5]) == 3 .And. aI[5][1] == "100:" + cB .And. aI[5][3] == "4999999850:" + cA .And. aI[7] == 3, "tx: saidas na ordem")
    aI := U_XoIdxTx(U_XoTxId(a1[7][1]))
    nF += U_XoChk(aI[1] == 1 .And. aI[6] == 0 .And. aI[7] == 1, "coinbase: sem entradas")
    aH := U_XoIdxHistorico(cA, "")
    nF += U_XoChk(Len(aH[1]) == 2 .And. aH[2] == "" .And. aH[1][1] == "2:2:" + a2[3] + ":" + cId + ":4999999850:5000000000" .And. ;
        aH[1][2] == "1:1:" + a1[3] + ":" + U_XoTxId(a1[7][1]) + ":5000000000:0", "historico de quem pagou")
    aH := U_XoIdxHistorico(cB, "")
    nF += U_XoChk(Len(aH[1]) == 2 .And. Right(aH[1][1], 6) == ":150:0", "duas saidas na mesma tx viram um movimento")
    nF += U_XoChk(Confere(), "recebido menos gasto igual ao UTXO")
    nF += U_XoChk(U_XoIdxIndexa(50) == 0, "sem bloco novo: nada a fazer")

    // --- entrada hostil
    nF += U_XoChk(U_XoIdxTx("x' OR '1'='1") == Nil .And. U_XoIdxTx(Nil) == Nil .And. U_XoIdxTx(Replicate("ab", 32)) == Nil, "id invalido ou inexistente")
    nF += U_XoChk(U_XoIdxHistorico("x' OR '1'='1", "") == Nil .And. U_XoIdxHistorico(cA, "1") == Nil .And. U_XoIdxHistorico(cA, "1:2:3") == Nil .And. ;
        U_XoIdxHistorico(cA, "1:2) OR (1=1") == Nil .And. U_XoIdxHistorico(cA, "-1:0") == Nil .And. ;
        U_XoIdxHistorico(cA, ":") == Nil .And. U_XoIdxHistorico(cA, Nil) == Nil, "endereco ou cursor invalido")
    nF += U_XoChk(Len(U_XoIdxHistorico(Replicate("ab", 32), "")[1]) == 0, "endereco sem movimento: lista vazia")

    // --- um bloco por vez da o mesmo estado
    cAntes := Estado()
    ZeraIdx()
    While U_XoIdxIndexa(1) == 1
    EndDo
    nF += U_XoChk(U_XoIdxAltura() == 2 .And. Estado() == cAntes, "reindexar do zero da o mesmo estado")

    // --- falha de gravacao: nada muda, e a proxima vez acerta
    ZeraIdx()
    TCSqlExec("CREATE TRIGGER trava BEFORE INSERT ON idx_mov BEGIN SELECT RAISE(ABORT, 'x'); END")
    nF += U_XoChk(U_XoIdxIndexa(50) == 0 .And. U_XoIdxAltura() == -1 .And. U_XoIdxTx(cId) == Nil, "falha ao gravar desfaz o lote")
    TCSqlExec("DROP TRIGGER trava")
    nF += U_XoChk(U_XoIdxIndexa(50) == 3 .And. Estado() == cAntes, "lote refeito depois da falha")

    // --- indice que derruba o job: na terceira queda o no parte sem ele, e depois tenta de novo
    nF += U_XoChk(U_XoIdxInicia() .And. Quedas() == 0, "lote completo, ou desfeito, nao conta como queda")
    TCSqlExec("INSERT INTO config (chave, valor) VALUES ('idx_quedas', '3')")
    nF += U_XoChk(!U_XoIdxInicia() .And. U_XoIdxInicia(), "tres quedas: parte sem o indice; a partida seguinte tenta")
    TCSqlExec("DELETE FROM config WHERE chave = 'idx_quedas'")

    // --- reorganizacao: o gasto e desfeito e a tx volta em outra altura
    a2 := Poe(a1, { U_XoCoinbase(2, cB) })
    a3 := Poe(a2, { U_XoCoinbase(3, cB) })
    nF += U_XoChk(U_XoIdxIndexa(50) == 2 .And. U_XoIdxTx(cId) == Nil .And. Len(U_XoIdxHistorico(cA, "")[1]) == 1 .And. Confere(), "ramo perdedor desfeito")
    a3 := Poe(a3, { U_XoCoinbase(4, cB), U_XoMempool(10)[1] })
    U_XoIdxIndexa(50)
    nF += U_XoChk(U_XoIdxTx(cId) != Nil .And. U_XoIdxTx(cId)[1] == 4 .And. Confere(), "tx na altura nova")
    // Estado depois da reorganizacao igual ao de quem indexou so a cadeia final.
    cAntes := Estado()
    ZeraIdx()
    U_XoIdxIndexa(50)
    nF += U_XoChk(Estado() == cAntes, "depois da reorganizacao: igual a reindexar do zero")

    // --- paginas: 60 blocos a mais para bob, gravados sem minerar (a dificuldade subiria)
    For nI := 5 To 64
        Falso(nI, cB)
    Next
    While U_XoIdxIndexa(50) > 0
    EndDo
    aH := U_XoIdxHistorico(cB, "")
    aH2 := U_XoIdxHistorico(cB, aH[2])
    nF += U_XoChk(Len(aH[1]) == 50 .And. aH[2] == "15:1" .And. Left(aH[1][1], 5) == "64:1:", "primeira pagina com 50 e cursor")
    nF += U_XoChk(Len(aH2[1]) == 14 .And. aH2[2] == "" .And. Left(aH2[1][1], 5) == "14:1:", "segunda pagina continua sem repetir nem pular")
    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// .T. se, para todo endereco, recebido - gasto do historico e a soma do UTXO.
Static Function Confere()
Return Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM (SELECT endereco, SUM(v) AS s FROM (" + ;
    "SELECT endereco, recebido - gasto AS v FROM idx_mov UNION ALL SELECT endereco, -valor FROM utxo) GROUP BY endereco HAVING s <> 0)")[1]["N"])) == 0

Static Function Estado()
Return Lista("SELECT txid || altura || '.' || pos AS L FROM idx_tx ORDER BY txid") + ;
    Lista("SELECT txid || indice || endereco || valor || '.' || altura || '.' || pos || '.' || COALESCE(gasta_alt, '-') || '.' || COALESCE(gasta_pos, '-') AS L FROM idx_sai ORDER BY txid, indice") + ;
    Lista("SELECT endereco || altura || '.' || pos || '.' || recebido || '.' || gasto AS L FROM idx_mov ORDER BY endereco, altura, pos")

Static Function Lista(cSql)
    Local aR := TCSqlQuery(cSql)
    Local cRet := ""
    Local nI := Nil
    For nI := 1 To Len(aR)
        cRet += aR[nI]["L"] + ";"
    Next
Return cRet

Static Function ZeraIdx()
    TCSqlExec("DROP TABLE idx_blocos")
    TCSqlExec("DROP TABLE idx_tx")
    TCSqlExec("DROP TABLE idx_sai")
    TCSqlExec("DROP TABLE idx_mov")
    U_XoIdxInicia()
Return

// Bloco so com a coinbase, gravado direto na cadeia, sem consenso.
Static Function Falso(nAlt, cEnd)
    Local cTexto := U_XoBlocoTexto({ nAlt, Replicate("0", 64), "20261206000000", 12, Replicate("0", 64), 0, { U_XoCoinbase(nAlt, cEnd) } })
    Local cHash := U_XoBlocoHash(U_XoBlocoDeTexto(cTexto))
    TCSqlExec("INSERT INTO blocos (hash, altura, anterior, esforco, texto) VALUES ('" + cHash + "', " + Num(nAlt) + ", '', 0, '" + cTexto + "')")
    TCSqlExec("INSERT INTO cadeia (altura, hash) VALUES (" + Num(nAlt) + ", '" + cHash + "')")
Return

// Minera um bloco sobre aAnt, com os bits que a rede pede, e o entrega a cadeia.
Static Function Poe(aAnt, aTxs)
    Local nBits := U_XoBitsPara(aAnt)
    Local aB := { aAnt[1] + 1, U_XoBlocoHash(aAnt), U_XoAgoraUTC(), nBits, U_XoRaizTx(aTxs), 0, aTxs }
    Local cRes := ""
    aB[6] := U_XoMinera(aB, 0, 100000000)
    cRes := U_XoAceitaBloco(U_XoBlocoTexto(aB))
    If cRes != "aceito"
        UserException("bloco de teste recusado: " + cRes)
    EndIf
Return aB
