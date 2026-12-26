#include "afirma.prw"
#include "../nucleo.prw"

// Regras do protocolo 2: esforco em bits, reajuste de dificuldade, relogio UTC,
// recompensa com halving, emissao maxima e enderecos de peer.
User Function TesteRegras()
    Local aCp := Nil
    Local aU := Nil
    Local aP := Nil
    Local nF := 0
    Local aG := Nil

    // --- genese da rede de teste 1
    aG := { 0, XO_GENESE_ANT, XO_GENESE_TS, XO_GENESE_BITS, SHA256(""), XO_GENESE_NONCE, {} }
    nF += U_XoChk(XO_GENESE_ANT == SHA256("charcutaria XOTVS | rede de teste 1 | 2026-12-06"), "genese ancorada na frase")
    nF += U_XoChk(U_XoBlocoHash(aG) == "000000b9074e1fe5908a075956cefa3a19b17d315735828564eafa318b440bbf" .And. U_XoEsforcoOk(U_XoBlocoHash(aG), 24), "genese da rede de teste 1")

    // --- esforco em bits (zeros binarios no inicio do hash)
    nF += U_XoChk(U_XoEsforcoOk(PadR("000abc", 64, "0"), 12) .And. !U_XoEsforcoOk(PadR("00abc0", 64, "0"), 12), "12 bits = 3 zeros hex")
    nF += U_XoChk(U_XoEsforcoOk(PadR("007f", 64, "0"), 9) .And. !U_XoEsforcoOk(PadR("0080", 64, "0"), 9), "9 bits: 2 zeros e digito < 8")
    nF += U_XoChk(U_XoEsforcoOk(PadR("1f", 64, "0"), 3) .And. !U_XoEsforcoOk(PadR("2f", 64, "0"), 3) .And. U_XoEsforcoOk(PadR("ff", 64, "0"), 0), "bits parciais no primeiro digito")
    nF += U_XoChk(U_XoEsforco(10) == 1024 .And. U_XoEsforco(24) == 16 ^ 6, "esforco = 2^bits")

    // --- reajuste: (bits atuais, segundos da janela, segundos esperados, piso)
    nF += U_XoChk(U_XoRetarget(20, 1740, 1740, 16) == 20, "no alvo nao muda")
    nF += U_XoChk(U_XoRetarget(20, 870, 1740, 16) == 21, "2x mais rapido: +1 bit")
    nF += U_XoChk(U_XoRetarget(20, 3480, 1740, 16) == 19, "2x mais lento: -1 bit")
    nF += U_XoChk(U_XoRetarget(20, 1300, 1740, 16) == 20, "1,34x mais rapido fica na faixa morta")
    nF += U_XoChk(U_XoRetarget(20, 0, 1740, 16) == 24, "no maximo +4 bits por janela")
    nF += U_XoChk(U_XoRetarget(20, 999999, 1740, 16) == 16, "nunca abaixo do piso")
    nF += U_XoChk(U_XoRetarget(17, 999999, 1740, 16) == 16, "piso vale mesmo perto dele")

    // --- relogio
    nF += U_XoChk(U_XoSegundos("19700101000000") == 0, "epoca")
    nF += U_XoChk(U_XoSegundos("20000101000000") == 946684800, "2000-01-01 em segundos")
    nF += U_XoChk(U_XoSegundos("20261206120000") - U_XoSegundos("20261205120000") == 86400, "um dia")
    nF += U_XoChk(U_XoSegundos("20240301000000") - U_XoSegundos("20240228000000") == 2 * 86400, "ano bissexto")
    nF += U_XoChk(U_XoSegundos("20260101000130") - U_XoSegundos("20251231235930") == 120, "virada de ano")
    nF += U_XoChk(Len(U_XoAgoraUTC()) == 14 .And. Abs(U_XoSegundos(U_XoAgoraUTC()) - U_XoSegundos(UtcEsperado())) <= 2, "agora em UTC")

    // --- recompensa e emissao (halving a cada 525600 blocos)
    nF += U_XoChk(U_XoRecompensa(1) == 5000000000 .And. U_XoRecompensa(525599) == 5000000000, "50 XOTVS na primeira era")
    nF += U_XoChk(U_XoRecompensa(525600) == 2500000000 .And. U_XoRecompensa(1051200) == 1250000000, "metade a cada era")
    nF += U_XoChk(U_XoRecompensa(525600 * 33) == 0, "zera na era 33")
    nF += U_XoChk(U_XoEmitido(0) == 0 .And. U_XoEmitido(3) == 15000000000, "emitido ate a altura 3")
    nF += U_XoChk(U_XoEmitido(525600) == 525599 * 5000000000 + 2500000000, "emitido atravessa o halving")
    nF += U_XoChk(U_XoEmitido(99999999) == U_XoEmitido(525600 * 33) .And. U_XoEmitido(525600 * 33) < 5256000000000000, "emissao maxima finita")
    // recompensa e esforco nao dependem da precedencia de ^ (X-Polio 6.6.0 a
    // igualou a do Protheus: 8 / 2 ^ 2 = 16)
    nF += U_XoChk(U_XoRecompensa(1) == 5000000000 .And. U_XoRecompensa(525600) == 2500000000 .And. U_XoRecompensa(525600 * 2) == 1250000000, "recompensa da era 0, 1 e 2")
    nF += U_XoChk(U_XoEsforcoOk(PadR("0000003", 64, "0"), 26) .And. !U_XoEsforcoOk(PadR("0000004", 64, "0"), 26) .And. U_XoEsforcoOk(PadR("0000001", 64, "0"), 27) .And. !U_XoEsforcoOk(PadR("0000002", 64, "0"), 27), "esforco com resto de bits 2 e 3")
    nF += U_XoChk(U_XoXotvs(150000000) == "1.50000000" .And. U_XoXotvs(0) == "0.00000000", "fatias em XOTVS com 8 casas")

    // --- pontos de controle: { {altura, hash}, ... }
    aCp := { { 10, Replicate("a", 64) }, { 20, Replicate("b", 64) } }
    nF += U_XoChk(U_XoCheckpointErro(5, Replicate("c", 64), 4, {}) == "", "sem pontos de controle: livre")
    nF += U_XoChk(U_XoCheckpointErro(10, Replicate("a", 64), 9, aCp) == "", "bloco igual ao ponto de controle")
    nF += U_XoChk(U_XoCheckpointErro(10, Replicate("c", 64), 9, aCp) == "checkpoint", "bloco diferente na altura do ponto de controle")
    nF += U_XoChk(U_XoCheckpointErro(15, Replicate("c", 64), 14, aCp) == "", "no ainda abaixo do ultimo ponto: aceita entre pontos")
    nF += U_XoChk(U_XoCheckpointErro(15, Replicate("c", 64), 20, aCp) == "checkpoint", "no ja passou do ultimo ponto: bifurcacao abaixo dele recusada")
    nF += U_XoChk(U_XoCheckpointErro(20, Replicate("c", 64), 25, aCp) == "checkpoint", "altura do ultimo ponto com no adiante: recusada")
    nF += U_XoChk(U_XoCheckpointErro(21, Replicate("c", 64), 25, aCp) == "", "acima do ultimo ponto: reorganizacao normal")
    nF += U_XoChk(Len(U_XoCheckpoints("10:" + Replicate("a", 64) + ",20:" + Replicate("b", 64))) == 2 .And. U_XoCheckpoints("10:" + Replicate("a", 64))[1][1] == 10, "lista de pontos em texto")
    nF += U_XoChk(Len(U_XoCheckpoints("")) == 0 .And. Len(U_XoCheckpoints("x:y")) == 0 .And. Len(U_XoCheckpoints("1:abc")) == 0, "lista de pontos invalida: vazia")

    // --- montagem de pagamento: { {txid, indice, valor, altura}, ... }
    aU := { { Replicate("1", 64), 0, 300, 5 }, { Replicate("2", 64), 1, 500, 6 }, { Replicate("3", 64), 0, 700, 7 } }
    aP := U_XoPagamento(aU, {}, Replicate("d", 64), 600, Replicate("e", 64))
    nF += U_XoChk(Len(aP[1]) == 2 .And. aP[1][1][1] == Replicate("1", 64) .And. aP[1][2][1] == Replicate("2", 64), "junta saidas ate cobrir o valor")
    nF += U_XoChk(Len(aP[2]) == 2 .And. aP[2][1][1] == 600 .And. aP[2][1][2] == Replicate("d", 64) .And. aP[2][2][1] == 200 .And. aP[2][2][2] == Replicate("e", 64), "destino e troco")
    aP := U_XoPagamento(aU, { Replicate("1", 64) + ":0" }, Replicate("d", 64), 600, Replicate("e", 64))
    nF += U_XoChk(aP[1][1][1] == Replicate("2", 64) .And. aP[1][2][1] == Replicate("3", 64) .And. aP[2][2][1] == 600, "pula saida ja gasta na mempool")
    aP := U_XoPagamento(aU, {}, Replicate("d", 64), 800, Replicate("e", 64))
    nF += U_XoChk(Len(aP[2]) == 1 .And. aP[2][1][1] == 800, "valor exato: sem troco")
    nF += U_XoChk(U_XoPagamento(aU, { Replicate("3", 64) + ":0" }, Replicate("d", 64), 900, Replicate("e", 64)) == Nil, "saldo livre insuficiente: Nil")

    // --- enderecos de peer
    nF += U_XoChk(U_XoPeerOk("10.0.0.1:18801") .And. U_XoPeerOk("https://xotvs.exemplo.com") .And. U_XoPeerOk("https://a.b:8443"), "peer host:porta e https")
    nF += U_XoChk(!U_XoPeerOk("10.0.0.1") .And. !U_XoPeerOk("http://x:1") .And. !U_XoPeerOk("https://a/b") .And. !U_XoPeerOk("x:1'") .And. !U_XoPeerOk(""), "peer invalido")
    nF += U_XoChk(U_XoPeerPrivado("10.1.2.3:1") .And. U_XoPeerPrivado("192.168.0.9:1") .And. U_XoPeerPrivado("172.20.0.1:1") .And. U_XoPeerPrivado("127.0.0.1:1") .And. U_XoPeerPrivado("localhost:1") .And. U_XoPeerPrivado("169.254.169.254:80"), "enderecos privados")
    nF += U_XoChk(!U_XoAprende("8.8.8.8:0", "192.168.0.10:5432") .And. !U_XoAprende("", "127.0.0.1:8080") .And. !U_XoAprende("https://xotvs.exemplo.com", "10.0.0.5:18801"), "endereco interno vindo de fora recusado")
    nF += U_XoChk(U_XoAprende("192.168.0.11:18801", "192.168.0.12:18801") .And. U_XoAprende("127.0.0.1:0", "127.0.0.1:18802") .And. U_XoAprende("8.8.8.8:0", "https://xotvs.exemplo.com") .And. U_XoAprende("", "8.8.4.4:18801"), "peer publico ou interno entre internos aceito")
    nF += U_XoChk(U_XoOrigem("8.8.8.8", "127.0.0.1:5000") == "8.8.8.8:0" .And. U_XoOrigem("", "203.0.113.7:4000") == "203.0.113.7:4000" .And. U_XoOrigem("", "192.168.0.11:4000") == "192.168.0.11:4000", "origem: Cloudflare, senao a conexao")
    nF += U_XoChk(U_XoOrigem("", "[::1]:4000") == "127.0.0.1:0" .And. U_XoOrigem("", "[2001:db8::1]:4000") == "" .And. U_XoOrigem("", Nil) == "127.0.0.1:0", "origem: IPv6 e X-Polio antigo")
    nF += U_XoChk(!U_XoAprende(U_XoOrigem("", "203.0.113.7:4000"), "192.168.0.10:5432") .And. U_XoAprende(U_XoOrigem("", "192.168.0.11:4000"), "192.168.0.12:18801"), "conexao direta da internet nao ensina endereco interno")
    nF += U_XoChk(!U_XoPeerPrivado("172.32.0.1:1") .And. !U_XoPeerPrivado("8.8.8.8:1") .And. !U_XoPeerPrivado("https://xotvs.exemplo.com") .And. !U_XoPeerPrivado("10.exemplo.com:1"), "enderecos publicos")
    nF += U_XoChk(U_XoUrl("10.0.0.1:18801") == "http://10.0.0.1:18801" .And. U_XoUrl("https://a.b") == "https://a.b", "url do peer")

    If nF > 0
        UserException(cValToChar(nF) + " falha(s)")
    EndIf
Return

// Hora UTC pelo caminho independente do date(1).
Static Function UtcEsperado()
    Local cTmp := GetEnv("HOME") + "/utc.txt"
    WaitRun("sh -c 'date -u +%Y%m%d%H%M%S > " + cTmp + "'")
Return AllTrim(StrTran(MemoRead(cTmp), Chr(10), ""))
