<p align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/img/logo_horizontal_escuro.svg">
<img src="docs/img/logo_horizontal.svg" alt="charcutaria OTVS: a coruja-de-orelhas feita de salame" width="520">
</picture>
</p>

# XOTVS, a criptomoeda da charcutaria OTVS

*Salame, salsicha ou linguiça graúdas e de qualidade é sempre com a XOTVS! Embuta tudo na charcutaria OTVS!*

O nome vem do latim *otus*, a coruja-de-orelhas; a nossa é feita de salame, com a rede de
barbante no peito, as pontas amarradas da tripa como orelhas e fatias de salame como olhos.

> **A rede comunidade foi lançada em 13/12/2026, às 21h15 (horário de Brasília), sobre o bloco
> 980 050 do Bitcoin.** É a rede de uso: não será reiniciada, não tem pré-mineração e a gênese
> dependeu do hash desse bloco, que ninguém conhecia antes ([regras](docs/LANCAMENTO.md)). A rede
> de teste `teste-1` terminou no lançamento. Para entrar sem complicação: no Linux e no macOS,
> `curl -fsSL https://raw.githubusercontent.com/charcutaria-xotvs/xotvs/main/instalar-xotvs.sh | sh`; no Windows, o
> [instalador](#instaladores); ou, à mão: instale o `advplc`
> (X-Polio ≥ 6.8.0), abra a carteira com `sh carteira.sh` (ela cria a chave e pede moedas à
> torneira do nó público, para começar sem minerar) e, se quiser minerar, copie `no.exemplo.json` com o seu endereço em
> `endereco_minerador` e rode `sh instalar.sh meu-no.json` (passo a passo em
> [Carteira](#carteira) e [Nó](#nó)).
> Defeitos: abra uma issue; falha de segurança: issue marcada `seguranca`, sem detalhes de
> exploração.

A XOTVS é a criptomoeda da charcutaria OTVS: pequena e legível, com blockchain própria escrita em X-Polio, com prova de
esforço (SHA-256), transações UTXO com assinatura híbrida pós-quântica (ML-DSA-65+Ed25519),
dificuldade reajustada a cada 30 blocos e nós que conversam por HTTP/JSON.

**Estado:** rede comunidade `comunidade-1` no ar desde 2026-12-13, com gênese sobre o bloco
980 050 do Bitcoin (ver [`docs/LANCAMENTO.md`](docs/LANCAMENTO.md)); a rede de teste `teste-1`
(2026-12-06 a 2026-12-13) terminou no lançamento. Versão atual do nó: 2.2.2, com
[tokens](#tokens), [registro de documentos](DOCUMENTOS.md), consulta de transações e histórico, tudo
fora do consenso, e o primeiro [ponto de controle](PROTOCOLO.md) da rede (bloco 15 200).
**Atualize para a 2.2.2**: ela corrige falhas de segurança das anteriores, que seguem na mesma rede mas podem ser
derrubadas ou enganadas por quem fala com elas. Software novo e sem
auditoria externa: para uso entre amigos, com valores pequenos.

- Repositório: <https://github.com/charcutaria-xotvs/xotvs>
- Explorador e nó público: <https://xotvs.itmix.com.br>
- Protocolo: [`PROTOCOLO.md`](PROTOCOLO.md)
- Tokens: [`TOKENS.md`](TOKENS.md)
- Registro de documentos: [`DOCUMENTOS.md`](DOCUMENTOS.md)
- Testes de estresse: [`docs/ESTRESSE.md`](docs/ESTRESSE.md)
- Guia de mineração, carteira e nó: [`docs/PAPER_XOTVS.md`](docs/PAPER_XOTVS.md) ([PDF](docs/PAPER_XOTVS.pdf))
- Licença: [AGPL-3.0](LICENSE)

| Explorador do nó público | Carteira no navegador |
|---|---|
| ![Explorador da rede teste-1 em xotvs.itmix.com.br, com a torneira e os últimos blocos](docs/img/explorador.png) | ![Carteira no navegador: saldo, endereço com QR code para receber, envio com leitura de QR e torneira](docs/img/carteira.png) |

<sub>Telas reais de 2026-12-06: o explorador é o do nó público na rede de teste; a carteira é
uma carteira de demonstração que recebeu 5 XOTVS da torneira.</sub>

## Números

| | |
|---|---|
| Unidade | 1 XOTVS = 10^8 fatias |
| Recompensa | 50 XOTVS por bloco, metade a cada 525 600 blocos (~1 ano a 60 s) |
| Emissão máxima | 52 559 949,942184 XOTVS |
| Pré-mineração | nenhuma |
| Bloco | alvo de 60 s, até 500 transações |
| Taxa | nenhuma até o bloco 56 000; depois, a partir de 100 fatias por byte (cerca de 0,0075 XOTVS por pagamento) |

Supply para agregadores: `GET /supply/circulante`, `/supply/total` e `/supply/maximo`
(texto puro) ou `GET /supply` (JSON).

## Requisito

`advplc` (X-Polio ≥ 6.8.0) no `PATH`, Linux com systemd para rodar como serviço. Os testes
usam `curl` e `python3`.

## Arquivos

| Arquivo | Papel |
|---|---|
| `nucleo.prw` | formato texto, hash, prova de esforço, reajuste, emissão, assinatura, validação |
| `cadeia.prw` | SQLite: blocos, cadeia ativa, UTXO, mempool, peers, reorganização |
| `tokens_formato.prw` | formato dos comandos de token ([TOKENS.md](TOKENS.md)) |
| `tokens.prw` | indexador de tokens, opcional e fora do consenso |
| `indice.prw` | índice de transações e histórico por endereço, opcional e fora do consenso |
| `xotvs.prw` | o nó: rotas REST + job que aplica a fila, propaga, mantém peers e minera |
| `carteira.sh` | abre a carteira no navegador (servidor local `carteira_web.prw` + `carteira.html`) |
| `carteira.prw` | carteira de terminal: gerar chave, endereço, saldo, enviar, vários destinos, documentos, tokens |
| `carteira_comum.prw` | lógica comum às duas carteiras |
| `qr.js` | texto dos QR codes da carteira (`xotvs:<endereço>[?valor=<fatias>]`) |
| `vendor/` | bibliotecas de QR code de terceiros, servidas pela própria carteira ([origem e licenças](vendor/LEIA-ME.md)) |
| `explorador.html` | explorador servido pelo nó em `GET /` |
| `instalar.sh` | instala o nó como serviço systemd |
| `lancamento/` | lançamento da rede comunidade: `lancar.sh`, `genese.prw`, `confere.prw` |
| `no.exemplo.json` | config de exemplo de um nó |

## Carteira

No navegador:

```sh
sh carteira.sh minha        # pede a senha, abre http://127.0.0.1:18899/#<token da sessao>
```

A página cria a chave (na primeira vez), mostra saldo total e confirmado, o endereço para
receber (com QR code, que pode já pedir um valor), envia a um ou vários destinos (com uma tela
de revisão antes), cria e usa contratos, emite e move tokens, registra documentos e pede moedas à torneira do nó. Para enviar, dá para ler o QR de quem recebe pela câmera ou de
uma imagem (foto, print): o destino e o valor são preenchidos e o envio ainda passa pela
revisão. O QR contém só `xotvs:<endereço>` ou `xotvs:<endereço>?valor=<fatias>`
(1 XOTVS = 100 000 000 fatias); a leitura aceita também o endereço puro. Ela só existe
em `127.0.0.1` enquanto o terminal do `carteira.sh` estiver aberto; a chave e a senha não
saem da máquina, e cada sessão tem um token aleatório que outro site aberto no navegador não
conhece. Outro nó: `XOTVS_NO=host:porta sh carteira.sh minha`. Num computador usado por mais gente,
abra com `XOTVS_ABRIR=0` e cole o link no navegador: aberto pelo programa, ele aparece na lista de
processos para os outros usuários da máquina.

No terminal:

```sh
export ADVPP_PQ_PASS='senha-da-chave'       # ou <NOME>_PQ_PASS
XOTVS_ACAO=gerar XOTVS_CARTEIRA=alice advplc run carteira.prw      # endereco=<hex>
XOTVS_ACAO=saldo XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
XOTVS_ACAO=enviar XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br \
  XOTVS_DESTINO=<endereco> XOTVS_VALOR=100000000 advplc run carteira.prw   # 1 XOTVS
```

`saldo` imprime `saldo=` (tudo) e `confirmado=` (só saídas com 6 ou mais confirmações, o
que vale como pagamento firme). As chaves ficam em `~/.advpp/keys/<nome>.{private,public}.json`
(a privada cifrada com a senha). Quem perde a chave ou a senha perde as moedas.

Vários destinos numa transação só (até 100; se uma linha for inválida, nada é enviado):

```sh
XOTVS_ACAO=pagar XOTVS_PAGAMENTOS=<endereco>:<fatias>,<endereco>:<fatias> XOTVS_CARTEIRA=alice \
  XOTVS_NO=https://xotvs.itmix.com.br advplc run carteira.prw
```

Registrar e conferir documentos: [DOCUMENTOS.md](DOCUMENTOS.md).

### Tokens

Qualquer carteira com saldo pode emitir um token próprio, e transferir ou queimar os que tem. Os
tokens ficam fora do consenso: leia [TOKENS.md](TOKENS.md) antes de dar valor a um. O nó usado
precisa ter `"tokens": true` no config.

```sh
export XOTVS_CARTEIRA=alice XOTVS_NO=127.0.0.1:18801
XOTVS_ACAO=emitir XOTVS_SIMBOLO=PRESUNTO XOTVS_CASAS=2 XOTVS_QUANTIDADE=100000 advplc run carteira.prw   # 1000,00; imprime id_token=
XOTVS_ACAO=tokens advplc run carteira.prw                                    # token=<id>:<simbolo>:<casas>:<quantidade>
XOTVS_ACAO=transferir XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=2500 XOTVS_DESTINO=<endereco> advplc run carteira.prw
XOTVS_ACAO=queimar XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=500 advplc run carteira.prw
```

O símbolo não é único: confira sempre o id. Espere o bloco (`tokens` mostra o saldo novo) antes
de enviar outra transação da mesma carteira.

### Condições (multiassinatura, trava e troca)

Na rede comunidade valem a partir do bloco 56 000 (por volta de 20 a 23 de janeiro de 2027), junto com a taxa; a
carteira recusa antes disso. **Atualize o nó e a carteira para a 2.3.6 ou mais nova até lá:** nó anterior se separa da rede,
e contrato assinado por carteira anterior é recusado.
O formato está em [`PROTOCOLO.md`](PROTOCOLO.md), seção "Condições de gasto".

**No navegador** (carteira 2.3.2 ou mais nova), aba *Contratos*: escolha o tipo (aprovação em grupo, só depois de uma
data, herança ou troca com segredo), confira a regra e crie. Mande o texto do contrato a quem participa. Para retirar,
prepare a proposta, assine e passe o arquivo a quem falta assinar; a última assinatura envia o pagamento. Os contratos
ficam em `~/.advpp/keys/<nome>.contratos.txt`: **inclua esse arquivo na cópia de segurança da chave**.

No terminal, a proposta é o mesmo arquivo, então uma pessoa pode assinar por lá e outra pelo navegador:

```sh
export XOTVS_NO=127.0.0.1:18801 XOTVS_ARQUIVO=proposta.txt
# 1. endereço da condição (aqui, 2 de 3); pague a ele como a qualquer outro
XOTVS_ACAO=condicao XOTVS_CARTEIRA=ana XOTVS_CONDICAO="C1=2=0=0=<A>=<B>=<C>" advplc run carteira.prw
# 2. alguém propõe o pagamento; o arquivo passa de mão em mão
XOTVS_ACAO=propor XOTVS_CARTEIRA=ana XOTVS_CONDICAO="C1=2=..." XOTVS_DESTINO=<endereço> XOTVS_VALOR=<fatias> advplc run carteira.prw
# 3. cada um confere o que vai pagar e assina repetindo o código "confere="; a última assinatura envia
XOTVS_ACAO=assinar XOTVS_CARTEIRA=bia advplc run carteira.prw
XOTVS_ACAO=assinar XOTVS_CARTEIRA=bia XOTVS_CONFERE=<código> advplc run carteira.prw
```

- **Guarde o texto da condição.** O endereço é só o hash dela: sem o texto, ninguém gasta as moedas.
- `XOTVS_ALTERNATIVA` (padrão 1) escolhe a alternativa e `XOTVS_SEGREDO` revela o segredo; valem na
  primeira assinatura.
- Segredo: `head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'`; o hash dele: `printf %s "$SEGREDO" | sha256sum`.
- Tokens de uma condição saem do mesmo jeito: em `propor`, use `XOTVS_ID_TOKEN` e `XOTVS_QUANTIDADE` no lugar
  de `XOTVS_VALOR`. A condição precisa ter também 2 fatias de XOTVS.

### Torneira

O nó público dá 5 XOTVS por endereço por dia (até 20 pedidos por dia no total) a quem quer
começar sem minerar: pelo botão da carteira, pelo explorador ou com
`curl -X POST -H 'Content-Type: application/json' -d '{"endereco":"<hex>"}' https://xotvs.itmix.com.br/torneira`.
Ela se abastece com a mineração do próprio nó.

## Instaladores

Para quem só quer entrar na rede, sem instalar o X-Polio: os pacotes pré-compilados trazem o
`advplc` junto. A instalação cria a carteira `minha` (pede uma senha de pelo menos 8
caracteres; a senha **não** fica gravada), configura um nó que minera para ela e o liga
sozinho a cada login, com prioridade mínima de CPU e escutando só em `127.0.0.1`. A carteira
abre pelo atalho **Carteira XOTVS**, que pede a senha e usa o nó local. Reinstalar atualiza os
programas e preserva carteira e configuração; desinstalar remove o nó e **preserva** a carteira
(`~/.advpp/keys/minha.*.json`; no Windows, `%USERPROFILE%\.advpp\keys`).

**Linux e macOS, um comando** (detecta sistema e processador, baixa o pacote certo, confere a
assinatura e a soma SHA-256 e instala; sem `ssh-keygen` (OpenSSH) não instala; rodar de novo atualiza):

```sh
curl -fsSL https://raw.githubusercontent.com/charcutaria-xotvs/xotvs/main/instalar-xotvs.sh | sh
```

Esse comando confia no GitHub para entregar o próprio instalador. **Para não depender só dele**, confira antes de rodar.
A chave que assina também está em <https://xotvs.itmix.com.br/#comecar>, que não passa pelo GitHub: compare as duas.

```sh
B=https://github.com/charcutaria-xotvs/xotvs/releases/latest/download
curl -fsSLO $B/instalar-xotvs.sh && curl -fsSLO $B/SHA256SUMS && curl -fsSLO $B/SHA256SUMS.sig
echo 'xotvs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILtRbS/6y2GAdsiYHGFtTusPPsz+9qjz/0WktJegtM2J' > assinante
ssh-keygen -Y verify -f assinante -I xotvs -n xotvs -s SHA256SUMS.sig < SHA256SUMS \
  && grep instalar-xotvs.sh SHA256SUMS | sha256sum -c && sh instalar-xotvs.sh
```

(No macOS, `shasum -a 256 -c` no lugar de `sha256sum -c`.)

**Windows:** baixe e abra o [instalador](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-windows-amd64.exe) (não pede administrador;
instala em `%LOCALAPPDATA%\charcutaria-xotvs` e põe o nó na pasta Inicializar). Por não ser
assinado, o Windows pode avisar "O Windows protegeu o computador": *Mais informações* →
*Executar assim mesmo*. Para atualizar, abra o instalador novo: ele para o nó, troca o programa e
mantém carteira e configuração. Com os instaladores até a 2.3.4 aparecia "Erro ao abrir o arquivo": use o da 2.3.5 em diante.

**Debian, Ubuntu, Mint** também têm `.deb`: `curl -L -o xotvs.deb https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-amd64.deb && sudo apt install ./xotvs.deb`
(ARM64: `xotvs-linux-arm64.deb`); depois abra **Carteira XOTVS** no menu (ou rode `xotvs`): no
primeiro uso cria a sua carteira e liga o seu nó. Um `.deb` novo atualiza o nó no próximo login.

Pacotes avulsos: [Linux x86-64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-amd64.tar.gz), [Linux ARM64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-arm64.tar.gz),
[macOS Apple Silicon](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-macos-arm64.tar.gz), [macOS Intel](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-macos-amd64.tar.gz)
(`tar xzf` e `sh xotvs-*/instalar.sh`).

No Linux o nó é o serviço systemd de usuário `charcutaria-xotvs` (para rodar mesmo sem login:
`loginctl enable-linger $USER`); no macOS, o LaunchAgent `com.charcutaria.xotvs`, e a carteira abre pelo
atalho `~/Applications/Carteira XOTVS.command`. Somas SHA-256 em [`SHA256SUMS`](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/SHA256SUMS), assinadas
em `SHA256SUMS.sig`. O instalador de um comando confere as duas coisas sozinho. **`.deb`, `.exe` e pacotes avulsos não se
conferem sozinhos.** Baixe junto os dois arquivos, crie o `assinante` como acima e rode:

```sh
ssh-keygen -Y verify -f assinante -I xotvs -n xotvs -s SHA256SUMS.sig < SHA256SUMS && sha256sum -c --ignore-missing SHA256SUMS
```

No Windows 10/11, no Prompt de Comando (`cmd`), na pasta dos arquivos. As duas últimas linhas têm de mostrar o mesmo código:

```bat
echo xotvs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILtRbS/6y2GAdsiYHGFtTusPPsz+9qjz/0WktJegtM2J> assinante
ssh-keygen -Y verify -f assinante -I xotvs -n xotvs -s SHA256SUMS.sig < SHA256SUMS
certutil -hashfile xotvs-windows-amd64.exe SHA256
findstr windows SHA256SUMS
```

Pacote mais antigo que o instalado é recusado; para voltar de propósito, `XOTVS_VOLTAR=1`. Quem recusa é o próprio pacote, então isso não
vale para os feitos antes da regra: até a 2.3.2 no Linux e no macOS, até a 2.3.3 no Windows. No `.deb`, quem avisa é o `apt`, que pede confirmação.

O `.exe` do Windows não tem certificado comercial, então o aviso do SmartScreen continua. Os
instaladores entram na rede comunidade.

Gerar os pacotes: `sh pacotes/empacotar.sh <rede> <saída>` com o `advplc` de cada alvo em
`XOTVS_ADVPLC_LINUX_AMD64`, `XOTVS_ADVPLC_LINUX_ARM64`, `XOTVS_ADVPLC_DARWIN_AMD64`,
`XOTVS_ADVPLC_DARWIN_ARM64` e `XOTVS_ADVPLC_WINDOWS_AMD64` (o
Windows precisa do `makensis`).

## Nó

Copie `no.exemplo.json`, ponha o endereço da sua carteira em `endereco_minerador` e:

```sh
sh instalar.sh meu-no.json          # serviço systemd "xotvs"
# ou, à mão:
TZ=UTC XOTVS_REDE=comunidade XOTVS_CONFIG=meu-no.json advplc run xotvs.prw --db-path meu-no-comunidade.db
```

| Campo do config | |
|---|---|
| `porta` | porta HTTP do nó |
| `eu` | endereço pelo qual outros nós alcançam este (`host:porta` ou `https://host`); vazio = nó sem endereço público, que só acompanha a rede |
| `peers` | nós para começar; o resto vem da troca de peers |
| `endereco_minerador` | quem recebe as recompensas |
| `minerar` | `true` ou `false` |
| `ocultar_privados` | `true` para `/peers` não revelar endereços de rede interna |
| `tokens` | `true` para o nó indexar tokens e responder em `/tokens/...` ([TOKENS.md](TOKENS.md)); desligado por padrão, ligado nas instalações novas dos pacotes |
| `indice` | `true` para o nó responder em `/tx/...` e `/historico/...`; desligado por padrão, aumenta o banco em cerca de 70% |

Variáveis: `XOTVS_REDE` (`comunidade` para a rede de uso; sem ela o nó roda `teste`, a rede
de ensaio já encerrada; ou `local` para laboratório com `XOTVS_BITS`, `XOTVS_JANELA`, `XOTVS_ALVO` e `XOTVS_CHECKPOINTS`) e
`XOTVS_CICLO` (segundos entre manutenções, padrão 60).

Rotas: `GET /status`, `GET /blocos?desde=N`, `GET /bloco/{altura}`, `POST /bloco`, `POST /tx`,
`GET|POST /peers`, `GET /utxos/{endereco}`, `GET /tokens/{id}`, `GET /tokens/saldo/{endereco}`, `GET /tx/{id}`, `GET /historico/{endereco}`, `GET /supply[/circulante|/total|/maximo]`, `GET /`.

As consultas (`GET` em JSON) podem ser lidas por páginas de outros sites; os envios (`POST`), não.

## Testes

```sh
sh testes/rodar.sh               # unidade: núcleo, regras, reajuste, cadeia, reorganização, QR (com node)
sh testes/cenario_no_unico.sh    # nó sozinho, lixo na rede, limites, reinício
sh testes/cenario_carteira.sh    # carteira de terminal e seus erros
sh testes/cenario_carteira_web.sh  # carteira no navegador: token, origem, enviar, criar
sh testes/cenario_cruzado.sh    # quatro carteiras usam tudo umas com as outras, com saldos exatos (docs/TESTE-CRUZADO.md)
sh testes/cenario_tela.sh       # a tela num navegador (Playwright): contratos entre duas pessoas; propostas e sites hostis
sh testes/cenario_selo.sh        # atacante com mais mineração contra um pagamento selado; regras da taxa; chave do selo vazada e trocada
sh testes/cenario_diferencial.sh # o nó e o validador em Python dão o mesmo veredito a milhares de blocos sorteados
sh testes/cenario_exposicao.sh   # site aberto no navegador contra o nó, 64 vizinhos lentos (Playwright)
sh testes/cenario_rede_lenta.sh  # 12 nós com ~400 ms de ida e volta e 1% de perda, um deles morto à força (precisa de unshare e tc)
sh testes/cenario_fronteira.sh   # troca de ramo em volta do bloco de ativação, em 60 ordens de chegada
unshare -Urm sh testes/cenario_queda.sh  # processo morto e disco cheio no meio da gravação
sh testes/cenario_condicao.sh    # condições de gasto, inclusive com tokens
sh testes/cenario_torneira.sh    # torneira: limites por endereço, conexão e dia
sh testes/cenario_checkpoint.sh  # ponto de controle: cadeia rival mais pesada recusada
sh testes/cenario_tokens.sh      # tokens: rotas, emitir, transferir, queimar, nó sem tokens
sh testes/cenario_estresse.sh    # carga de transações, gasto duplo, nó morto à força
sh testes/cenario_separacao.sh   # rede partida e religada; erro interno encerra o nó
sh testes/cenario_servicos.sh    # /tx, /historico, vários destinos, documentos, leitura por outros sites
sh testes/cenario_instalador.sh  # pacote Linux: instala, nó só em 127.0.0.1 minerando para a carteira, reinstala, atualiza, desinstala
sh testes/cenario_deb.sh         # .deb de verdade (dpkg -i/-r) num container Debian 12 (pulado sem docker)
sh testes/cenario_script.sh      # instalador de um comando (soma SHA-256) e ramo macOS simulado
sh testes/cenario_peers.sh       # anúncio, troca de peers, nó sem endereço, rede errada
sh testes/cenario_tres_nos.sh    # rede, partição, convergência, peer morto (~3 min)
```

## Segurança

Software novo e pequeno, sem auditoria externa. Não guarde nele nada que você não possa
perder. A mineração ainda é pequena: quem alugar mais poder de cálculo que ela pode desfazer os últimos
minutos de pagamentos. Desde o nó 2.3.1, um bloco selado (veja `selado` em `/status` e Selo em
[PROTOCOLO.md](PROTOCOLO.md)) não se desfaz; para valores maiores, espere o selo passar do bloco do
pagamento. Falhas: avise em particular pelo
[relato privado do GitHub](https://github.com/charcutaria-xotvs/xotvs/security/advisories/new), não por issue pública.
