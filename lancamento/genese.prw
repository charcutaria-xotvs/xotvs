// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// Minera a genese da rede comunidade (24 bits) a partir do bloco do Bitcoin e imprime
// TS= e NONCE= para gravar em nucleo.prw.
// Uso: XOTVS_BTC_ALTURA=<n> XOTVS_BTC_HASH=<hex> advplc run lancamento/genese.prw
#include "../nucleo.prw"

User Function Genese()
    Local cSemente := "charcutaria XOTVS | rede comunidade | bitcoin " + GetEnv("XOTVS_BTC_ALTURA") + " | " + GetEnv("XOTVS_BTC_HASH")
    Local aG := { 0, SHA256(cSemente), U_XoAgoraUTC(), 24, SHA256(""), 0, {} }
    Local nN := -1
    Local nIni := 0
    While nN < 0
        nN := U_XoMinera(aG, nIni, 1000000)
        nIni += 1000000
    EndDo
    aG[6] := nN
    ConOut("TS=" + aG[3])
    ConOut("NONCE=" + Num(nN))
    ConOut("HASH=" + U_XoBlocoHash(aG))
Return
