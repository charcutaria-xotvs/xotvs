# XOTVS, a criptomoeda da charcutaria OTVS: mineração, carteira e operação de um nó

**Versão do documento:** dezembro de 2026, protocolo 2, nó 2.2.1, rede comunidade `comunidade-1` (no ar desde 13/12/2026, sobre o bloco 980 050 do Bitcoin).

## Resumo

A XOTVS é a criptomoeda da charcutaria OTVS: pequena, escrita em X-Polio para ser lida de ponta a
ponta: uma blockchain própria, com prova de esforço sobre SHA-256, transações no modelo UTXO
assinadas com um esquema híbrido pós-quântico (ML-DSA-65+Ed25519), dificuldade reajustada a
cada 30 blocos, emissão limitada e nós que conversam por HTTP/JSON. Este documento explica
quatro coisas práticas: como a mineração funciona e como participar dela, qual carteira usar e
como guardá-la, como emitir e mover tokens, e como montar um nó e ligá-lo à rede. Os números
de mineração foram medidos em 06/12/2026 na rede de teste `teste-1`, encerrada no lançamento.
A rede de uso é a comunidade, lançada conforme `docs/LANCAMENTO.md`.

## 1. Visão geral

Uma rede XOTVS é um conjunto de nós iguais. Cada nó guarda a cadeia inteira numa base
SQLite, valida tudo o que recebe, repassa aos vizinhos e, se configurado, minera. Não há nó
especial: o nó público `https://xotvs.itmix.com.br` é só um ponto de entrada conhecido.

| Elemento | Como é na XOTVS |
|---|---|
| Unidade | 1 XOTVS = 10^8 fatias |
| Recompensa por bloco | 50 XOTVS, metade a cada 525 600 blocos (33 eras) |
| Emissão máxima | 52 559 949,942184 XOTVS, sem pré-mineração |
| Tempo de bloco | alvo de 60 s |
| Prova | hash SHA-256 do cabeçalho começando com `bits` bits zero |
| Reajuste | a cada 30 blocos, no máximo ±4 bits |
| Escolha de cadeia | maior esforço acumulado (`2^bits` por bloco), sem voltar atrás dos pontos de controle |
| Pagamento firme | 6 confirmações (~6 min) |
| Taxa de transação | nenhuma até o bloco 56 000; depois, a diferença entre entradas e saídas vai para quem minera |
| Assinatura | ML-DSA-65+Ed25519, fixa na rede |
| Transporte | HTTP/JSON, com ou sem TLS; blocos e transações viajam no formato texto do protocolo |

O formato exato e todas as regras de validação estão em [`PROTOCOLO.md`](../PROTOCOLO.md). Se
este documento e o protocolo divergirem, vale o protocolo.

## 2. Como minerar

### 2.1 O que o minerador faz

Minerar é procurar um número (`nonce`) que faça o hash do cabeçalho do bloco começar com
bits zero suficientes. O cabeçalho é:

```
altura | anterior | timestamp | bits | raiz_tx | nonce
```

O minerador monta um bloco candidato sobre o topo da sua cadeia: a coinbase com a recompensa
da altura para o seu endereço, mais até 100 transações da mempool que somem no máximo 1 MB.
Testa nonces em lotes de 10 000. Ao achar um válido, aplica o bloco e o repassa aos vizinhos. Entre um lote e outro
processa o que chegou da rede: se outro minerador ganhou a altura, o próximo candidato já sai
sobre o bloco novo.

Com `bits = b`, cada tentativa acerta com probabilidade `1/2^b`. Com 26 bits são, em média,
**67 108 864 hashes por bloco**. Esse mesmo número é o esforço que o bloco soma à cadeia.

### 2.2 Reajuste de dificuldade

A cada 30 blocos o nó compara o tempo das últimas 29 transições com o alvo (29 × 60 s). Se a
rede andou 1,5 vez mais rápido, soma 1 bit (dobra o esforço); 3 vezes, 2 bits; e assim até 4.
Se andou 1,5 vez mais devagar, tira bits do mesmo jeito. Entre 2/3 e 3/2 do alvo nada muda.
O piso é de 20 bits; a comunidade começou em 24.

Na `teste-1`, as duas primeiras janelas ficaram assim:

| Blocos | bits | Tempo médio por bloco |
|---|---|---|
| 0 a 29 | 24 | 50,6 s (inclui a partida dos nós) |
| 30 a 59 | 24 | 10,4 s |
| 60 em diante | 26 | 25,7 s nos 15 primeiros |

### 2.3 Números medidos

Cada nó minera com uma única thread, em prioridade mínima (`nice 19`). Velocidades medidas com
o próprio código de mineração:

| Máquina | Hashes por segundo (1 thread) |
|---|---|
| notebook de 8 núcleos | ~166 000 |
| servidor de 16 núcleos | ~285 000 |

Com sete nós minerando, a rede somou cerca de 2,6 milhões de hashes por segundo. A parte
esperada de cada minerador é a sua velocidade dividida pela da rede: um nó de 166 000 hashes
por segundo fica com uns 6% dos blocos. O reajuste puxa a rede de volta a um bloco por minuto,
então cerca de 60 blocos por hora no total, o que dá uns 190 XOTVS por hora a esse nó.

### 2.4 Ligar a mineração

No arquivo de configuração do nó:

```json
"endereco_minerador": "<endereço da sua carteira, 64 caracteres hex>",
"minerar": true
```

Com `"minerar": false` o nó continua validando, repassando e servindo a rede, sem gastar CPU
procurando blocos. Ao mudar a configuração, reinicie o nó.

Três cuidados:

- **Mesma rede em todos os nós.** O id da rede (`comunidade-1`) fica gravado na base no primeiro
  uso; um nó que sobe com outra rede sobre a mesma base recusa a partida, e nós de redes
  diferentes não se aceitam como peers.
- **Relógio certo, em UTC.** O timestamp do bloco é o relógio do minerador, nunca menor que o
  do bloco anterior. Um bloco com mais de 2 horas no futuro é recusado. Rode o nó com `TZ=UTC`
  e o relógio sincronizado (NTP).
- **Recompensa sem carência.** A saída da coinbase pode ser gasta no bloco seguinte. Se uma
  reorganização trocar o bloco, a recompensa some com ele.

### 2.5 Conferir o que foi minerado

```sh
grep -c minerado <arquivo de log do nó>          # blocos que este nó achou
XOTVS_ACAO=saldo XOTVS_CARTEIRA=<nome> XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
```

O log conta os blocos achados localmente; alguns podem ter perdido para outro bloco da mesma
altura. O explorador (`https://xotvs.itmix.com.br`) mostra os blocos e o saldo de qualquer
endereço.

## 3. Qual carteira usar

### 3.1 A carteira da XOTVS

As únicas carteiras compatíveis são as que vêm com o projeto: a do navegador
(`sh carteira.sh <nome>`) e a de terminal (`carteira.prw`). Carteiras de outras
moedas não servem: o endereço, o formato das transações e o algoritmo de assinatura são
próprios.

**No navegador.** `sh carteira.sh <nome>` pede a senha da chave (ou uma nova, na primeira
vez), sobe um servidor só em `127.0.0.1:18899` e abre a página. Nela se cria a chave, vê o
saldo total e o confirmado, copia o endereço, envia (com tela de revisão antes da assinatura)
e pede moedas à torneira do nó. A assinatura acontece neste computador; o nó recebe só a
transação pronta. Cada sessão gera um token aleatório, que vai no fragmento do endereço aberto
(`http://127.0.0.1:18899/#<token>`). O navegador não manda o fragmento ao servidor e a página
servida não contém o token. Pedidos vindos de outra origem são recusados. Assim, outro site
aberto no navegador não consegue mandar a carteira pagar, nem mesmo apontando o próprio nome
para 127.0.0.1 (DNS rebinding). Fechar o terminal fecha a carteira.

**Contratos.** A aba *Contratos* cria e usa as condições de gasto (PROTOCOLO.md), que valem a partir do bloco 56 000:
aprovação em grupo, trava por data, herança e troca com segredo. O texto de cada contrato fica ao lado da chave, em
`<nome>.contratos.txt`, e precisa entrar na mesma cópia de segurança: sem ele, ninguém gasta as moedas.

**No terminal.** A carteira de terminal é um programa sem estado além das chaves. Consulta um nó
(`host:porta` ou `https://host`) para saber o saldo e entrega a ele as transações.

| Ação | Comando | Saída |
|---|---|---|
| criar chave | `XOTVS_ACAO=gerar XOTVS_CARTEIRA=alice advplc run carteira.prw` | `endereco=<hex>` |
| ver endereço | `XOTVS_ACAO=endereco XOTVS_CARTEIRA=alice advplc run carteira.prw` | `endereco=<hex>` |
| saldo | `... XOTVS_ACAO=saldo XOTVS_NO=<nó> ...` | `saldo=<fatias>` e `confirmado=<fatias>` |
| enviar | `... XOTVS_ACAO=enviar XOTVS_NO=<nó> XOTVS_DESTINO=<end> XOTVS_VALOR=<fatias> ...` | `enviado=<txid>` |

Em erro, a carteira imprime `erro=<código>` e sai com código 1. Os códigos são `carteira`,
`acao`, `chave`, `chave_existe`, `destino_invalido`, `valor_invalido`, `saldo_insuficiente` e
`no_indisponivel`, além dos códigos de validação do nó (`utxo`, `assinatura`, ...).

### 3.2 Chaves, endereço e senha

- `gerar` cria um par ML-DSA-65+Ed25519 em `~/.advpp/keys/<nome>.private.json` e
  `<nome>.public.json`. A chave privada fica cifrada.
- A senha vem do ambiente: `<NOME>_PQ_PASS` (por exemplo `ALICE_PQ_PASS`) ou, na falta dela,
  `ADVPP_PQ_PASS`. Só é exigida para assinar, ou seja, para `enviar`.
- O endereço é `SHA256("ML-DSA-65+Ed25519|" + chave_pública)` em hexadecimal: 64 caracteres.
  É o que se passa a quem vai pagar e o que vai em `endereco_minerador`.

### 3.3 Como uma transferência é montada

A carteira junta saídas não gastas do endereço até cobrir o valor, gera uma saída para o
destino e, se sobrar, uma de troco para o próprio endereço. Assina e entrega ao nó, que valida
e repassa. A transação entra na mempool e passa a valer quando algum minerador a incluir.

Enquanto ela não for minerada, as saídas usadas continuam aparecendo como não gastas. Duas
transferências seguidas podem tentar gastar a mesma saída, e a segunda é recusada. Espere a
primeira entrar num bloco (cerca de um minuto).

### 3.4 Quando um pagamento vale

Uma transação num bloco pode sumir se outra cadeia, com mais esforço, substituir esse bloco.
Quanto mais blocos por cima, mais caro fica fazer isso. A regra da comunidade: **pagamento
firme com 6 confirmações** (o bloco da transação e mais 5, cerca de 6 minutos). A carteira
mostra os dois números: `saldo=` conta tudo, `confirmado=` só as saídas com 6 ou mais
confirmações; o explorador mostra o mesmo para qualquer endereço.

Além disso, o código traz pontos de controle, blocos fixos que o nó não aceita trocar. O primeiro
da rede comunidade é o bloco 13 200, desde a versão 2.1.1. Ele protege esse bloco e os anteriores;
para os seguintes valem as confirmações. Quem publica o código escolhe o ponto, então confira o
hash (em `PROTOCOLO.md`) num nó seu.

### 3.5 Guarda da carteira

- **Cópia de segurança dos dois arquivos da chave**, fora da máquina. Não há frase de
  recuperação: perdeu o arquivo ou a senha, perdeu as moedas.
- **A senha não vai para arquivo versionado nem para histórico de shell.** Use uma variável
  definida na hora ou um cofre de senhas.
- **Um nó minerador não precisa da chave privada**, só do endereço público.

## 4. Tokens

Desde a versão 2.1.0 dá para emitir, transferir e queimar tokens com transações XOTVS comuns.
Os mineradores veem um pagamento normal; quem dá sentido ao token é um indexador, que roda nos
nós com `"tokens": true`. O consenso não mudou: nós antigos continuam na mesma rede.

| Ação | Comando, com `XOTVS_CARTEIRA` e `XOTVS_NO` definidos | Saída |
|---|---|---|
| emitir | `XOTVS_ACAO=emitir XOTVS_SIMBOLO=<3 a 12, A-Z e 0-9> XOTVS_CASAS=<0 a 8> XOTVS_QUANTIDADE=<n> ...` | `enviado=<txid>` e `id_token=<id>` |
| saldo | `XOTVS_ACAO=tokens ...` | `token=<id>:<símbolo>:<casas>:<quantidade>` |
| transferir | `XOTVS_ACAO=transferir XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=<n> XOTVS_DESTINO=<end> ...` | `enviado=<txid>` |
| queimar | `XOTVS_ACAO=queimar XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=<n> ...` | `enviado=<txid>` |

A quantidade vai na menor unidade do token: com 2 casas, `100000` são 1000,00. O nó consultado
precisa ter `"tokens": true`.

- **O símbolo não identifica um token.** Qualquer um pode repetir o símbolo de outro; confira o id.
- **A validade não vem do consenso.** Uma transferência sem saldo entra no bloco e é ignorada
  pelo indexador. Trate como firme com 6 confirmações.
- **A emissão é única**, sem reemissão, e cada comando prende para sempre 1 fatia.

A carteira do navegador faz o mesmo na seção *Tokens*, desde a versão 2.2.0. As regras completas
estão em [`TOKENS.md`](../TOKENS.md).

### 4.1 Vários destinos e documentos

Desde a versão 2.2.0 uma transação pode pagar até 100 destinos: na carteira do navegador, *Incluir
outro destino*; no terminal, `XOTVS_ACAO=pagar XOTVS_PAGAMENTOS=<end>:<fatias>,<end>:<fatias>`. Se uma
linha for inválida, nada é enviado.

Também dá para registrar o SHA-256 de um arquivo e provar depois que ele já existia: seção
*Documentos* da carteira, ou `XOTVS_ACAO=registrar XOTVS_HASH=<sha256>`. O explorador confere. O que
isso prova, e o que não prova, está em [`DOCUMENTOS.md`](../DOCUMENTOS.md).

## 5. Como montar um nó

### 5.1 Requisitos

- `advplc` do **X-Polio 6.8.0 ou mais novo** no `PATH` (os instaladores já o trazem).
- Os fontes do projeto: `nucleo.prw`, `cadeia.prw`, `tokens.prw`, `tokens_formato.prw`,
  `indice.prw`, `xotvs.prw`, `carteira.prw`, `carteira_comum.prw` e `explorador.html`.
- Linux com systemd para rodar como serviço (de sistema ou de usuário).
- Uma porta TCP livre. Endereço público é opcional (ver 5.2).

### 5.2 Configuração

Parta do `no.exemplo.json`:

```json
{
  "porta": 18801,
  "eu": "",
  "peers": ["https://xotvs.itmix.com.br"],
  "endereco_minerador": "<64 hex>",
  "minerar": true
}
```

| Campo | Significado |
|---|---|
| `porta` | porta onde o servidor REST escuta (em todas as interfaces) |
| `eu` | endereço pelo qual os outros nós alcançam este; vazio = nó sem endereço público |
| `peers` | nós para começar; um basta, o resto vem da troca de peers |
| `endereco_minerador` | endereço que recebe a coinbase |
| `minerar` | `true` para procurar blocos |
| `ocultar_privados` | `true` para `GET /peers` não revelar endereços de rede interna |
| `tokens` | `true` para o nó indexar tokens e responder em `/tokens/...` (seção 4); desligado por padrão |
| `indice` | `true` para o nó responder em `/tx/{id}` e `/historico/{endereco}`; desligado por padrão, aumenta o banco em cerca de 70% |
| `torneira` | opcional: `{"chave": nome, "valor": fatias, "por_dia": n}` liga a torneira, que paga com a chave `nome` deste nó; a senha dela vai no ambiente do serviço (`<NOME>_PQ_PASS`), e convém apontar `endereco_minerador` para o endereço da torneira |

**Nó sem endereço público** (`"eu": ""`), o caso de quem está atrás de NAT doméstico: não se
anuncia, ninguém o procura, e ele acompanha a rede baixando a cadeia do melhor peer a cada
minuto. Os blocos que minera ele mesmo entrega aos peers.

**Nó com endereço público**: `eu` é o endereço alcançável de fora (`203.0.113.7:18801` ou
`https://no.exemplo.com`). Os peers o aprendem pelo anúncio e o repassam adiante.

### 5.3 Rodar à mão

```sh
TZ=UTC XOTVS_REDE=comunidade XOTVS_CONFIG=meu-no.json advplc run xotvs.prw --db-path meu-no-comunidade.db
```

Ao subir, o nó cria a base com a gênese da rede, confere os peers, aprende os peers
deles e baixa a cadeia de quem tiver mais esforço. Depois aplica o que chega e minera.

### 5.4 Rodar como serviço

```sh
sh instalar.sh meu-no.json          # rede comunidade
```

| Quem roda | Pasta do nó | Unit |
|---|---|---|
| root | `/var/lib/xotvs` | `/etc/systemd/system/xotvs.service` |
| usuário comum | `~/.local/share/xotvs` | `~/.config/systemd/user/xotvs.service` |

A unit roda com `TZ=UTC`, `nice 19`, reinicia em falha após 30 s (no máximo 5 vezes em
10 minutos) e grava o log em `<pasta>/<nome>.log`. A base fica em `<nome>-<rede>.db`. Como
usuário comum, o serviço só sobe no boot sem login com *linger*
(`loginctl enable-linger $USER`).

### 5.5 Expor o nó com segurança

O protocolo não autentica os nós: qualquer um que alcance a porta pode enviar blocos e
transações, e as regras de validação descartam o inválido. Para um nó público:

- **TLS na frente.** Um proxy reverso (nginx, Caddy ou um túnel como o do Cloudflare) termina
  o HTTPS e repassa para `127.0.0.1:<porta>`; o `eu` passa a ser `https://<seu domínio>`.
  O nó público roda assim, sem porta aberta no roteador.
- **Limite por origem.** Atrás do Cloudflare, o nó lê `CF-Connecting-IP` e recusa (`limite`)
  mais de 100 escritas (`POST /bloco`, `/tx`, `/peers`) a cada 10 s por IP, ou por prefixo
  /64 em IPv6. Tráfego da rede interna não conta.
- **Filas limitadas.** A fila de entrada aceita até 2000 itens (`ocupado`), a mempool até
  5000 transações (`cheia`) e um corpo HTTP até 10 MiB. Uma transação acima de 1 MB é
  recusada (`tamanho`), porque não caberia no bloco que o nó monta.
- **Nada de rede interna à mostra.** Com `ocultar_privados`, `GET /peers` omite endereços
  10/8, 172.16/12, 192.168/16 e 127/8.

### 5.6 Conferir

Consulte `GET /status` no seu nó e no nó público. Estão na mesma cadeia quando `altura` e
`hash` coincidem:

```sh
curl -s http://127.0.0.1:18801/status
curl -s https://xotvs.itmix.com.br/status
# {"altura":14687,"bits":25,"esforco":...,"fila":0,"hash":"0000004...","mempool":0,
#  "peers":7,"proximos_bits":25,"recompensa":5000000000,"rede":"comunidade-1","versao":"2.2.1"}
```

`fila` é o que chegou e ainda não foi aplicado; deve voltar a zero em segundos.
`proximos_bits` é a dificuldade do próximo bloco.

### 5.7 Operação

| Tarefa | Como |
|---|---|
| parar | `systemctl stop xotvs` (`--user` como usuário comum) |
| tirar do boot | `systemctl disable xotvs` |
| ver o log | `tail -f <pasta>/<nome>.log` |
| atualizar o código | `git pull` e `sh instalar.sh` de novo; a base é preservada |
| atualizar o X-Polio | trocar o `advplc` e reiniciar o serviço |
| começar do zero | parar, apagar `<nome>-<rede>.db` e subir: o nó baixa a cadeia dos peers |

### 5.8 Problemas comuns

| Sintoma | Causa provável |
|---|---|
| serviço reinicia em laço, log com erro `rede` | base criada para outra rede; use outro `--db-path` |
| serviço cai com "servidor REST nao subiu na porta" | porta ocupada por outro processo |
| log com "indice desligado nesta execucao" | o índice derrubou o nó 3 vezes seguidas; o nó segue sem ele e tenta de novo na partida seguinte. Abra uma issue |
| `altura` parada | nenhum peer alcançável; confira `peers` e a saída para a internet |
| blocos minerados recusados com `futuro` | relógio adiantado; sincronize com NTP |
| saldo menor que o esperado | bloco perdido numa reorganização, ou consulta num nó atrasado |

## 6. Limites

- **Software novo e sem auditoria externa.** Use com valores pequenos.
- **Mineração em uma thread por nó.** Mais núcleos exigem mais nós.
- **Valores até 15 dígitos por saída.** Uma saída leva no máximo 999 999 999 999 999 fatias,
  pouco menos de 10 milhões de XOTVS.
- **Taxa só a partir do bloco 56 000.** Até lá, o que contém o lixo é a idade das moedas, o limite por IP e o
  teto da mempool. Com a taxa, encher um bloco passa a custar 1 XOTVS.
- **Ataque de maioria.** Quem tiver mais da metade da velocidade de hash da rede reescreve os
  blocos depois do último ponto de controle. Numa rede pequena isso custa pouco (uma placa de
  vídeo supera a rede inteira): é o maior risco de qualquer moeda nova. Por isso as
  6 confirmações e valores pequenos. O selo (PROTOCOLO.md), ligado desde o nó 2.3.1, fecha essa porta ao preço
  de um ponto central de confiança: a chave que sela é da charcutaria.

## Referências

- [`PROTOCOLO.md`](../PROTOCOLO.md): formato texto, constantes, reajuste e regras de validação.
- [`TOKENS.md`](../TOKENS.md): formato e regras dos tokens.
- [`DOCUMENTOS.md`](../DOCUMENTOS.md): registro de documentos.
- [`ESTRESSE.md`](ESTRESSE.md): testes de estresse e limites conhecidos.
- [`README.md`](../README.md): arquivos, testes e comandos rápidos.
- [`docs/LANCAMENTO.md`](LANCAMENTO.md): regras do lançamento da rede comunidade.
