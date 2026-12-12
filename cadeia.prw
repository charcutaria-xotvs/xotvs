// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - cadeia em SQLite: blocos, cadeia ativa, UTXO, mempool, fila e peers.
// Todo texto que chega aqui passa por XoCharsetOk antes de ir para o SQL.
#include "nucleo.prw"

#define XO_FUTURO      7200
#define XO_MAX_MEMPOOL 5000

// Cria as tabelas e a genese. Devolve "", "rede" se XOTVS_REDE e desconhecida ou se o
// banco foi criado para outra rede (reaproveita-lo apagaria a cadeia na primeira
// reorganizacao).
User Function XoBancoInicia()
    Local aR := Nil
    TCSqlExec("CREATE TABLE IF NOT EXISTS blocos (hash TEXT PRIMARY KEY, altura INTEGER, anterior TEXT, esforco INTEGER, texto TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS cadeia (altura INTEGER PRIMARY KEY, hash TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS utxo (txid TEXT, indice INTEGER, valor INTEGER, endereco TEXT, altura INTEGER, PRIMARY KEY (txid, indice))")
    TCSqlExec("CREATE INDEX IF NOT EXISTS utxo_end ON utxo (endereco)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS mempool (id TEXT PRIMARY KEY, texto TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS fila (seq INTEGER PRIMARY KEY AUTOINCREMENT, tipo TEXT, texto TEXT, origem TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS peers (endereco TEXT PRIMARY KEY, falhas INTEGER DEFAULT 0)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS config (chave TEXT PRIMARY KEY, valor TEXT)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS torneira (endereco TEXT, ip TEXT, dia TEXT)")
    If U_XoRede() == Nil
        Return "rede"
    EndIf
    aR := TCSqlQuery("SELECT valor AS V FROM config WHERE chave = 'rede'")
    If Len(aR) == 0
        TCSqlExec("INSERT INTO config (chave, valor) VALUES ('rede', '" + U_XoRede()[1] + "')")
    ElseIf cValToChar(aR[1]["V"]) != U_XoRede()[1]
        Return "rede"
    EndIf
    If Len(TCSqlQuery("SELECT altura FROM cadeia WHERE altura = 0")) == 0
        Aplica(U_XoGenese(), U_XoEsforco(U_XoGenese()[B_DIF]))
    EndIf
    // Banco de antes da altura no utxo: cria a coluna e refaz o utxo pela cadeia ativa.
    If Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM pragma_table_info('utxo') WHERE name = 'altura'")[1]["N"])) == 0
        TCSqlExec("ALTER TABLE utxo ADD COLUMN altura INTEGER")
        U_XoReconstroi(U_XoTopo()[2])
    EndIf
Return ""

// { nAltura, cHash, nEsforcoAcumulado } do topo da cadeia ativa.
User Function XoTopo()
    Local aR := TCSqlQuery("SELECT c.altura AS A, c.hash AS H, b.esforco AS E FROM cadeia c JOIN blocos b ON b.hash = c.hash ORDER BY c.altura DESC LIMIT 1")
Return { Val(cValToChar(aR[1]["A"])), aR[1]["H"], Val(cValToChar(aR[1]["E"])) }

// Dificuldade (bits) exigida do bloco que vem depois de aAnt: a do anterior, reajustada
// quando a nova altura fecha uma janela. A janela mede do bloco nAltura-nJanela ate aAnt,
// seguindo os anteriores pelo ramo de aAnt (vale para ramos laterais).
User Function XoBitsPara(aAnt)
    Local aRede := U_XoRede()
    Local nH := aAnt[B_ALT] + 1
    Local aIni := aAnt
    Local nI := Nil
    If aRede[2] == 0
        Return aRede[4]
    EndIf
    If Mod(nH, aRede[2]) != 0
        Return aAnt[B_DIF]
    EndIf
    For nI := 1 To aRede[2] - 1
        aIni := U_XoBlocoDeTexto(TCSqlQuery("SELECT texto AS T FROM blocos WHERE hash = '" + aIni[B_ANT] + "'")[1]["T"])
    Next
Return U_XoRetarget(aAnt[B_DIF], U_XoSegundos(aAnt[B_TS]) - U_XoSegundos(aIni[B_TS]), (aRede[2] - 1) * aRede[3], aRede[4])

// { nValor, cEndereco } da saida nao gasta, ou Nil.
User Function XoBuscaUtxo(cTxid, nIndice)
    Local aR := TCSqlQuery("SELECT valor AS V, endereco AS E FROM utxo WHERE txid = '" + cTxid + "' AND indice = " + Num(nIndice))
    If Len(aR) == 0
        Return Nil
    EndIf
Return { Val(cValToChar(aR[1]["V"])), aR[1]["E"] }

// "aceito", "conhecido", "orfao" ou codigo de erro.
User Function XoAceitaBloco(cTexto)
    Local aB := Nil
    Local cHash := ""
    Local aAnt := Nil
    Local aR := Nil
    Local cErro := ""
    If !U_XoCharsetOk(cTexto)
        Return "charset"
    EndIf
    aB := U_XoBlocoDeTexto(cTexto)
    If aB == Nil
        Return "formato"
    EndIf
    If U_XoSegundos(aB[B_TS]) > U_XoSegundos(U_XoAgoraUTC()) + XO_FUTURO
        Return "futuro"
    EndIf
    cHash := U_XoBlocoHash(aB)
    If Len(TCSqlQuery("SELECT hash FROM blocos WHERE hash = '" + cHash + "'")) > 0
        Return "conhecido"
    EndIf
    cErro := U_XoCheckpointErro(aB[B_ALT], cHash, U_XoTopo()[1], U_XoRede()[6])
    If !Empty(cErro)
        Return cErro
    EndIf
    aR := TCSqlQuery("SELECT texto AS T, esforco AS E FROM blocos WHERE hash = '" + aB[B_ANT] + "'")
    If Len(aR) == 0
        // Orfao sem prova de esforco e lixo: nao vale um download do peer de origem.
        If aB[B_DIF] < U_XoRede()[4] .Or. !U_XoEsforcoOk(cHash, aB[B_DIF])
            Return "esforco"
        EndIf
        Return "orfao"
    EndIf
    aAnt := U_XoBlocoDeTexto(aR[1]["T"])
    If aB[B_ANT] == U_XoTopo()[2]
        cErro := U_XoValidaBloco(aB, aAnt, {|cTx, nI| U_XoBuscaUtxo(cTx, nI) }, U_XoBitsPara(aAnt))
        If !Empty(cErro)
            Return cErro
        EndIf
        Aplica(aB, Val(cValToChar(aR[1]["E"])) + U_XoEsforco(aB[B_DIF]))
        Return "aceito"
    EndIf
    // Ramo lateral: so o cabecalho e validado agora; as txs, quando o ramo virar a cadeia ativa.
    cErro := ValidaCabecalho(aB, aAnt)
    If !Empty(cErro)
        Return cErro
    EndIf
    GravaBloco(aB, cHash, Val(cValToChar(aR[1]["E"])) + U_XoEsforco(aB[B_DIF]))
    If Val(cValToChar(aR[1]["E"])) + U_XoEsforco(aB[B_DIF]) > U_XoTopo()[3]
        cErro := U_XoReconstroi(cHash)
        If !Empty(cErro)
            Return cErro
        EndIf
    EndIf
Return "aceito"

// Torna cHashTopo a ponta da cadeia ativa, refazendo cadeia e UTXO desde a genese e
// validando tudo. Se um bloco falhar, ele e seus descendentes sao apagados e a cadeia
// volta para o melhor bloco restante. Devolve "" ou o codigo de erro do bloco ruim.
// ponytail: reconstroi o UTXO do zero, O(altura); incremental se ficar lento
User Function XoReconstroi(cHashTopo)
    Local aAntigos := HashesAtivos()
    Local aTextos := {}
    Local aNovos := {}
    Local cHash := cHashTopo
    Local aR := Nil
    Local aB := Nil
    Local aAnt := Nil
    Local cErro := ""
    Local nI := Nil
    Local nJ := Nil
    While .T.
        aR := TCSqlQuery("SELECT texto AS T, anterior AS A, altura AS N FROM blocos WHERE hash = '" + cHash + "'")
        aAdd(aTextos, aR[1]["T"])
        aAdd(aNovos, cHash)
        If Val(cValToChar(aR[1]["N"])) == 0
            Exit
        EndIf
        cHash := aR[1]["A"]
    EndDo
    TCSqlExec("BEGIN IMMEDIATE")
    TCSqlExec("DELETE FROM cadeia")
    TCSqlExec("DELETE FROM utxo")
    For nI := Len(aTextos) To 1 Step -1
        aB := U_XoBlocoDeTexto(aTextos[nI])
        If aAnt != Nil
            cErro := U_XoValidaBloco(aB, aAnt, {|cTx, nIdx| U_XoBuscaUtxo(cTx, nIdx) }, U_XoBitsPara(aAnt))
            If !Empty(cErro)
                TCSqlExec("ROLLBACK")
                ApagaRamo(aNovos[nI])
                U_XoReconstroi(TCSqlQuery("SELECT hash AS H FROM blocos ORDER BY esforco DESC, rowid ASC LIMIT 1")[1]["H"])
                Return cErro
            EndIf
        EndIf
        TCSqlExec("INSERT INTO cadeia (altura, hash) VALUES (" + Num(aB[B_ALT]) + ", '" + aNovos[nI] + "')")
        AplicaTxs(aB)
        aAnt := aB
    Next
    TCSqlExec("COMMIT")
    // Txs dos blocos abandonados voltam para a mempool se ainda forem validas.
    For nI := 1 To Len(aAntigos)
        If aScan(aNovos, aAntigos[nI]) == 0
            aB := U_XoBlocoDeTexto(TCSqlQuery("SELECT texto AS T FROM blocos WHERE hash = '" + aAntigos[nI] + "'")[1]["T"])
            For nJ := 2 To Len(aB[B_TXS])
                U_XoAceitaTx(U_XoTxTexto(aB[B_TXS][nJ]))
            Next
        EndIf
    Next
Return ""

Static Function HashesAtivos()
    Local aR := TCSqlQuery("SELECT hash AS H FROM cadeia ORDER BY altura")
    Local aH := {}
    Local nI := Nil
    For nI := 1 To Len(aR)
        aAdd(aH, aR[nI]["H"])
    Next
Return aH

// Apaga o bloco cHash e todos os que descendem dele.
Static Function ApagaRamo(cHash)
    Local aR := TCSqlQuery("SELECT hash AS H FROM blocos WHERE anterior = '" + cHash + "'")
    Local nI := Nil
    For nI := 1 To Len(aR)
        ApagaRamo(aR[nI]["H"])
    Next
    TCSqlExec("DELETE FROM blocos WHERE hash = '" + cHash + "'")
Return

// "aceito", "conhecido" ou codigo de erro (inclui "duplo" contra a mempool).
User Function XoAceitaTx(cTexto)
    Local aTx := Nil
    Local cId := ""
    Local cErro := ""
    Local aGastos := Nil
    Local nI := Nil
    If !U_XoCharsetOk(cTexto)
        Return "charset"
    EndIf
    aTx := U_XoTxDeTexto(cTexto)
    If aTx == Nil
        Return "formato"
    EndIf
    cId := U_XoTxId(aTx)
    If Len(TCSqlQuery("SELECT id FROM mempool WHERE id = '" + cId + "'")) > 0
        Return "conhecido"
    EndIf
    If Val(cValToChar(TCSqlQuery("SELECT COUNT(*) AS N FROM mempool")[1]["N"])) >= XO_MAX_MEMPOOL
        Return "cheia"
    EndIf
    cErro := U_XoValidaTx(aTx, {|cTx, nIdx| U_XoBuscaUtxo(cTx, nIdx) })
    If !Empty(cErro)
        Return cErro
    EndIf
    aGastos := GastosMempool()
    For nI := 1 To Len(aTx[TX_ENT])
        If aScan(aGastos, aTx[TX_ENT][nI][E_TXID] + ":" + Num(aTx[TX_ENT][nI][E_IDX])) > 0
            Return "duplo"
        EndIf
    Next
    TCSqlExec("INSERT INTO mempool (id, texto) VALUES ('" + cId + "', '" + cTexto + "')")
Return "aceito"

// Ate nMax txs da mempool, validas contra o UTXO atual e sem conflito entre si.
// ponytail: revalida a mempool inteira a cada chamada; indice de gastos se ficar lenta
User Function XoMempool(nMax)
    Local aR := TCSqlQuery("SELECT texto AS T FROM mempool ORDER BY rowid")
    Local aTxs := {}
    Local aUsados := {}
    Local aTx := Nil
    Local lOk := .F.
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aR)
        If Len(aTxs) >= nMax
            Exit
        EndIf
        aTx := U_XoTxDeTexto(aR[nI]["T"])
        If aTx == Nil .Or. !Empty(U_XoValidaTx(aTx, {|cTx, nIdx| U_XoBuscaUtxo(cTx, nIdx) }))
            Loop
        EndIf
        lOk := .T.
        For nJ := 1 To Len(aTx[TX_ENT])
            If aScan(aUsados, aTx[TX_ENT][nJ][E_TXID] + ":" + Num(aTx[TX_ENT][nJ][E_IDX])) > 0
                lOk := .F.
            EndIf
        Next
        If lOk
            For nJ := 1 To Len(aTx[TX_ENT])
                aAdd(aUsados, aTx[TX_ENT][nJ][E_TXID] + ":" + Num(aTx[TX_ENT][nJ][E_IDX]))
            Next
            aAdd(aTxs, aTx)
        EndIf
    Next
Return aTxs

// { { cTxid, nIndice, nValor }, ... } das saidas nao gastas de cEndereco.
User Function XoUtxosDe(cEndereco)
    Local aR := Nil
    Local aU := {}
    Local nI := Nil
    If ValType(cEndereco) != "C" .Or. !EhHex64(cEndereco)
        Return {}
    EndIf
    aR := TCSqlQuery("SELECT txid AS T, indice AS I, valor AS V, altura AS A FROM utxo WHERE endereco = '" + cEndereco + "' ORDER BY txid, indice")
    For nI := 1 To Len(aR)
        aAdd(aU, { aR[nI]["T"], Val(cValToChar(aR[nI]["I"])), Val(cValToChar(aR[nI]["V"])), Val(cValToChar(aR[nI]["A"])) })
    Next
Return aU

// Saidas gastas pelas txs da mempool, como "txid:indice".
User Function XoGastosMempool()
    Local aM := U_XoMempool(XO_MAX_MEMPOOL)
    Local aG := {}
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aM)
        For nJ := 1 To Len(aM[nI][TX_ENT])
            aAdd(aG, aM[nI][TX_ENT][nJ][E_TXID] + ":" + Num(aM[nI][TX_ENT][nJ][E_IDX]))
        Next
    Next
Return aG

// Textos dos blocos da cadeia ativa a partir de nAltura, em ordem crescente.
User Function XoBlocosDesde(nAltura, nMax)
    Local aR := TCSqlQuery("SELECT b.texto AS T FROM cadeia c JOIN blocos b ON b.hash = c.hash WHERE c.altura >= " + ;
        Num(nAltura) + " ORDER BY c.altura LIMIT " + Num(nMax))
    Local aT := {}
    Local nI := Nil
    For nI := 1 To Len(aR)
        aAdd(aT, aR[nI]["T"])
    Next
Return aT

User Function XoBlocoNaAltura(nAltura)
    Local aT := U_XoBlocosDesde(nAltura, 1)
    If Len(aT) == 0
        Return Nil
    EndIf
Return U_XoBlocoDeTexto(aT[1])

// Liga o bloco (ja validado) na ponta: blocos, cadeia, UTXO e mempool, numa transacao.
Static Function Aplica(aB, nEsforco)
    Local cHash := U_XoBlocoHash(aB)
    TCSqlExec("BEGIN IMMEDIATE")
    GravaBloco(aB, cHash, nEsforco)
    TCSqlExec("INSERT INTO cadeia (altura, hash) VALUES (" + Num(aB[B_ALT]) + ", '" + cHash + "')")
    AplicaTxs(aB)
    TCSqlExec("COMMIT")
Return

Static Function AplicaTxs(aB)
    Local aTx := Nil
    Local cId := ""
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aB[B_TXS])
        aTx := aB[B_TXS][nI]
        cId := U_XoTxId(aTx)
        For nJ := 1 To Len(aTx[TX_ENT])
            TCSqlExec("DELETE FROM utxo WHERE txid = '" + aTx[TX_ENT][nJ][E_TXID] + "' AND indice = " + Num(aTx[TX_ENT][nJ][E_IDX]))
        Next
        For nJ := 1 To Len(aTx[TX_SAI])
            TCSqlExec("INSERT INTO utxo (txid, indice, valor, endereco, altura) VALUES ('" + cId + "', " + Num(nJ - 1) + ", " + ;
                Num(aTx[TX_SAI][nJ][S_VALOR]) + ", '" + aTx[TX_SAI][nJ][S_END] + "', " + Num(aB[B_ALT]) + ")")
        Next
        TCSqlExec("DELETE FROM mempool WHERE id = '" + cId + "'")
    Next
Return

Static Function GravaBloco(aB, cHash, nEsforco)
    TCSqlExec("INSERT INTO blocos (hash, altura, anterior, esforco, texto) VALUES ('" + cHash + "', " + Num(aB[B_ALT]) + ;
        ", '" + aB[B_ANT] + "', " + Num(nEsforco) + ", '" + U_XoBlocoTexto(aB) + "')")
Return

// Regras de bloco que nao dependem do UTXO.
Static Function ValidaCabecalho(aB, aAnt)
    If aB[B_ALT] != aAnt[B_ALT] + 1
        Return "altura"
    EndIf
    If Val(aB[B_TS]) < Val(aAnt[B_TS])
        Return "timestamp"
    EndIf
    If aB[B_DIF] != U_XoBitsPara(aAnt)
        Return "dificuldade"
    EndIf
    If !U_XoEsforcoOk(U_XoBlocoHash(aB), aB[B_DIF])
        Return "esforco"
    EndIf
    If Len(aB[B_TXS]) > XO_MAX_TXS + 1
        Return "tamanho"
    EndIf
    If aB[B_RAIZ] != U_XoRaizTx(aB[B_TXS])
        Return "raiz"
    EndIf
Return ""

Static Function GastosMempool()
    Local aR := TCSqlQuery("SELECT texto AS T FROM mempool")
    Local aG := {}
    Local aTx := Nil
    Local nI := Nil
    Local nJ := Nil
    For nI := 1 To Len(aR)
        aTx := U_XoTxDeTexto(aR[nI]["T"])
        If aTx != Nil
            For nJ := 1 To Len(aTx[TX_ENT])
                aAdd(aG, aTx[TX_ENT][nJ][E_TXID] + ":" + Num(aTx[TX_ENT][nJ][E_IDX]))
            Next
        EndIf
    Next
Return aG
