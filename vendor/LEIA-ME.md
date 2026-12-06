# Bibliotecas de terceiros

Usadas só pela carteira no navegador, que as serve de `127.0.0.1` (a página não carrega nada
da internet). Copiadas sem alteração dos pacotes publicados no npm; a integridade foi conferida
contra o `dist.integrity` do registro em 2026-12-06.

| Arquivo | Pacote | Licença | Origem | Integridade do pacote |
|---|---|---|---|---|
| `qrcode.js` | qrcode-generator 1.4.4, de Kazuhiko Arase | MIT (aviso no cabeçalho do arquivo) | `https://registry.npmjs.org/qrcode-generator/-/qrcode-generator-1.4.4.tgz`, arquivo `package/qrcode.js` | ver `npm view qrcode-generator@1.4.4 dist.integrity` |
| `jsQR.js` | jsQR 1.4.0 (github.com/cozmo/jsQR) | Apache-2.0 (`LICENSE-jsQR`) | `https://registry.npmjs.org/jsqr/-/jsqr-1.4.0.tgz`, arquivo `package/dist/jsQR.js` | ver `npm view jsqr@1.4.0 dist.integrity` |

`qrcode.js` desenha o QR code do endereço; `jsQR.js` lê QR codes da câmera ou de uma imagem.
"QR Code" é marca registrada da DENSO WAVE INCORPORATED.
