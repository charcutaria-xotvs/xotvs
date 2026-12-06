# Lançamento da rede principal da charcutaria XOTVS

A rede de teste (`teste-1`) serve para achar defeitos e pode ser reiniciada. A rede principal
nasce uma vez, com regras públicas antes do primeiro bloco, para ninguém minerar escondido
antes dos outros.

## Regras do lançamento

1. **Data e hora anunciadas** com pelo menos 14 dias de antecedência no repositório
   (issue fixada e `CHANGELOG`) e no explorador.
2. **Gênese imprevisível até a hora marcada.** O campo `anterior` da gênese será
   `SHA256("charcutaria XOTVS | rede principal | <data>  | <hash do bloco de Bitcoin de altura N>")`,
   com `N` anunciado junto com a data e minerado depois dela. Ninguém conhece esse valor
   antes, então ninguém consegue minerar a cadeia antes.
3. **Sem pré-mineração e sem reserva.** A gênese não tem transações; toda moeda nasce de
   coinbase, para quem minerar.
4. **Código congelado** numa tag `v3.0.0` publicada antes do anúncio, com as constantes da
   rede principal (`XOTVS_REDE=principal`). A única mudança no dia é a constante da gênese,
   num commit que qualquer um confere contra a regra 2.
5. **Dificuldade inicial de 24 bits**, reajustada pelas regras de `PROTOCOLO.md`.

## Antes de anunciar

- [ ] Rede de teste rodando várias semanas com mais de um operador independente.
- [ ] Revisão de código por pessoas de fora do projeto, com os achados publicados.
- [ ] Política de segurança e canal de contato funcionando.
- [ ] Explorador e endpoints de supply estáveis.
- [ ] Orientação jurídica sobre emissão e oferta de criptoativo no Brasil.
