// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// charcutaria XOTVS - cadeia em SQLite: blocos, cadeia ativa, UTXO, mempool, fila e peers.
// Todo texto que chega aqui passa por XoCharsetOk antes de ir para o SQL.
#include "nucleo.prw"

#define XO_FUTURO      7200
#define XO_MAX_MEMPOOL 5000
#define XO_DESFAZ      1000     // blocos do topo que podem ser desfeitos sem refazer a cadeia inteira
// So o cabecalho do texto de um bloco (ate o primeiro ~): um bloco cheio passa de 1 MB.
#define XO_SQL_CABECA  "substr(texto, 1, instr(texto || '~', '~') - 1)"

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
    // Saidas que cada bloco gastou, para desfaze-lo; e saidas que a mempool gasta.
    TCSqlExec("CREATE TABLE IF NOT EXISTS desfaz (altura INTEGER, txid TEXT, indice INTEGER, valor INTEGER, endereco TEXT, criada INTEGER, PRIMARY KEY (altura, txid, indice))")
    TCSqlExec("CREATE TABLE IF NOT EXISTS mem_gastos (ref TEXT PRIMARY KEY, id TEXT)")
    TCSqlExec("CREATE INDEX IF NOT EXISTS mem_gastos_id ON mem_gastos (id)")
    TCSqlExec("CREATE TABLE IF NOT EXISTS fila (seq INTEGER PRIMARY KEY AUTOINCREMENT, tipo TEXT, texto TEXT, origem TEXT, tentou INTEGER DEFAULT 0)")
    // Banco de antes da 2.2.1 (se a coluna ja existe, o comando so falha).
    TCSqlExec("ALTER TABLE fila ADD COLUMN tentou INTEGER DEFAULT 0")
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
        U_XoReconstroi(U_XoTopo()[2], .T.)
    EndIf
    RefazMempool()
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
        aIni := U_XoBlocoDeTexto(TCSqlQuery("SELECT " + XO_SQL_CABECA + " AS T FROM blocos WHERE hash = '" + aIni[B_ANT] + "'")[1]["T"])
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
    aR := TCSqlQuery("SELECT " + XO_SQL_CABECA + " AS T, esforco AS E FROM blocos WHERE hash = '" + aB[B_ANT] + "'")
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

// Torna cHashTopo a ponta da cadeia ativa: desfaz os blocos ate o ancestral comum e aplica,
// validando, os do ramo novo. Sem os dados para desfazer (ramo mais fundo que XO_DESFAZ, banco de
// versao anterior) ou com lTudo, refaz cadeia e UTXO desde a genese: mesmo resultado, O(altura).
// Se um bloco falhar, ele e seus descendentes sao apagados e a cadeia volta para o melhor bloco
// restante. Devolve "" ou o codigo de erro do bloco ruim.
User Function XoReconstroi(cHashTopo, lTudo)
    Local aAntigos := {}
    Local nComum := -1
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
        aR := TCSqlQuery("SELECT b.texto AS T, b.anterior AS A, b.altura AS N, c.hash AS H FROM blocos b " + ;
            "LEFT JOIN cadeia c ON c.altura = b.altura AND c.hash = b.hash WHERE b.hash = '" + cHash + "'")
        If lTudo != .T. .And. ValType(aR[1]["H"]) == "C" .And. aR[1]["H"] == cHash
            nComum := Val(cValToChar(aR[1]["N"]))
            aAnt := U_XoBlocoDeTexto(aR[1]["T"])
            Exit
        EndIf
        aAdd(aTextos, aR[1]["T"])
        aAdd(aNovos, cHash)
        If Val(cValToChar(aR[1]["N"])) == 0
            Exit
        EndIf
        cHash := aR[1]["A"]
    EndDo
    aAntigos := HashesAtivos(nComum)
    Abre()
    If nComum < 0
        TCSqlExec("DELETE FROM cadeia")
        TCSqlExec("DELETE FROM utxo")
        TCSqlExec("DELETE FROM desfaz")
    ElseIf !Desfaz(nComum)
        TCSqlExec("ROLLBACK")
        Return U_XoReconstroi(cHashTopo, .T.)
    EndIf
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

// Tira da ponta os blocos acima de nAltura: apaga as saidas que criaram e devolve as que gastaram.
// .F. se faltar dado ou se a soma do UTXO nao bater com o emitido (quem chama desfaz a transacao).
Static Function Desfaz(nAltura)
    Local nH := U_XoTopo()[1]
    Local aB := Nil
    Local nI := Nil
    Local nJ := Nil
    While nH > nAltura
        aB := U_XoBlocoNaAltura(nH)
        For nI := Len(aB[B_TXS]) To 1 Step -1
            TCSqlExec("DELETE FROM utxo WHERE txid = '" + U_XoTxId(aB[B_TXS][nI]) + "'")
            For nJ := 1 To Len(aB[B_TXS][nI][TX_ENT])
                If !TCSqlExec("INSERT INTO utxo (txid, indice, valor, endereco, altura) SELECT txid, indice, valor, endereco, criada FROM desfaz WHERE altura = " + ;
                        Num(nH) + " AND txid = '" + aB[B_TXS][nI][TX_ENT][nJ][E_TXID] + "' AND indice = " + Num(aB[B_TXS][nI][TX_ENT][nJ][E_IDX]))
                    Return .F.
                EndIf
            Next
        Next
        TCSqlExec("DELETE FROM desfaz WHERE altura = " + Num(nH))
        TCSqlExec("DELETE FROM cadeia WHERE altura = " + Num(nH))
        nH--
    EndDo
Return Val(cValToChar(TCSqlQuery("SELECT COALESCE(SUM(valor), 0) AS N FROM utxo")[1]["N"])) == U_XoEmitido(nAltura)

// Hashes da cadeia ativa acima de nAltura.
Static Function HashesAtivos(nAltura)
    Local aR := TCSqlQuery("SELECT hash AS H FROM cadeia WHERE altura > " + Num(nAltura) + " ORDER BY altura")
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
    For nI := 1 To Len(aTx[TX_ENT])
        If Len(TCSqlQuery("SELECT id FROM mem_gastos WHERE ref = '" + Ref(aTx[TX_ENT][nI]) + "'")) > 0
            Return "duplo"
        EndIf
    Next
    TCSqlExec("INSERT INTO mempool (id, texto) VALUES ('" + cId + "', '" + cTexto + "')")
    AnotaGastos(aTx, cId)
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

// Saidas de cEndereco como o /utxos responde ("txid:indice:valor:altura,..."). Montado pelo banco:
// juntar aqui as 13 mil saidas de um minerador custava 5 s de CPU por pedido.
User Function XoUtxosTexto(cEndereco)
    Local aR := Nil
    If ValType(cEndereco) != "C" .Or. !EhHex64(cEndereco)
        Return ""
    EndIf
    aR := TCSqlQuery("SELECT COALESCE(group_concat(t, ','), '') AS G FROM (SELECT txid || ':' || indice || ':' || valor || ':' || altura AS t " + ;
        "FROM utxo WHERE endereco = '" + cEndereco + "' ORDER BY txid, indice)")
Return aR[1]["G"]

// Saidas gastas pelas txs da mempool, como "txid:indice".
User Function XoGastosMempool()
    Local aR := TCSqlQuery("SELECT ref AS R FROM mem_gastos")
    Local aG := {}
    Local nI := Nil
    For nI := 1 To Len(aR)
        aAdd(aG, aR[nI]["R"])
    Next
Return aG

Static Function Ref(aEnt)
Return aEnt[E_TXID] + ":" + Num(aEnt[E_IDX])

Static Function AnotaGastos(aTx, cId)
    Local nI := Nil
    For nI := 1 To Len(aTx[TX_ENT])
        TCSqlExec("INSERT OR IGNORE INTO mem_gastos (ref, id) VALUES ('" + Ref(aTx[TX_ENT][nI]) + "', '" + cId + "')")
    Next
Return

// Na partida: a mempool pode ter sido escrita por versao sem mem_gastos. Reentra pela validacao,
// o que tambem descarta as txs que nao valem mais.
Static Function RefazMempool()
    Local aR := TCSqlQuery("SELECT texto AS T FROM mempool ORDER BY rowid")
    Local nI := Nil
    Abre()
    TCSqlExec("DELETE FROM mempool")
    TCSqlExec("DELETE FROM mem_gastos")
    For nI := 1 To Len(aR)
        U_XoAceitaTx(aR[nI]["T"])
    Next
    TCSqlExec("COMMIT")
Return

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

// Como XoBlocosDesde, ja juntos por virgula e ate nBytes (sempre ao menos um bloco).
User Function XoBlocosTexto(nAltura, nMax, nBytes)
    Local aR := TCSqlQuery("SELECT COALESCE(group_concat(t, ','), '') AS G FROM (SELECT t, a, n, SUM(LENGTH(t)) OVER (ORDER BY a) AS s FROM " + ;
        "(SELECT b.texto AS t, c.altura AS a, ROW_NUMBER() OVER (ORDER BY c.altura) AS n FROM cadeia c JOIN blocos b ON b.hash = c.hash " + ;
        "WHERE c.altura >= " + Num(nAltura) + " AND c.altura < " + Num(nAltura + nMax) + ") ORDER BY a) WHERE n = 1 OR s <= " + Num(nBytes))
Return aR[1]["G"]

// Bloco do topo sem as txs: para dificuldade, horario e hash.
User Function XoCabecaTopo()
Return U_XoBlocoDeTexto(TCSqlQuery("SELECT " + XO_SQL_CABECA + " AS T FROM blocos WHERE hash = '" + U_XoTopo()[2] + "'")[1]["T"])

User Function XoBlocoNaAltura(nAltura)
    Local aT := U_XoBlocosDesde(nAltura, 1)
    If Len(aT) == 0
        Return Nil
    EndIf
Return U_XoBlocoDeTexto(aT[1])

// Liga o bloco (ja validado) na ponta: blocos, cadeia, UTXO e mempool, numa transacao.
Static Function Aplica(aB, nEsforco)
    Local cHash := U_XoBlocoHash(aB)
    Abre()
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
            TCSqlExec("INSERT OR REPLACE INTO desfaz (altura, txid, indice, valor, endereco, criada) SELECT " + Num(aB[B_ALT]) + ;
                ", txid, indice, valor, endereco, altura FROM utxo WHERE txid = '" + aTx[TX_ENT][nJ][E_TXID] + "' AND indice = " + Num(aTx[TX_ENT][nJ][E_IDX]))
            // Tx da mempool que gasta a mesma saida nunca mais vale: sem isto ela ficaria la para sempre.
            TCSqlExec("DELETE FROM mempool WHERE id IN (SELECT id FROM mem_gastos WHERE ref = '" + Ref(aTx[TX_ENT][nJ]) + "')")
            TCSqlExec("DELETE FROM mem_gastos WHERE id IN (SELECT id FROM mem_gastos WHERE ref = '" + Ref(aTx[TX_ENT][nJ]) + "')")
            TCSqlExec("DELETE FROM utxo WHERE txid = '" + aTx[TX_ENT][nJ][E_TXID] + "' AND indice = " + Num(aTx[TX_ENT][nJ][E_IDX]))
        Next
        For nJ := 1 To Len(aTx[TX_SAI])
            TCSqlExec("INSERT INTO utxo (txid, indice, valor, endereco, altura) VALUES ('" + cId + "', " + Num(nJ - 1) + ", " + ;
                Num(aTx[TX_SAI][nJ][S_VALOR]) + ", '" + aTx[TX_SAI][nJ][S_END] + "', " + Num(aB[B_ALT]) + ")")
        Next
    Next
    TCSqlExec("DELETE FROM desfaz WHERE altura <= " + Num(aB[B_ALT] - XO_DESFAZ))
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

// Abre a transacao de escrita. Se outra conexao segura o banco alem dos 5 s de espera, insiste:
// seguir sem ela gravaria o bloco comando a comando.
Static Function Abre()
    While !TCSqlExec("BEGIN IMMEDIATE")
        Sleep(100)
    EndDo
Return
