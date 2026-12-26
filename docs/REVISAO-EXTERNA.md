# Roteiro da revisão externa da XOTVS

## O que está em jogo

No bloco **56 000** (previsto para 19 a 23 de janeiro de 2027) a rede comunidade-1 passa a cobrar taxa e a aceitar
contratos. Depois do primeiro pagamento desse tipo, voltar atrás fica muito difícil. A revisão precisa responder a uma
pergunta: **é seguro deixar essa ativação acontecer?**

Quem revisa não pode ter escrito o código nem os testes. Já houve uma primeira revisão, em 26 de dezembro. Ela rendeu correções,
que estão na versão 2.3.3, mas foi feita por ferramenta automática, sem ninguém de fora respondendo por ela.
**O que falta é uma pessoa de fora, que chegue às próprias conclusões.**

## O que revisar

Código em <https://github.com/charcutaria-xotvs/xotvs>, versão 2.3.3, etiqueta `v2.3.3-comunidade` (commit `77d53cf`). Compilador e máquina virtual: X-Polio 6.8.1.
A especificação é a do ramo `main`, que explica também como a assinatura é montada.

| Ordem | Parte | Onde | Tamanho |
|---|---|---|---|
| 1 | Regras de validação, taxa e contratos | `nucleo.prw` | 869 linhas |
| 1 | Cadeia, troca de ramo, selo, fila | `cadeia.prw` | 633 linhas |
| 1 | Especificação | `PROTOCOLO.md` | |
| 2 | Assinatura, chaves, números e SQL do X-Polio usados acima | repositório do X-Polio | só o que é chamado |
| 3 | Nó: rede, limites, torneira | `xotvs.prw` | 1 143 linhas |
| 3 | Carteiras | `carteira*.prw`, `carteira.html` | 2 220 linhas |
| 4 | Tokens e índice (não decidem se um bloco vale) | `tokens*.prw`, `indice.prw` | 532 linhas |
| 4 | Instaladores e atualização | `pacotes/`, `instalar-xotvs.sh` | |
| 4 | Plano para emergências | `docs/INCIDENTES.md` | |

A linguagem é AdvPL, da família do Clipper. Quem lê C ou Python acompanha com ajuda do `PROTOCOLO.md`.
**Se o tempo for curto, as ordens 1 e 2 são o mínimo.**

## Perguntas a responder

Cada uma pede "sim", "não" ou "não consegui verificar", com a prova.

### Moeda e taxa
- **1.** Existe alguma transação ou bloco que crie, destrua ou duplique moeda?
- **2.** Os valores são guardados em número de ponto flutuante. Alguma soma perde precisão ou passa do limite exato?
- **3.** A recompensa e a emissão máxima seguem a especificação em todas as reduções pela metade?
- **4.** A regra muda de forma idêntica em todos os nós no bloco 56 000, inclusive se a cadeia trocar de ramo em volta dele?
- **5.** O teto de 1 XOTVS por transação protege a carteira de um nó mentiroso?

### Contratos
- **6.** É possível gastar sem cumprir a regra: menos assinaturas, a mesma chave contada duas vezes, antes do bloco, sem o segredo?
- **7.** O mesmo contrato pode ser lido de duas formas por nós diferentes? E a prova, pode ser alterada sem invalidar a transação?
- **8.** A assinatura cobre tudo o que importa: entradas, destinos, valores e a rede?
- **9.** O segredo de uma troca pode ser copiado da fila por outra pessoa e usado contra quem o revelou?
- **10.** Há uma condição aceita na criação que depois ninguém consiga gastar?

### Consenso e selo
- **11.** Dois nós corretos podem discordar sobre o mesmo bloco, em qualquer ordem de chegada?
- **12.** A troca de ramo desfaz e refaz saldos com exatidão, inclusive se o nó cair no meio?
- **13.** O que quem tem mais da metade da mineração ainda consegue fazer, com e sem o selo?
- **14.** O que acontece se a chave do selo vazar, sumir ou assinar dois ramos? O plano para isso é aceitável?
- **15.** O horário dos blocos permite manipular a dificuldade?

### Criptografia
- **16.** A assinatura exige mesmo as duas partes, ML-DSA-65 e Ed25519? Uma delas sozinha é aceita em algum caminho?
- **17.** A biblioteca usada é reconhecida, está atualizada e passa nos vetores oficiais do NIST?
- **18.** A chave é gerada com sorteio seguro e cifrada de forma adequada em disco?

### Nó e carteira
- **19.** Um pedido pela internet consegue derrubar, travar ou encher o disco do nó?
- **20.** Uma página aberta no mesmo computador consegue usar a carteira local?
- **21.** A tela mostra exatamente o que será assinado, mesmo com uma proposta feita por alguém mal-intencionado?
- **22.** Quem controlar o GitHub ou a rede consegue entregar um instalador falso, inclusive a quem segue a conferência do README?

### Correções da 2.3.3
São as partes mais novas, e por isso as menos provadas.

- **23.** Depois de trocada a chave do selo (`XoBancoInicia`, em `cadeia.prw`), sobra algum caminho para a chave antiga mandar no nó?
- **24.** Esse mesmo trecho, que descarta o selo gravado, pode ser provocado de fora para fazer um nó perder a proteção?
- **25.** Um selo válido faz o nó desfazer blocos que ele já considerava finais. Isso pode ser usado contra ele?
- **26.** O campo `ALTURA_CB` é aceito com qualquer número em transação comum. Há algum efeito que o `PROTOCOLO.md` não prevê?

## Como trabalhar

A ordem importa: ler primeiro o que já foi testado leva a repetir os mesmos caminhos.

1. Ler o `PROTOCOLO.md` e anotar o que estiver ambíguo **antes** de abrir o código.
2. Escrever, só pela especificação, um validador próprio em outra linguagem. **É a etapa mais valiosa.** Não abrir antes
   `testes/revisao_cadeia.py`, que já é um validador em Python: o novo precisa nascer sem ele.
3. Passar pelo validador a cadeia real e blocos com taxa e contratos. Toda diferença entre ele e o nó é um achado.
4. Ler `nucleo.prw` e `cadeia.prw` linha a linha com as perguntas acima.
5. Gerar transações, contratos e blocos malformados ao acaso contra o validador e o nó. Para saber se o gerador enxerga, estragar
   de propósito algumas regras do nó, uma por vez: ele tem de denunciar todas.
6. Montar três nós ou mais, separá-los e juntá-los em volta do bloco de ativação.
7. Só então ler o anexo e os testes existentes (`testes/`), e dizer o que eles deixam de fora.

A cadeia real sai do nó público, em partes; `desde` é o primeiro bloco pedido:

```sh
curl 'https://xotvs.itmix.com.br/blocos?desde=0'
```

Rede separada, com a ativação adiantada para o bloco 3 (cerca de 7 minutos; precisa do `advplc` no `PATH`):

```sh
sh testes/cenario_cruzado.sh
```

**Limites:** nada de ataque ou carga na comunidade-1; nela, só leitura e pagamentos comuns. Falha encontrada vai primeiro
à charcutaria, em particular, e só é publicada depois de corrigida. O canal é o relato privado do GitHub (pede uma conta):
<https://github.com/charcutaria-xotvs/xotvs/security/advisories/new>.

## O que entregar

- **Aviso imediato** de qualquer falha que crie moeda, roube moeda ou divida a rede, sem esperar o relatório.
- **Relatório** com cada falha: gravidade, onde está, como repetir, efeito e correção sugerida.
- **Respostas** às 26 perguntas, incluindo as que não foi possível verificar.
- **O validador e os testes** que escreveu, para ficarem no projeto.
- **Conclusão** em uma destas formas: *pode ativar*, *pode ativar depois destas correções* ou *adiar*.
- **Nova conferência** das correções feitas.

| Gravidade | Significa | O que acontece |
|---|---|---|
| Crítica | cria ou rouba moeda, ou divide a rede | a ativação é adiada |
| Alta | trava a rede ou prende moedas de alguém | corrige antes do bloco 56 000 |
| Média | atrapalha um nó ou um usuário | corrige na versão seguinte |
| Baixa | melhoria | entra na lista |

## Quem procurar

- Uma pessoa com experiência em **redes do tipo Bitcoin** (saídas não gastas, consenso, troca de ramo).
- Uma pessoa de **criptografia aplicada** para as perguntas 6 a 10 e 16 a 18. Pode ser a mesma.
- Pode usar ferramentas automáticas, desde que confira e assine embaixo de cada resposta.
- Peça um relatório público anterior e pergunte se já revisou validação de blocos, e não só contratos do Ethereum: são
  trabalhos diferentes.

Estimativa, a confirmar com quem for contratado: 5 a 8 dias de trabalho para as ordens 1 e 2, e 10 a 15 para tudo.

## Prazos

| Até | O quê |
|---|---|
| 2 de janeiro | revisão combinada e iniciada, pelas ordens 1 e 2 |
| 10 de janeiro | falhas críticas e altas comunicadas; **decisão de ativar ou adiar** |
| 15 de janeiro | correções publicadas e todos os nós atualizados |
| 19 a 23 de janeiro | bloco 56 000 |

Adiar exige uma versão nova instalada em **todos** os nós antes do bloco 56 000. Por isso a decisão não pode passar do dia 10.

## Mensagem para convidar

> Procuro alguém para revisar, de forma independente, uma criptomoeda pequena do tipo Bitcoin (saídas não gastas, prova de esforço,
> assinatura ML-DSA-65 com Ed25519), de código aberto. São cerca de 1 500 linhas de regras de validação e uma especificação. O
> trabalho principal é escrever um validador só pela especificação e comparar com o nó. A decisão que depende disso é no dia 10 de
> janeiro. Você já revisou validação de blocos? Pode mandar um relatório público anterior, a sua disponibilidade e o preço?

## Anexo: o que já foi verificado

**Quem revisa só deve ler esta parte na etapa 7.** Tudo aqui foi feito por quem escreveu o programa ou com a ajuda dele.

| Assunto | Perguntas | O que há | O que não prova |
|---|---|---|---|
| Nó contra validador em Python | 1, 7, 11 | 4 500 blocos sorteados, mesmo resultado; 11 regras estragadas de propósito, todas denunciadas | o validador não foi escrito só pela especificação |
| Ativação e troca de ramo | 4, 12 | seis trocas em volta da ativação, 60 ordens de chegada | redes grandes e lentas |
| Queda e disco cheio | 12 | 15 mortes e 5 discos cheios no meio da gravação, banco inteiro | falha do próprio disco |
| Selo e troca da chave | 14, 23 | ensaio de chave roubada e trocada | muitos nós sem atualizar ao mesmo tempo |
| Biblioteca de assinatura | 17 | vetores do NIST passam; sem aviso público em 26/12/2026 | o uso que o X-Polio faz dela |
| Carteira no navegador | 20, 21 | propostas adulteradas, assinatura forjada, outro site | extensões do navegador e máquina infectada |
| Instaladores | 22 | assinatura obrigatória; programa recompilado igual ao publicado | primeiro contato pelo comando de uma linha |

**Limites já conhecidos, que não precisam ser descobertos de novo:** o selo depende de uma chave só; quase toda a mineração é da
charcutaria; o instalador do Windows não tem certificado comercial; quem tem a maioria da mineração pode deixar transações de fora.
O que interessa é saber se eles são piores do que parecem.
