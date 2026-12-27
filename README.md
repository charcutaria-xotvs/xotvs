<p align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/img/logo_horizontal_escuro.svg">
<img src="docs/img/logo_horizontal.svg" alt="charcutaria OTVS: a coruja-de-orelhas feita de salame" width="520">
</picture>
</p>

# XOTVS, a criptomoeda da charcutaria OTVS

*Salame, salsicha ou linguiça graúdas e de qualidade é sempre com a XOTVS! Embuta tudo na charcutaria OTVS!*

Uma criptomoeda pequena e legível, com blockchain própria escrita em X-Polio (AdvPL). Tem carteira no
navegador, assinatura pós-quântica, tokens, registro de documentos e contratos entre pessoas. A rede
`comunidade-1` está no ar desde 13/12/2026, sem pré-mineração, e não será reiniciada.

[Site e explorador](https://xotvs.itmix.com.br) · [Baixar](https://github.com/charcutaria-xotvs/xotvs/releases/latest) · [Protocolo](PROTOCOLO.md) · [O que dá para fazer](docs/FUNCIONALIDADES.md) · [Relatar falha de segurança](https://github.com/charcutaria-xotvs/xotvs/security/advisories/new)

<p align="center">
<img src="docs/img/explorador.png" alt="Site da rede: último bloco, até onde a cadeia está selada, moedas emitidas, busca e lista de blocos" width="820">
</p>

> [!IMPORTANT]
> **Atualize o nó e a carteira para a 2.3.6 ou mais nova antes do bloco 56 000**, previsto para 19 a 23 de
> janeiro de 2027. Nele começam os contratos e a taxa. Nó anterior se separa da rede, e contrato assinado por
> carteira anterior é recusado.

> [!WARNING]
> Software novo e sem auditoria externa. Use entre gente conhecida, com valores que você possa perder.

**Neste documento:** [O que dá para fazer](#o-que-dá-para-fazer) · [Começar](#começar) · [Carteira](#carteira) ·
[Contratos](#contratos) · [Tokens](#tokens) · [Documentos](#documentos) · [Segurança](#segurança) ·
[Números](#números) · [Conferir o download](#conferir-o-download) · [Terminal](#carteira-no-terminal) · [Nó](#nó) ·
[API](#api) · [Desenvolvimento](#desenvolvimento)

## O que dá para fazer

| Função | Exemplo | Quando |
|---|---|---|
| Pagar e receber, com QR code que já traz o valor | cobrar no balcão, dividir a conta | já |
| Pagar até 100 destinos numa transação | prêmios, rateio | já |
| [Registrar documento](#documentos) | provar que um arquivo existia numa data, sem enviá-lo | já |
| [Criar, transferir e queimar tokens](#tokens) | vale, ponto de fidelidade, ingresso | já |
| Consultar bloco, transação e histórico | comprovante, extrato | já |
| Ler a rede de outro site ou programa | loja que confere o pagamento | já |
| Minerar | 50 XOTVS por bloco, com o computador de casa | já |
| [Aprovação em grupo](#contratos) | caixa de clube: 2 de 3 aprovam cada saída | bloco 56 000 |
| [Só depois de uma data](#contratos) | poupança, presente | bloco 56 000 |
| [Herança](#contratos) | você usa quando quiser; a outra pessoa, só depois da data | bloco 56 000 |
| [Troca com segredo](#contratos) | trocar por outra moeda sem confiar no outro lado | bloco 56 000 |

## Começar

**Linux e macOS**, um comando, que também serve para atualizar:

```sh
curl -fsSL https://raw.githubusercontent.com/charcutaria-xotvs/xotvs/main/instalar-xotvs.sh | sh
```

Ele baixa o pacote do seu sistema, confere a assinatura e a soma SHA-256 e instala. Precisa do `ssh-keygen` (OpenSSH).

**Windows 10 e 11:** baixe e abra o
[instalador](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-windows-amd64.exe). Não pede
administrador. Ele não tem certificado comercial, então o Windows pode mostrar "O Windows protegeu o computador":
[confira o arquivo](#conferir-o-download) e escolha *Mais informações*, *Executar assim mesmo*.

**Debian, Ubuntu e Mint** também têm `.deb`
([x86-64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-amd64.deb),
[ARM64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-arm64.deb)):
`sudo apt install ./xotvs-linux-amd64.deb` e abra **Carteira XOTVS** no menu.

Depois de instalar:

1. **Escolha uma senha** de pelo menos 8 caracteres. Ela protege a chave da carteira e não fica gravada. **Quem perde a
   chave ou a senha perde as moedas.**
2. **Abra a Carteira XOTVS** pelo atalho. O seu nó já está ligado: só escuta no próprio computador, minera para você com
   prioridade mínima e volta sozinho a cada login.
3. **Peça moedas à torneira**, no botão da carteira ou no site: 5 XOTVS por endereço por dia, até 20 pedidos por dia no
   total.
4. **Faça uma cópia** dos arquivos da carteira: `~/.advpp/keys/minha.*` (no Windows, `%USERPROFILE%\.advpp\keys`).

Reinstalar atualiza os programas e mantém carteira e configuração. Desinstalar remove o nó e mantém a carteira.

## Carteira

| Enviar | Receber |
|---|---|
| ![Tela Enviar: taxa do momento, destino, valor, e leitura de QR pela câmera ou por imagem](docs/img/carteira.png) | ![Tela Receber: endereço, QR code e campo para pedir um valor](docs/img/carteira_receber.png) |

- **Enviar** a um ou vários destinos, digitando ou lendo o QR pela câmera ou por uma imagem. Tudo passa por uma tela de
  revisão antes de sair.
- **Valor alto se divide sozinho.** Quem minera junta muitas moedas de 50, e só cabem 137 em cada transferência (6 850 XOTVS).
  Acima disso a carteira diz em quantas vai dividir e a taxa total, e só envia depois que você confirmar. Vai até 20 por envio.
- **Receber** com QR code, que pode já pedir o valor.
- **Saldo firme separado do total:** é o que tem 6 blocos ou o [selo](#proteção-da-rede).
- A tela se ajusta a janelas estreitas e ao modo claro ou escuro do sistema.

A carteira roda no seu computador, em `127.0.0.1`, e só enquanto o programa dela estiver aberto.

<sub>Telas reais. As da carteira são da versão 2.3.6 numa rede de teste, com moedas sem valor e contratos já ativos; a do site
é da rede comunidade, em 26/12/2026.</sub>

## Contratos

Um contrato guarda moedas ou tokens e só os solta quando a regra é cumprida. **Quem confere a regra é a rede**, não a
carteira nem a charcutaria. Valem a partir do **bloco 56 000**; antes disso a carteira recusa.

| 1. Escolha a regra | 2. Coloque moedas |
|---|---|
| ![Criar contrato: aprovação em grupo, só depois de uma data, herança ou troca com segredo, com resumo da regra](docs/img/contrato_criar.png) | ![Lista de contratos: saldo, regra e botões para colocar moedas, retirar, copiar e baixar](docs/img/contrato_lista.png) |
| **3. Confira a retirada** | **4. Passe a quem falta assinar** |
| ![Retirada para conferir: de onde sai, quem recebe, quanto volta ao contrato e a taxa](docs/img/contrato_conferir.png) | ![Proposta assinada por 1 de 2, com botões para baixar ou copiar](docs/img/contrato_assinado.png) |

- **Mande o texto do contrato a quem participa.** Cada pessoa confere e assina; a última assinatura envia o pagamento.
- **Guarde o texto do contrato.** O endereço é só o código dele: sem o texto, ninguém retira as moedas. Ele fica em
  `~/.advpp/keys/<nome>.contratos.txt`; inclua esse arquivo na cópia de segurança.
- **A regra não muda depois de criada.** Confira os endereços antes: regra impossível de cumprir prende as moedas.
- **Não mande moedas a um contrato antes do bloco 56 000:** elas ficariam presas até lá.
- As datas viram número de bloco, então podem adiantar ou atrasar.

São essas quatro regras e combinações delas, não programas livres. O formato está em
[PROTOCOLO.md](PROTOCOLO.md#condições-de-gasto).

## Tokens

![Tela de tokens: saldo do token VALE, id e botões de transferir, queimar e emitir](docs/img/tokens.png)

Qualquer carteira com saldo pode emitir um token, transferir e queimar. Queime o vale quando for usado, para não valer
duas vezes. Um contrato também pode guardar tokens.

- **O símbolo não é único.** Confira sempre o id; a carteira e o site avisam quando outro token já usava o mesmo símbolo.
- **Quem emite é que honra o vale.** A rede registra os comandos, mas os saldos são calculados pelo nó, fora do consenso.

Regras completas em [TOKENS.md](TOKENS.md).

## Documentos

![Tela de documentos: escolher um arquivo para registrar ou conferir](docs/img/documentos.png)

Registra na rede o código SHA-256 de um arquivo, para provar depois que ele já existia. O arquivo não sai do seu
computador. Qualquer pessoa confere no [site](https://xotvs.itmix.com.br), em *Documento*. O registro não prova autoria, e a
data é a do relógio de quem minerou o bloco. Detalhes em [DOCUMENTOS.md](DOCUMENTOS.md).

## Segurança

### Proteção da rede

| Proteção | O que faz |
|---|---|
| **Assinatura híbrida pós-quântica** | cada pagamento leva ML-DSA-65 e Ed25519 juntas |
| **Selo** | um nó da charcutaria assina os blocos recentes já confirmados por outro nó. Bloco selado não se desfaz, mesmo por quem tenha mais mineração que a rede |
| **Blocos finais** | com 100 blocos por cima e a confirmação de outro nó, o bloco não volta mais, mesmo sem selo |
| **Ponto de controle** | o hash do bloco 15 200 está no código: nenhuma cadeia rival passa por trás dele |
| **Teto de taxa** | nenhuma transação paga mais de 1 XOTVS: um nó mentiroso não consegue fazer a carteira queimar o saldo |
| **Assinatura presa ao contrato** | a assinatura dada num contrato só vale para aquele contrato e aquela regra |

### Proteção da carteira

| Proteção | O que faz |
|---|---|
| **Chave cifrada** | a chave privada fica cifrada com a sua senha, e nenhuma das duas sai do computador |
| **Sessão com código próprio** | outro site aberto no navegador não consegue mandar na carteira |
| **Revisão antes de enviar** | mostra quem recebe e quanto; nada sai sem confirmar |
| **Proposta hostil recusada** | recusa retirada que destruiria moedas ou pagaria taxa acima do teto |
| **Valor ambíguo recusado** | `1.000` é recusado, em vez de virar 1 |

### Proteção do nó

| Proteção | O que faz |
|---|---|
| **Limites por endereço IP** | 100 envios e 200 leituras pesadas a cada 10 segundos |
| **Vizinhos desconfiados** | no máximo 3 por máquina; quem promete blocos e não entrega é esquecido |
| **Rede interna protegida** | não segue redirecionamento nem conecta à sua rede por indicação de um vizinho público |
| **Envio só do próprio nó** | páginas de outros sites podem ler, mas não enviar |
| **Fila por taxa** | depois do bloco 56 000, quem paga mais por byte passa na frente; lixo barato sai primeiro |

### Proteção do download

Os pacotes têm soma SHA-256 e lista assinada. O instalador de um comando confere os dois, e pacote mais antigo que o
instalado é recusado. [Como conferir à mão](#conferir-o-download).

### O que isso não resolve

- **A mineração da rede é pequena.** Quem alugar mais poder de cálculo pode desfazer os blocos ainda não selados e deixar
  pagamentos de fora. Para valores maiores, espere o selo passar do bloco do pagamento.
- **O selo depende de uma chave só**, a da charcutaria. Ela não cria moedas nem gasta as de ninguém, mas é um ponto
  central de confiança. Para não segui-la, use `"selo": false` no seu nó.
- **Uma inundação de transações falsas** deixa a mineração do nó atacado mais lenta.
- **Nada é secreto:** valores, endereços, tokens e contratos usados são públicos.
- **Não houve auditoria externa.**

Achou uma falha? Use o [relato privado](https://github.com/charcutaria-xotvs/xotvs/security/advisories/new), nunca uma
issue pública. Veja [SECURITY.md](SECURITY.md). O que fazer se a chave do selo vazar ou sumir está em
[docs/INCIDENTES.md](docs/INCIDENTES.md).

## Números

| | |
|---|---|
| Unidade | 1 XOTVS = 100 000 000 fatias |
| Bloco | um a cada 60 s, em média; até 500 transações |
| Dificuldade | SHA-256, reajustada a cada 30 blocos |
| Recompensa | 50 XOTVS por bloco, metade a cada 525 600 blocos (cerca de 1 ano) |
| Emissão máxima | 52 559 949,942184 XOTVS |
| Pré-mineração | nenhuma |
| Taxa | nenhuma até o bloco 56 000; depois, cerca de 0,0075 XOTVS por pagamento comum, para quem minera |
| Pagamento firme | 6 blocos (cerca de 6 minutos) ou o selo |

A gênese usa o hash do bloco 980 050 do Bitcoin, que ninguém conhecia antes: [docs/LANCAMENTO.md](docs/LANCAMENTO.md).

## Conferir o download

O instalador de um comando confere o pacote, mas confia no GitHub para entregar o próprio instalador. **O `.deb`, o `.exe` e
os pacotes avulsos não se conferem sozinhos.** Compare a chave abaixo com a que está em
<https://xotvs.itmix.com.br/#comecar>, que não passa pelo GitHub.

**Linux e macOS**, na pasta do arquivo baixado (no macOS, `shasum -a 256` no lugar de `sha256sum`):

```sh
B=https://github.com/charcutaria-xotvs/xotvs/releases/latest/download
curl -fsSLO $B/SHA256SUMS && curl -fsSLO $B/SHA256SUMS.sig
echo 'xotvs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILtRbS/6y2GAdsiYHGFtTusPPsz+9qjz/0WktJegtM2J' > assinante
ssh-keygen -Y verify -f assinante -I xotvs -n xotvs -s SHA256SUMS.sig < SHA256SUMS && sha256sum -c --ignore-missing SHA256SUMS
```

Para conferir também o instalador de um comando, baixe-o antes com `curl -fsSLO $B/instalar-xotvs.sh` e, depois da
conferência, rode `sh instalar-xotvs.sh`.

**Windows**, no Prompt de Comando, com [`SHA256SUMS`](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/SHA256SUMS)
e [`SHA256SUMS.sig`](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/SHA256SUMS.sig) na mesma pasta. As duas
últimas linhas têm de mostrar o mesmo código:

```bat
echo xotvs ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILtRbS/6y2GAdsiYHGFtTusPPsz+9qjz/0WktJegtM2J> assinante
ssh-keygen -Y verify -f assinante -I xotvs -n xotvs -s SHA256SUMS.sig < SHA256SUMS
certutil -hashfile xotvs-windows-amd64.exe SHA256
findstr windows SHA256SUMS
```

**Pacotes avulsos** (`tar xzf` e `sh xotvs-*/instalar.sh`):
[Linux x86-64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-amd64.tar.gz),
[Linux ARM64](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-linux-arm64.tar.gz),
[macOS Apple Silicon](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-macos-arm64.tar.gz),
[macOS Intel](https://github.com/charcutaria-xotvs/xotvs/releases/latest/download/xotvs-macos-amd64.tar.gz).

Para voltar de propósito a uma versão anterior, use `XOTVS_VOLTAR=1`. Pacotes de Linux e macOS até a 2.3.2 e de Windows até a
2.3.3 são anteriores a essa trava e não recusam a volta. No `.deb`, quem avisa é o `apt`.

## Carteira no terminal

Daqui em diante, a partir do código-fonte: precisa do `advplc` (X-Polio 6.8.0 ou mais novo) no `PATH`.

```sh
sh carteira.sh minha                         # abre a carteira do navegador
XOTVS_NO=host:porta sh carteira.sh minha     # usando outro nó
XOTVS_ABRIR=0 sh carteira.sh minha           # só mostra o link, para você colar no navegador
```

Use `XOTVS_ABRIR=0` em computador dividido: aberto pelo programa, o link aparece na lista de processos para os outros usuários.

```sh
export ADVPP_PQ_PASS='senha-da-chave' XOTVS_CARTEIRA=alice XOTVS_NO=https://xotvs.itmix.com.br
XOTVS_ACAO=gerar advplc run carteira.prw                                                  # endereco=
XOTVS_ACAO=saldo advplc run carteira.prw                                                  # saldo= e confirmado=
XOTVS_ACAO=enviar XOTVS_DESTINO=<endereco> XOTVS_VALOR=100000000 advplc run carteira.prw   # 1 XOTVS
XOTVS_ACAO=pagar XOTVS_PAGAMENTOS=<endereco>:<fatias>,<endereco>:<fatias> advplc run carteira.prw
XOTVS_PARTES=6 XOTVS_ACAO=enviar XOTVS_DESTINO=<endereco> XOTVS_VALOR=<fatias> advplc run carteira.prw   # valor alto
XOTVS_ACAO=registrar XOTVS_HASH=<sha256> advplc run carteira.prw                          # documento
```

Se o valor não couber numa transferência, `enviar` e `pagar` respondem `erro=partes` com a quantidade e a taxa total, e nada sai.
Repita com `XOTVS_PARTES` igual a essa quantidade para confirmar.

<details>
<summary><b>Tokens no terminal</b></summary>

O nó usado precisa de `"tokens": true`. Espere o bloco antes de enviar outra transação da mesma carteira.

```sh
XOTVS_ACAO=emitir XOTVS_SIMBOLO=PRESUNTO XOTVS_CASAS=2 XOTVS_QUANTIDADE=100000 advplc run carteira.prw   # 1000,00; id_token=
XOTVS_ACAO=tokens advplc run carteira.prw                                    # token=<id>:<simbolo>:<casas>:<quantidade>
XOTVS_ACAO=transferir XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=2500 XOTVS_DESTINO=<endereco> advplc run carteira.prw
XOTVS_ACAO=queimar XOTVS_ID_TOKEN=<id> XOTVS_QUANTIDADE=500 advplc run carteira.prw
```

</details>

<details>
<summary><b>Contratos no terminal</b></summary>

A proposta é o mesmo arquivo da carteira do navegador: uma pessoa pode assinar por aqui e outra por lá.

```sh
export XOTVS_ARQUIVO=proposta.txt
# 1. endereço do contrato (aqui, 2 de 3); pague a ele como a qualquer outro
XOTVS_ACAO=condicao XOTVS_CARTEIRA=ana XOTVS_CONDICAO="C1=2=0=0=<A>=<B>=<C>" advplc run carteira.prw
# 2. alguém propõe o pagamento; o arquivo passa de mão em mão
XOTVS_ACAO=propor XOTVS_CARTEIRA=ana XOTVS_CONDICAO="C1=2=..." XOTVS_DESTINO=<endereço> XOTVS_VALOR=<fatias> advplc run carteira.prw
# 3. cada um confere e assina repetindo o código "confere="; a última assinatura envia
XOTVS_ACAO=assinar XOTVS_CARTEIRA=bia advplc run carteira.prw
XOTVS_ACAO=assinar XOTVS_CARTEIRA=bia XOTVS_CONFERE=<código> advplc run carteira.prw
```

- Os endereços vão em ordem crescente.
- `XOTVS_ALTERNATIVA` (padrão 1) escolhe a alternativa e `XOTVS_SEGREDO` revela o segredo; valem na primeira assinatura.
- Segredo: `head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'`; o hash dele: `printf %s "$SEGREDO" | sha256sum`.
- Para tokens, use em `propor` `XOTVS_ID_TOKEN` e `XOTVS_QUANTIDADE` no lugar de `XOTVS_VALOR`. O contrato precisa ter também
  2 fatias de XOTVS.

</details>

## Nó

Quem usou o instalador já tem um nó. Para montar um servidor, copie `no.exemplo.json`, ponha o seu endereço em
`endereco_minerador` e:

```sh
sh instalar.sh meu-no.json          # serviço systemd "xotvs"
# ou, à mão:
TZ=UTC XOTVS_REDE=comunidade XOTVS_CONFIG=meu-no.json advplc run xotvs.prw --db-path meu-no-comunidade.db
```

| Campo | |
|---|---|
| `porta` | porta HTTP |
| `eu` | endereço público do nó (`host:porta` ou `https://host`); vazio = só acompanha a rede |
| `peers` | nós para começar; os outros vêm da troca de vizinhos |
| `endereco_minerador` | quem recebe as recompensas |
| `minerar` | `true` ou `false` |
| `ocultar_privados` | `true` para `/peers` não revelar endereços da rede interna |
| `tokens` | `true` para calcular tokens e responder em `/tokens/...` |
| `indice` | `true` para responder em `/tx/...` e `/historico/...`; o banco cresce cerca de 70% |
| `selo` | `false` para não seguir o selo |

`XOTVS_REDE` escolhe a rede: `comunidade`, a de uso, ou `local`, para laboratório. **Sem ela, o nó roda a rede de teste, já
encerrada.** `XOTVS_CICLO` muda os segundos entre manutenções (padrão 60).

No Linux, o nó do instalador é o serviço de usuário `charcutaria-xotvs`; para rodar sem login, `loginctl enable-linger $USER`. No
macOS, é o LaunchAgent `com.charcutaria.xotvs`.

## API

HTTP com JSON, sem chave. Páginas de outros sites podem ler, mas não enviar.

```sh
curl https://xotvs.itmix.com.br/status
```

| Rota | Responde |
|---|---|
| `GET /status` | altura, hash, dificuldade, taxa do momento, último bloco final e selado, versão |
| `GET /bloco/{altura}`, `GET /blocos?desde=N` | um bloco, ou uma sequência |
| `GET /tx/{id}`, `GET /historico/{endereco}` | transação e extrato (nó com `indice`) |
| `GET /utxos/{endereco}` | moedas não gastas de um endereço |
| `GET /tokens/{id}`, `GET /tokens/saldo/{endereco}` | token e saldos (nó com `tokens`) |
| `GET /supply`, `/supply/circulante`, `/supply/total`, `/supply/maximo` | emissão; os três últimos em texto puro |
| `GET /selo`, `GET /peers`, `GET /torneira` | selo atual, vizinhos, situação da torneira |
| `POST /tx`, `POST /bloco`, `POST /peers`, `POST /torneira` | envio de transação, bloco, vizinho e pedido à torneira |

Formatos, limites e códigos de erro em [PROTOCOLO.md](PROTOCOLO.md#rede-entre-nós).

## Desenvolvimento

<details>
<summary><b>Arquivos</b></summary>

| Arquivo | Papel |
|---|---|
| `nucleo.prw` | regras: formato, hash, prova de esforço, reajuste, emissão, assinatura, contratos, taxa |
| `cadeia.prw` | SQLite: blocos, cadeia ativa, moedas não gastas, fila, reorganização, selo |
| `xotvs.prw` | o nó: rotas, propagação, vizinhos e mineração |
| `tokens_formato.prw`, `tokens.prw` | formato e cálculo dos tokens, fora do consenso |
| `indice.prw` | índice de transações e histórico, fora do consenso |
| `carteira.sh`, `carteira_web.prw`, `carteira.html` | carteira do navegador |
| `carteira.prw`, `carteira_comum.prw` | carteira de terminal e a parte comum às duas |
| `qr.js`, `vendor/` | QR code; bibliotecas de terceiros ([origem e licenças](vendor/LEIA-ME.md)) |
| `explorador.html` | o site, servido pelo nó em `GET /` |
| `instalar.sh`, `no.exemplo.json` | nó como serviço systemd |
| `instalar-xotvs.sh`, `pacotes/` | instaladores |
| `lancamento/` | gênese da rede comunidade e a conferência dela |

Gerar os pacotes: `sh pacotes/empacotar.sh <rede> <saída>`, com o `advplc` de cada alvo em `XOTVS_ADVPLC_LINUX_AMD64`,
`XOTVS_ADVPLC_LINUX_ARM64`, `XOTVS_ADVPLC_DARWIN_AMD64`, `XOTVS_ADVPLC_DARWIN_ARM64` e `XOTVS_ADVPLC_WINDOWS_AMD64` (este
precisa do `makensis`).

</details>

<details>
<summary><b>Testes</b></summary>

Precisam de `curl` e `python3`; alguns, também do que está indicado na linha.

```sh
sh testes/rodar.sh               # unidade: regras, reajuste, cadeia, reorganização, divisão de envio, QR (com node)
# segurança
sh testes/cenario_selo.sh        # atacante com mais mineração contra pagamento selado; chave do selo vazada e trocada
sh testes/cenario_diferencial.sh # o nó e um validador em Python dão o mesmo veredito a milhares de blocos sorteados
sh testes/cenario_exposicao.sh   # site aberto no navegador contra o nó, 64 vizinhos lentos (Playwright)
sh testes/cenario_tela.sh        # carteira no navegador: contratos entre duas pessoas; propostas e sites hostis (Playwright)
sh testes/cenario_checkpoint.sh  # ponto de controle: cadeia rival mais pesada recusada
sh testes/cenario_ativacao.sh    # nó que não atualizou se separa na ativação e volta ao atualizar (precisa de XOTVS_ANTIGO)
sh testes/cenario_fronteira.sh   # troca de ramo em volta do bloco de ativação, em 60 ordens de chegada
# falhas e carga
unshare -Urm sh testes/cenario_queda.sh  # processo morto e disco cheio no meio da gravação
sh testes/cenario_estresse.sh    # carga de transações, gasto duplo, nó morto à força
sh testes/cenario_separacao.sh   # rede partida e religada; erro interno encerra o nó
sh testes/cenario_rede_lenta.sh  # 12 nós com atraso e perda, um deles morto à força (precisa de unshare e tc)
# rede e nó
sh testes/cenario_no_unico.sh    # nó sozinho, lixo na rede, limites, reinício
sh testes/cenario_peers.sh       # anúncio, troca de vizinhos, nó sem endereço, rede errada
sh testes/cenario_tres_nos.sh    # rede, partição, convergência, vizinho morto (~3 min)
sh testes/cenario_torneira.sh    # torneira: limites por endereço, conexão e dia
# carteira e funções
sh testes/cenario_cruzado.sh     # quatro carteiras usam tudo umas com as outras, com saldos exatos
sh testes/cenario_carteira.sh    # carteira de terminal e seus erros
sh testes/cenario_carteira_web.sh  # carteira no navegador: sessão, origem, enviar, criar
sh testes/cenario_muitas_moedas.sh  # valor alto dividido em várias transferências, depois de confirmar
sh testes/cenario_condicao.sh    # contratos, inclusive com tokens
sh testes/cenario_tokens.sh      # tokens: emitir, transferir, queimar, nó sem tokens
sh testes/cenario_servicos.sh    # transação, histórico, vários destinos, documentos
# instaladores
sh testes/cenario_instalador.sh  # pacote Linux: instala, atualiza, desinstala
sh testes/cenario_deb.sh         # .deb num container Debian 12 (pulado sem docker)
sh testes/cenario_script.sh      # instalador de um comando e ramo macOS simulado
```

Resultados: [teste cruzado](docs/TESTE-CRUZADO.md) e [estresse](docs/ESTRESSE.md).

</details>

**Mais documentos:** [guia de mineração, carteira e nó](docs/PAPER_XOTVS.md) ([PDF](docs/PAPER_XOTVS.pdf)) ·
[roteiro para quem quiser revisar o código](docs/REVISAO-EXTERNA.md)

**O nome** vem do latim *otus*, a coruja-de-orelhas. A nossa é feita de salame: rede de barbante no peito, as pontas amarradas
da tripa como orelhas e fatias como olhos.

**Licença:** [AGPL-3.0](LICENSE)
