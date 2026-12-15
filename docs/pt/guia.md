# Guia do Observatório de Pontualidade Aérea · Desktop

O programa mostra as mesmas telas da aplicação APEX (Painel, Companhias, Aeroportos e Horários), lendo
direto o banco Oracle do **aviation-otp-observatory**. Este guia vai do zero até a primeira tela com
dados.

## 1. O banco do observatório, com dados

O programa só lê: quem carrega os dados é o observatório. Na pasta do `aviation-otp-observatory`:

```bash
python tasks.py up        # sobe o Oracle (contêiner otp-oracle, porta 1521)
python tasks.py status    # confere se há meses carregados
```

Se o `status` não mostrar nenhum mês, carregue pelo menos um (veja o README do observatório). A senha
que o programa vai pedir é a do usuário **OTP**: `OTP_PASSWORD` no `.env` do observatório.

## 2. Oracle Instant Client

O programa conversa com o Oracle pela biblioteca oficial da Oracle, o **Instant Client**. Basta o
pacote **Basic Light** (ou o Basic), na página de downloads do Instant Client no site da Oracle
(oracle.com › Database › Instant Client), na versão para o seu sistema.

**Windows**

1. Baixe o *Instant Client Basic Light* para **Windows x64** (arquivo `.zip`).
2. Descompacte numa pasta fixa, por exemplo `C:\oracle\instantclient_23_x`.
3. Se o programa disser que não encontrou a biblioteca mesmo com a pasta certa, instale o
   *Microsoft Visual C++ Redistributable* (x64), de que o Instant Client depende.

**Linux (Debian, Ubuntu, Fedora)**

1. Baixe o *Instant Client Basic Light* para **Linux x86-64** (arquivo `.zip`).
2. Descompacte, por exemplo em `~/oracle/instantclient_23_x`.
3. Instale a biblioteca `libaio`, de que ele depende:
   - Debian 13 / Ubuntu 24.04: `sudo apt install libaio1t64`
   - versões anteriores: `sudo apt install libaio1`
   - Fedora: `sudo dnf install libaio`

Na tela de conexão, informe essa pasta em **Pasta do Instant Client**. Deixe vazio só se o Instant
Client estiver no caminho de bibliotecas do sistema (`PATH` no Windows, `LD_LIBRARY_PATH` ou
`ldconfig` no Linux).

## 3. Baixar e abrir o programa

Na [página de lançamentos](https://github.com/Jano-Projects/aviation-otp-desktop/releases/latest):

| Sistema | Arquivo | Como abrir |
|---|---|---|
| Windows | `otpdesktop-…-windows-x64.zip` | descompacte e abra `otpdesktop.exe` |
| Linux | `otpdesktop-…-linux-x86_64.tar.gz` | `tar -xzf otpdesktop-…tar.gz` e `./otpdesktop/otpdesktop` |

O programa não é assinado digitalmente: no Windows, o SmartScreen pode pedir *Mais informações ›
Executar assim mesmo* na primeira vez.

## 4. Primeira conexão

A janela **Conectar ao banco do observatório** já vem preenchida para o observatório rodando no
mesmo computador:

| Campo | Valor padrão | Observação |
|---|---|---|
| Servidor | `localhost` | o nome ou IP da máquina do banco, se for outra |
| Porta | `1521` | `ORACLE_PORT` no `.env` do observatório |
| Serviço | `FREEPDB1` | o banco plugável do Oracle Free |
| Usuário | `OTP` | o dono do esquema estrela |
| Senha | — | `OTP_PASSWORD` no `.env` do observatório |
| Pasta do Instant Client | vazio | a pasta do passo 2 |

Marque **Lembrar a senha neste computador** para não digitá-la a cada vez. A senha fica no arquivo
`connection.ini` da sua pasta de configurações, sem criptografia: não marque em computadores
compartilhados. Para mudar a conexão depois, use o botão **Conexão...** no alto da janela.

Mensagens comuns:

| Mensagem | O que fazer |
|---|---|
| *Não encontrei o cliente do Oracle* | confira a pasta do Instant Client e as dependências do passo 2 |
| *ORA-12541* ou *ORA-12514* | o banco não está no ar ou o serviço está errado: `python tasks.py up` e `FREEPDB1` |
| *ORA-01017* | usuário ou senha errados |
| *O esquema estrela está vazio* (na barra de baixo) | carregue dados no observatório |

## 5. Usando

- **Filtros** (no alto): mês inicial, mês final e tipo de linha (doméstico, internacional, cargueiro,
  outros). Ao mudar um filtro, todas as abas são refeitas, como na página global do APEX.
- **Painel**: os quatro indicadores, a pontualidade por mês e os voos realizados e cancelados por mês.
- **Companhias**: as 15 com mais voos no gráfico e todas na tabela. Clique num título para ordenar;
  **Exportar CSV...** grava a tabela (separada por ponto e vírgula, abre direto no Excel ou no LibreOffice).
- **Aeroportos**: cada aeroporto de origem no seu lugar (longitude × latitude), na cor da pontualidade:
  verde a partir de 85%, amarelo de 70% a 85%, vermelho abaixo de 70%. Passe o mouse num ponto para
  ver o nome. Os aeroportos de fora do Brasil ficam só na tabela.
- **Horários**: pontualidade por hora da partida prevista e por dia da semana.

*No horário* é chegar até 15 minutos depois do previsto, entre os voos realizados com horário previsto
e real de chegada (os "voos medidos"). Como no APEX, as percentagens são calculadas somando primeiro e
dividindo depois, então valem para qualquer período escolhido.

## 6. Compilar a partir do código

```bash
sudo apt install lazarus fpc libgtk2.0-dev              # Debian/Ubuntu (no Windows: instale o Lazarus)
git clone https://github.com/Jano-Projects/aviation-otp-desktop.git
cd aviation-otp-desktop
lazbuild otpdesktop.lpi                                  # gera bin/otpdesktop
./bin/otpdesktop --sem-conexao                           # abre a janela sem banco
```

No Lazarus (IDE): *Projeto › Abrir projeto* › `otpdesktop.lpi` e **F9**. O código está em `src/`:
`otpdata.pas` (conexão e consultas), `otpconfig.pas` (tela de conexão) e `mainform.pas` (a janela).
Todas as janelas são montadas em código, sem arquivos `.lfm`.
