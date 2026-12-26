# Registro de documentos na XOTVS

Serve para provar, no futuro, que um arquivo já existia numa certa data: contrato, laudo, projeto,
versão de um programa, foto. Só o código SHA-256 do arquivo vai para a rede; o arquivo fica com você.

## Como funciona

1. O SHA-256 do arquivo é um código de 64 caracteres, o mesmo tamanho de um endereço XOTVS.
2. A carteira paga **1 fatia** (0,00000001 XOTVS) para esse código, como se fosse um endereço.
3. O pagamento entra num bloco. A partir daí, qualquer nó mostra em que bloco o código apareceu.

É uma transação comum: não muda o consenso, e nós de qualquer versão a aceitam.

## Registrar

**No navegador** (`sh carteira.sh`): seção *Documentos*, escolha o arquivo e clique em *Registrar*. O
código é calculado no seu computador. Se o arquivo já estiver registrado, a carteira avisa.

**No terminal:**

```sh
H=$(sha256sum contrato.pdf | cut -c1-64)
XOTVS_ACAO=registrar XOTVS_HASH=$H XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
```

## Conferir

No explorador (<https://xotvs.itmix.com.br>), seção *Conferir documento*; na carteira; ou:

```sh
XOTVS_ACAO=documento XOTVS_HASH=$H XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
# txid=... altura=... horario=AAAAMMDDHHMMSS (UTC) confirmacoes=...    ou erro=sem_registro
```

Sem programa nenhum: `GET /utxos/<código>` devolve `txid:indice:valor:altura`. Havendo mais de um
registro, vale o de **menor altura**. O horário está no bloco (`GET /bloco/<altura>`).

## O que prova, e o que não

- **Prova** que alguém tinha o arquivo, ou o código dele, quando o bloco foi minerado.
- **Não prova autoria.** Qualquer pessoa pode registrar qualquer código.
- **A data é aproximada.** É o relógio de quem minerou o bloco; a rede só recusa datas anteriores à do
  bloco anterior ou mais de 10 minutos à frente.
- **Vale o que a rede vale.** Quem tiver mais da metade da mineração pode reescrever blocos depois do
  último [ponto de controle](PROTOCOLO.md). Espere 6 confirmações.
- **Não é carimbo do tempo oficial** nem substitui cartório ou ICP-Brasil. O valor como prova depende
  de quem a avalia.

## Cuidados

- **Guarde o arquivo original, sem abrir e salvar de novo.** Um único byte diferente muda o código.
- **A fatia fica presa para sempre**, e o registro não pode ser apagado.
- **Arquivo curto ou previsível pode ser adivinhado.** O código de um texto como "sim" ou de um CPF é
  descoberto por tentativa. Nesses casos, acrescente ao arquivo um texto longo e aleatório.
- Um código que comece com `584f544b01` seria um comando de token e é recusado. A chance é de uma em
  cerca de um trilhão.

## Por que SHA-256, se a XOTVS é pós-quântica?

São peças diferentes, e a rede usa as duas:

| Peça | Para quê | Na XOTVS |
|---|---|---|
| Assinatura | provar quem autorizou | ML-DSA-65+Ed25519, híbrida pós-quântica, em toda transação, inclusive no registro |
| Resumo (hash) | identificar um conteúdo, sem chave nem dono | SHA-256 |

Computadores quânticos ameaçam as assinaturas de curva elíptica, e por isso a assinatura é híbrida.
Contra um resumo, o melhor ataque conhecido para achar um conteúdo com um código dado (algoritmo de
Grover) reduz o esforço de 2^256 para cerca de 2^128, ainda inviável.
