# Protocolo da XOTVS, a criptomoeda da charcutaria OTVS (versão 2)

Especificação do formato e das regras. O código (`nucleo.prw`) segue este documento; se os
dois divergirem, o documento vale e o código está errado.

## Constantes

| Nome | Valor |
|---|---|
| Algoritmo de assinatura | `ML-DSA-65+Ed25519` (híbrido pós-quântico, fixo na rede) |
| Unidade | 1 XOTVS = 10^8 fatias |
| Recompensa por bloco | `5000000000 / 2^era` fatias (50 XOTVS na era 0), `era = altura div 525600`; zero a partir da era 33 |
| Emissão máxima | soma de todas as coinbases: 52 559 949,942184 XOTVS (`GET /supply/maximo`) |
| Dificuldade | `bits`: nº de bits `0` no início do hash (SHA-256 lido como número de 256 bits) |
| Esforço de um bloco | `2 ^ bits` |
| Txs por bloco | no máximo 500 além da coinbase |
| Taxa de transação | nenhuma até o bloco 56 000 da `comunidade-1` (entradas = saídas); depois, entradas - saídas, para quem minera (ver Taxa) |

## Redes

| Rede | Id (`/status.rede`) | Reajuste | Alvo | Piso | Gênese |
|---|---|---|---|---|---|
| comunidade | `comunidade-1` | a cada 30 blocos | 60 s por bloco | 20 bits | do bloco 980050 do Bitcoin (abaixo) |
| teste 1 | `teste-1` | a cada 30 blocos | 60 s por bloco | 20 bits | abaixo |
| local (testes e laboratório) | `local-<bits>[-<janela>-<alvo>]` | opcional (`XOTVS_JANELA`, `XOTVS_ALVO`) | 60 s | 4 bits | `XOTVS_BITS` (padrão 12) |

A rede vem de `XOTVS_REDE` (`teste`, o padrão, `comunidade` ou `local`). Nós de redes
diferentes não se aceitam como peers. A rede comunidade é a de uso; enquanto o código não
tiver a gênese dela, `XOTVS_REDE=comunidade` é recusado (`rede`). Regras do lançamento em
`docs/LANCAMENTO.md`.

## Reajuste de dificuldade

O bloco de altura `h` exige `bits(h)`:

- Se `h` não é múltiplo da janela `J`: os `bits` do bloco anterior.
- Se é: `T = timestamp(h-1) - timestamp(h-J)` em segundos, contra `E = (J-1) x alvo`.
  Partindo de `d = 0`: enquanto `d < 4` e `3T <= 2E`, soma 1 a `d` e divide `E` por 2;
  enquanto `d > -4` e `2T >= 3E`, tira 1 de `d` e multiplica `E` por 2.
  `bits(h) = min(52, max(piso, bits(h-1) + d))`.

Os blocos `h-1` e `h-J` são os do ramo do próprio bloco (vale em ramos laterais).

## Formato texto

O mesmo texto serve para hash, armazenamento e transporte. Inteiros sem casas decimais
(1 a 15 dígitos). Hashes e endereços: SHA-256 em hex minúsculo (64 caracteres).

Caracteres permitidos: `0-9 A-Z a-z + / = : ; | ~`. Texto vindo de fora com qualquer outro
caractere é rejeitado antes de tudo (código `charset`).

### Transação

```
TX       = ENTRADAS | SAIDAS | ALTURA_CB
ENTRADAS = txid:indice:chave_pub:assinatura ; ...     (vazio na coinbase)
SAIDAS   = valor:endereco ; ...
```

- `ALTURA_CB` = altura do bloco na coinbase. Nas demais as carteiras escrevem `0`, mas **qualquer número de 1 a 15 dígitos
  vale** e não tem efeito: entra no `id`, que a assinatura cobre, e não muda valor, dono nem taxa. Todos os nós sempre
  aceitaram assim; recusar agora separaria da rede quem não atualizasse, sem ganho nenhum.
- Zeros à esquerda são aceitos na leitura (`007` = `7`). Hashes e `id` usam sempre o texto refeito, sem eles.
- `indice` começa em 0 (posição da saída na tx de origem).
- `chave_pub` = campo `public_key` (base64) da chave pública do X-Polio.
- `endereco = SHA256("ML-DSA-65+Ed25519|" + chave_pub)`.
- `id = SHA256("tx|" + (txid:indice;...) + "|" + SAIDAS + "|" + ALTURA_CB)` — sem chaves nem
  assinaturas — na `teste-1`. Nas outras redes o nome da rede entra logo depois de `tx|`:
  `id = SHA256("tx|comunidade-1|" + ...)`. Sem isso, quem minera nas duas redes com a mesma
  chave tem coinbases com o mesmo `id` nelas, e uma tx assinada na `teste-1` valeria também na
  comunidade (replay).
  Nas redes `local-*`, de laboratório, o `id` também não leva o nome.
- Cada entrada leva a assinatura de `id` (`PQCSign`) pela chave dona da saída gasta (na condição, ver Condições de gasto).

### Assinatura

`PQCSign` e `PQCVerify` são do X-Polio. Para refazê-las em outra linguagem:

```
bloco(t)   = tamanho de t em bytes (8 bytes, o mais significativo primeiro) + t
resumo     = SHA3-512("XPolio-PQC-Signature-v1" + byte 0 + bloco("ML-DSA-65+Ed25519") + bloco(mensagem))
chave_pub  = base64( chave Ed25519 (32 bytes) + chave ML-DSA-65 (1952) )               2648 caracteres
assinatura = base64( Ed25519(resumo) (64 bytes) + ML-DSA-65(resumo) (3309) )           4500 caracteres
```

- `mensagem` é o texto do `id`: 64 dígitos hexadecimais minúsculos, e não os 32 bytes. No selo, é o texto do SHA256 dele.
- ML-DSA-65 é o da FIPS 204, puro e com contexto vazio. **As duas assinaturas têm de valer.**
- Base64 comum, com `=`. O último caractere antes de `==` tem 4 bits que sobram, e o nó **não exige que sejam zero**: a mesma assinatura
  tem mais de um texto válido. Isso não muda o `id` nem quem recebe; muda o hash do bloco, que cobre o texto inteiro.

### Bloco

```
BLOCO     = CABECALHO ~ TX1 ~ TX2 ...
CABECALHO = altura | anterior | timestamp | dificuldade | raiz_tx | nonce
```

- `timestamp` = `AAAAMMDDHHMMSS`, em UTC, de uma data e hora que existem (conferido a partir do nó 2.2.2;
  nenhum bloco anterior viola a regra).
- `raiz_tx = SHA256(SHA256(TX1);SHA256(TX2);...)` — sobre o texto **completo** de cada tx,
  com chaves e assinaturas: trocar uma assinatura muda o hash do bloco.
- Mineradores usam como timestamp o relógio (UTC), mas nunca menos que o do bloco anterior.
- Um nó não aceita bloco com timestamp mais de 10 min à frente (2 h até a 2.2.1) do seu relógio (`futuro`);
  o mesmo bloco pode ser aceito depois.
- `hash = SHA256(CABECALHO)` — nunca viaja, é sempre recalculado.

### Gênese da rede de teste 1

| Campo | Valor |
|---|---|
| altura | `0` |
| anterior | `SHA256("charcutaria XOTVS \| rede de teste 1 \| 2026-12-06")` = `7b8f3668…6ec20ccd` |
| timestamp | `20261206101348` |
| bits | `24` |
| raiz_tx | `SHA256("")` |
| nonce | `17117994` |
| hash | `000000b9074e1fe5908a075956cefa3a19b17d315735828564eafa318b440bbf` |
| txs | nenhuma |

### Gênese da rede comunidade

`anterior = SHA256("charcutaria XOTVS | rede comunidade | bitcoin 980050 | <hash do bloco 980050 do Bitcoin>")`,
`bits = 24`, sem transações, `timestamp` (UTC) posterior ao do bloco do Bitcoin e `nonce` que
cumpre os 24 bits. Os valores ficam em `nucleo.prw` (`XO_COM_*`) a partir do lançamento;
`lancamento/confere.prw` confere a gênese contra esta regra.

## Validação

O primeiro erro na ordem abaixo é o devolvido.

**Transação** (não coinbase), contra o conjunto de saídas não gastas (UTXO):

| Código | Regra |
|---|---|
| `coinbase` | não tem entradas |
| `vazia` | não tem saídas |
| `valor` | alguma saída com valor ≤ 0 |
| `duplo` | a mesma saída gasta duas vezes |
| `utxo` | entrada aponta para saída inexistente ou já gasta |
| `endereco` | `SHA256(algoritmo + "\|" + chave_pub)` ≠ endereço da saída gasta |
| `assinatura` | assinatura não confere com `id` |
| `soma` | soma das entradas ≠ soma das saídas |

**Bloco**, sobre o bloco anterior:

| Código | Regra |
|---|---|
| `altura` | altura ≠ anterior + 1, ou `anterior` ≠ hash do bloco anterior |
| `timestamp` | timestamp menor que o do anterior, ou data que não existe |
| `dificuldade` | `bits` ≠ `bits(h)` do reajuste |
| `esforco` | hash não começa com `bits` bits zero |
| `tamanho` | mais de 500 txs além da coinbase |
| `raiz` | `raiz_tx` não confere |
| `coinbase` | primeira tx não é coinbase de **uma só saída**, com exatamente a recompensa da altura (mais as taxas do bloco) e `ALTURA_CB` = altura, ou há outra coinbase |
| `duplo` | duas txs do bloco gastam a mesma saída |
| (erro da tx) | primeira tx inválida pelas regras acima; gastar saída criada no mesmo bloco → `utxo` |

**Pontos de controle.** Cada rede pode ter uma lista fixa de `(altura, hash)`, publicada no
código a cada versão. Antes das regras acima, e mesmo para ramo lateral, um bloco novo é
recusado com `checkpoint` se:

- sua altura é a de um ponto e o hash é outro; ou
- sua altura é menor ou igual à do último ponto e o nó já está nessa altura ou acima.

Assim nenhuma reorganização volta para trás do último ponto. Pontos publicados:

| Rede | Altura | Hash | Desde |
|---|---|---|---|
| `comunidade-1` | 13200 | `0000001b6a62b9ee3dfd783856b517445d7570831eb0db44e1b894eb742a27fd` | nó 2.1.1 |
| `comunidade-1` | 15200 | `000000123fb5690775390bb0c94f643d489beb38764adeac9438a18cfa02ab57` | nó 2.2.2 (substitui o anterior) |

Um ponto é uma decisão de quem publica o código, não dos mineradores: confira o hash num nó seu
antes de atualizar (`GET /bloco/13200`). Nós anteriores à 2.1.1 seguem na mesma rede, mas sem essa
proteção. Na rede local a lista vem de
`XOTVS_CHECKPOINTS` (`altura:hash,altura:hash`).

### Blocos finais

Quando outro nó diz estar num bloco da nossa cadeia, o que está 100 blocos abaixo dele vira **final**: o nó
recusa (`finalizado`) qualquer ramo que nasça dali para baixo, tenha o esforço que tiver. É decisão de cada
nó, não regra de validade de bloco, e impede que alguém com mais mineração que a rede refaça pagamentos
antigos. Um nó sozinho, sem ninguém que confirme, não finaliza nada, para não se trancar no próprio ramo.

O que isso não cobre: os últimos 100 blocos (cerca de 1 h 50 min) e um nó novo, que segue o ramo mais pesado a
partir do último ponto de controle. Se a rede ficar partida ao meio por mais de 100 blocos, o selo decide: ao voltar o
contato, os nós passam para o lado selado. Só quem pôs `"selo": false` precisa parar o nó, apagar o banco e sincronizar.

### Selo

**Ligado na `comunidade-1` desde o nó 2.3.1.** A chave que sela é da charcutaria e tem o endereço
`fbbf074a21d3718f6be9e687635b50a68c0a112a81fe6aceea7ea33d1c7c0985` (`XO_COM_SELO`). Nós 2.2.2 continuam na
mesma rede, sem essa proteção. Quem não quiser confiar nela põe `"selo": false` no config do seu nó.

A mineração da rede é pequena: uma placa de vídeo a supera, e nenhuma regra só de esforço impede quem a tem de
refazer os últimos blocos. O selo resolve isso como outras moedas pequenas já fizeram: um nó assina, a cada
ciclo, o bloco que tem 2 por cima e que outro nó confirma estar na cadeia. Bloco selado não se desfaz, tenha o
ramo rival o esforço que tiver, e quem estava em outro ramo passa para o selado.

```
SELO = altura | hash | chave_pub | assinatura
assinatura de SHA256("selo|" + rede + "|" + altura + "|" + hash)
```

- Circula por `GET /selo`; `/status` traz `selado` (altura). Cada nó confere a assinatura antes de aceitar.
- Só avança: um selo que contrarie o anterior é recusado, venha de quem vier. A chave não cria moedas, não gasta
  as de ninguém e não torna válido um bloco inválido.
- Se o nó que sela parar, a rede continua, protegida pela regra dos 100 blocos.
- **É um ponto central de confiança.** Quem tem a chave escolhe entre ramos válidos ainda não selados; com ela
  isolada da rede, a volta pode desfazer blocos que os outros mineraram nesse tempo. O caminho é trocar uma chave por
  M de N quando houver mineradores independentes. Quem não quiser seguir selos usa `"selo": false` no config.
- Config de quem sela: `"selo": "nome da chave"`.
- **Troca da chave:** uma versão nova do nó traz outro `XO_COM_SELO`. Ao subir, o nó descarta o selo que a chave atual não
  assinou e o ponto final que veio dele, e volta sozinho ao ramo que a chave nova selar, sem apagar o banco. O que fazer se
  a chave sumir ou vazar está em [`docs/INCIDENTES.md`](docs/INCIDENTES.md).

O selo não impede que um atacante com mais mineração faça os blocos seguintes e deixe transações de fora.

## Taxa

Começa no mesmo bloco das condições de gasto; na `comunidade-1`, **bloco 56 000**. Assim, há
uma só mudança de regra.

- **Consenso:** entradas >= saídas; a diferença é a taxa e não passa de 1 XOTVS por transação (`taxa`). A coinbase vale
  exatamente recompensa + taxas do bloco (`coinbase`). Nenhuma moeda é criada ou destruída: o total emitido não muda.
- **Por que há teto:** a assinatura não cobre o valor das entradas, que a carteira ouve do nó. Um nó mentiroso faria a
  carteira entregar o resto como taxa; o teto limita a perda.
- **Regra do nó:** mínimo de 100 fatias por byte (`taxa_baixa`): cerca de 0,0075 XOTVS num pagamento comum. A fila e o
  bloco seguem a taxa por byte; com a fila cheia, sai a menor.
- **Preço do momento:** `taxa` em `/status` (fatias por byte; 0 = ainda não vale). Com mais de um bloco na fila, é a que
  passa na frente da última que caberia. A carteira usa esse valor e mostra `taxa=`.
- Transação sem taxa que estiver na fila na hora da ativação é descartada; envie de novo.

Com o tempo a recompensa cai pela metade a cada 525 600 blocos: a taxa é o que continuará pagando quem minera.

## Condições de gasto

**Valem a partir do bloco 56 000 da `comunidade-1`** (`XO_COM_COND_ALTURA`), por volta de 20 a 23 de janeiro de 2027,
junto com a taxa. Nó anterior ao 2.3.6 se separa da rede no primeiro bloco que gastar por condição (anterior ao 2.3.1, no primeiro que tiver taxa): atualize antes.
Antes dele, gastar por condição é recusado com `endereco`, como sempre foi. Não envie moedas para o
endereço de uma condição antes da ativação: elas ficam presas até lá.

Um só mecanismo cobre multiassinatura, trava por altura e troca por segredo. O endereço é o hash da
condição, com os mesmos 64 caracteres dos outros; quem gasta mostra a condição e cumpre uma alternativa.

```
CONDICAO    = C1= ALTERNATIVA / ALTERNATIVA ...            (1 a 4)
ALTERNATIVA = M = altura = segredo = end1 = end2 ...       (1 a 10 endereços, em ordem crescente)
endereco    = SHA256("condicao|" + CONDICAO)
PROVA       = N = segredo_revelado = chave_pub assinatura chave_pub assinatura ...
```

- Na transação, `CONDICAO` ocupa o campo `chave_pub` da entrada e `PROVA`, o da `assinatura`.
- São precisas M assinaturas, de chaves dos endereços listados, na ordem da lista. Cada uma assina
  `SHA256("cond|" + id + "|" + endereco + "|" + N)`, com o endereço da condição e a alternativa usada. Assinar só o `id`, como no
  pagamento comum, deixaria a assinatura dada num contrato gastar moeda pessoal da mesma chave se o nó mentisse sobre de quem ela é.
- `altura`: menor altura do bloco que pode incluir a transação; `0` = já.
- `segredo`: SHA-256 do texto de 64 hex que precisa ser revelado; `0` = nenhum.
- Chave pública (2648) e assinatura (4500) têm tamanho fixo e vêm coladas, sem separador.
- Erros: `endereco`, `condicao` (formato), `cedo` (altura), `segredo`, `assinatura`.
- O dono de tokens (TOKENS.md) pode ser o endereço de uma condição.

| Uso | Condição |
|---|---|
| 2 de 3 | `C1=2=0=0=A=B=C` |
| trava até o bloco 50000 | `C1=1=50000=0=A` |
| troca: B com o segredo, ou A de volta a partir do bloco 50000 | `C1=1=0=HASH=B/1=50000=0=A` |

## Escolha de cadeia

Vale a cadeia com maior esforço acumulado, respeitados os pontos de controle. Empate: fica
a que chegou primeiro.

Um pagamento é tratado como firme com **6 confirmações**: o bloco que o contém e mais 5
por cima (cerca de 6 minutos). Para valores maiores, espere **100**: daí em diante o bloco é final (ver Blocos finais). A carteira mostra `confirmado=` (saídas com 6 ou mais) ao
lado de `saldo=` (todas).

## Rede entre nós

HTTP/JSON. Peer é `host:porta` (HTTP) ou `https://host[:porta]`.

| Rota | Faz |
|---|---|
| `GET /status` | `rede`, `versao`, `altura`, `hash`, `esforco`, `bits`, `proximos_bits`, `recompensa`, `condicoes` (altura em que passam a valer; 0 = desligadas), `taxa`, `final`, `selado`, `peers`, `mempool`, `fila` |
| `GET /blocos?desde=N&bytes=B` | até 50 blocos da cadeia ativa a partir da altura N, separados por vírgula, somando até B bytes (padrão e teto 16 MB; sempre ao menos um bloco). Menos de 50 não quer dizer fim: só a resposta vazia |
| `GET /bloco/{altura}` | `altura`, `hash` e `bloco` (o texto do bloco) |
| `POST /bloco`, `POST /tx` | `{"bloco"\|"tx": texto, "origem": peer}`; vão para a fila (`ocupado` com 2000 itens ou falha ao gravar; `tamanho` para tx acima de 1 MB, política do nó) |
| `GET /peers`, `POST /peers` | lista; `{"peer": endereço}` entra na fila e é conferido antes de ser guardado |
| `GET /utxos/{endereco}` | `txid:indice:valor:altura` (altura do bloco que criou a saída), separados por vírgula |
| `GET /torneira` | `ativa`; se ativa, `valor`, `por_dia`, `hoje`, `saldo` e `endereco` da torneira |
| `POST /torneira` | `{"endereco": hex}`: paga `valor` no próximo bloco; recusa com `sem_torneira`, `endereco`, `limite` (endereço ou conexão já pediu hoje, dia UTC, ou excesso de escritas) ou `esgotada` (`por_dia` atingido) |
| `GET /tokens/{id}` | token: `simbolo`, `casas`, `emitido`, `queimado`, `emissor`, `altura`, `txid`, `indexado`; erro `token`. Fora do consenso, ver `TOKENS.md`; nó sem `"tokens": true` responde `sem_tokens` |
| `GET /tokens/saldo/{endereco}` | `tokens` (`id:simbolo:casas:quantidade`, separados por vírgula), `repetidos` (ids cujo símbolo outro token já usava antes) e `indexado` (altura já lida); erros `endereco` e `sem_tokens` |
| `GET /tx/{id}` | nó com `"indice": true`: `estado` (`confirmada` ou `pendente`), `altura`, `horario`, `confirmacoes`, `entradas` (`txid:indice:valor:endereco`), `saidas` (`valor:endereco`), até 500 de cada, com os totais em `n_entradas` e `n_saidas`, e `indexado`; erros `tx` e `sem_indice` |
| `GET /historico/{endereco}?antes=altura:pos` | nó com `"indice": true`: `movimentos` (`altura:pos:horario:txid:recebido:gasto`), 50 por vez, do mais novo ao mais antigo; `proximo` é o `antes` da página seguinte, vazio no fim; erros `endereco` (ou `antes` inválido) e `sem_indice` |
| `GET /supply`, `/supply/circulante`, `/supply/total`, `/supply/maximo` | emissão (os três últimos em texto puro, XOTVS com 8 casas) |
| `GET /` | explorador |

As respostas JSON dos `GET` levam `Access-Control-Allow-Origin: *`: são dados públicos, e qualquer
site pode lê-los. A exceção é `/peers` num nó que mostra vizinhos da rede interna. Os `POST` só valem de programas ou da página do
próprio nó: vindos de outro site no navegador, são recusados (`site`). O índice e os tokens são serviços do nó, fora do consenso.

A cada minuto cada nó confere seus peers (esquece quem falha 30 vezes seguidas ou é de outra
rede), anuncia o próprio endereço, aprende os peers dos peers (até 64) e baixa a cadeia do
que tiver mais esforço. Um nó sem endereço público (`"eu": ""`) não se anuncia e acompanha a
rede só por essa sincronização. A mempool guarda até 5000 txs; cheia, sai a de menor prioridade, ou a
nova é recusada (`cheia`). Prioridade = valor gasto x blocos parado / tamanho; é também a ordem de entrada
no bloco. São escolhas do nó, não do consenso, como o limite de 1000 saídas por tx (`tamanho`).

Enquanto não há taxa, o que limita o lixo é a idade das moedas: os primeiros 250 kB de cada bloco que o nó monta
são de qualquer transação; daí até 1 MB, só entram as de prioridade 20 000 000 ou mais (1 XOTVS parado por um
dia numa transação de 7 kB). É regra de quem monta o bloco: blocos de outros nós não são recusados por isso.

As leituras pesadas (`/blocos`, `/utxos`, `/historico`, `/tokens/saldo`) têm limite de 200 por IP público a cada
10 s (`limite`). Ao falar com vizinhos, o nó não segue redirecionamento, não lê resposta sem fim e não conecta a
IP de rede interna quando o vizinho se anuncia com nome ou IP público.

O nó pede blocos a um vizinho por vez, primeiro aos do próprio config. Quem anuncia esforço que não entrega
é marcado e, na quinta vez, esquecido. Entram na lista até 3 endereços públicos por IP ou nome.
