// Copyright (C) 2026 charcutaria XOTVS. Licenca AGPL-3.0-or-later: ver LICENSE.
// QR da carteira: texto (qr.js) e ida e volta gerador (vendor/qrcode.js) -> leitor (vendor/jsQR.js).
// Uso: node testes/teste_qr.js
"use strict";
// Carrega como script comum (como o navegador faz), sem depender de package.json por perto.
const fs = require("fs"), path = require("path"), vm = require("vm");
const raiz = path.join(__dirname, "..");
function carrega(arq) {
    const m = { exports: {} };
    vm.runInNewContext(fs.readFileSync(path.join(raiz, arq), "utf8"), { module: m, exports: m.exports }, arq);
    return m.exports;
}
const { montaQr, leQr } = carrega("qr.js");
const qrcode = carrega("vendor/qrcode.js");
const jsQR = carrega("vendor/jsQR.js");
let falhas = 0;
function ok(cond, nome) { console.log((cond ? "OK    " : "FALHA ") + nome); if (!cond) falhas++; }
const igual = (a, b) => JSON.stringify(a) === JSON.stringify(b);

const E = "cdf48fd5a6d18798bf79cc6c3345d032672ab445dc61da09ee74590295e9428e";
ok(montaQr(E, "") === "xotvs:" + E, "QR sem valor: xotvs:<endereco>");
ok(montaQr(E, "150000000") === "xotvs:" + E + "?valor=150000000", "QR com valor em fatias");
ok(igual(leQr("xotvs:" + E), { destino: E, valor: "" }), "le xotvs:<endereco>");
ok(igual(leQr("xotvs:" + E + "?valor=150000000"), { destino: E, valor: "150000000" }), "le valor");
ok(igual(leQr("  " + E.toUpperCase() + "\n"), { destino: E, valor: "" }), "le endereco puro, maiusculas e espacos");
ok(igual(leQr("XOTVS:" + E), { destino: E, valor: "" }), "prefixo sem diferenciar maiusculas");
for (const ruim of ["", "xotvs:", "xotvs:" + E.slice(1), E + "0", "bitcoin:" + E, "xotvs:" + E + "?valor=0",
    "xotvs:" + E + "?valor=1,5", "xotvs:" + E + "?valor=-1", "xotvs:" + E + "?valor=1&outro=2",
    "xotvs:" + E + "?valor=" + "9".repeat(18), "xotvs:" + E.replace("c", "g")])
    ok(leQr(ruim) === null, "recusa " + JSON.stringify(ruim.slice(0, 30) + (ruim.length > 30 ? "..." : "")));

// ida e volta: desenha o QR em pixels e le de volta
function idaVolta(texto) {
    const q = qrcode(0, "M"); q.addData(texto); q.make();
    const n = q.getModuleCount(), esc = 4, mar = 4, lado = (n + 2 * mar) * esc;
    const px = new Uint8ClampedArray(lado * lado * 4).fill(255);
    for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) if (q.isDark(r, c))
        for (let y = 0; y < esc; y++) for (let x = 0; x < esc; x++) {
            const i = (((r + mar) * esc + y) * lado + (c + mar) * esc + x) * 4;
            px[i] = px[i + 1] = px[i + 2] = 0;
        }
    const lido = jsQR(px, lado, lado);
    return lido ? lido.data : null;
}
for (const t of [montaQr(E, ""), montaQr(E, "150000000"), montaQr(E, "5255994994218400")]) {
    const lido = idaVolta(t);
    ok(lido === t && leQr(lido) !== null, "ida e volta: " + t.slice(0, 14) + "..." + t.slice(-18));
}
console.log(falhas ? falhas + " falha(s)" : "QR PASSOU");
process.exit(falhas ? 1 : 0);
