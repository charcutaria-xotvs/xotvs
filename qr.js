// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// Texto dos QR da carteira: "xotvs:<endereco>" ou "xotvs:<endereco>?valor=<fatias>"
// (1 XOTVS = 100000000 fatias). A leitura aceita tambem o endereco puro.
(function (raiz) {
    "use strict";
    function montaQr(endereco, fatias) {
        return "xotvs:" + endereco + (fatias ? "?valor=" + fatias : "");
    }
    // { destino, valor } (valor "" se o QR nao pede um) ou null se nao for um QR da XOTVS
    function leQr(texto) {
        const t = String(texto).trim();
        let m = t.match(/^([0-9a-f]{64})$/i);
        if (m) return { destino: m[1].toLowerCase(), valor: "" };
        m = t.match(/^xotvs:([0-9a-f]{64})(?:\?valor=([1-9][0-9]{0,16}))?$/i);
        return m ? { destino: m[1].toLowerCase(), valor: m[2] || "" } : null;
    }
    const api = { montaQr, leQr };
    if (typeof module !== "undefined" && module.exports) module.exports = api; else raiz.XotvsQr = api;
})(this);
