# Servidor

O plano é rodar numa máquina **Windows**, sem Docker. Em Linux, use o Docker (seção no fim).

## Windows

A máquina precisa ficar sempre ligada, com IP fixo ou DDNS, e sem suspender.

1. Instale o Node.js 24: `winget install OpenJS.NodeJS.LTS`.
2. Num PowerShell como administrador, rode `.\instalar-servidor-windows.ps1`. Na primeira vez ele cria `C:\HiperionServidor\.env` e para.
3. Preencha o `.env` e rode de novo. Com domínio, use `-Dominio painel.hiperion.com.br` para ativar o HTTPS. Sem domínio, o painel fica só na própria máquina, na porta 8080.
4. Copie a chave pública mostrada no fim para `$ChaveServidor` no `kit/config.ps1`.
5. No roteador, redirecione para essa máquina as portas da tabela abaixo. Com domínio, inclua 80 e 443/TCP.

Hbbs, hbbr, painel e Caddy sobem como tarefas agendadas com o Windows, mesmo sem ninguém logado. Para conferir, abra o Agendador de Tarefas e procure por "Hiperion".

## Teste na Vercel

A pasta `monitor` também sobe na Vercel, para testar a tela. Rode lá `vercel deploy --prod`, com `MONITOR_SEGREDO`, `PAINEL_SENHA`, `DEMO=1` e `DEMO_SENHA_FUNCIONARIO` nas variáveis do projeto. Essa última cria o usuário de teste `funcionario`, ligado ao PC-01.

A Vercel não tem disco. Sem banco externo, o banco fica em `/tmp` e some quando a função reinicia; use só para demonstração, com `DEMO=1`.

Para usar de verdade na Vercel, coloque o banco no **Turso**:

1. Crie um banco em [turso.tech](https://turso.tech) (região mais perto do Brasil) e gere um token para ele.
2. Nas variáveis do projeto na Vercel, coloque `TURSO_URL` (ex.: `libsql://hiperion-painel-org.turso.io`) e `TURSO_TOKEN`. Tire o `DEMO=1`.
3. Publique de novo. Usuários, sinais, justificativas e fotos passam a ficar guardados.

**Login no app:** o RemoteWork pede o usuário e a senha do painel antes de usar o acesso remoto (o Suporte não pede). O endereço do painel vai no app pelo `$MonitorUrl` do `kit/config.ps1`, gravado pelo `aplicar-marca.ps1` em `flutter/lib/hiperion/config.dart`. O PC do escritório continua recebendo conexões sem ninguém logado no app. Se o painel sair do ar, quem entrou nas últimas 12 horas continua usando.

## Portas que precisam estar abertas para a internet

| Porta | Protocolo | Para quê |
|---|---|---|
| 21115 | TCP | teste de NAT |
| 21116 | TCP **e** UDP | ID e hole punching |
| 21117 | TCP | relay |

> As portas 21118/21119 só servem para o cliente web, não precisa abrir.

- **VPS:** libere no firewall do provedor **e** no firewall da máquina.
- **Servidor da empresa:** faça o redirecionamento dessas portas no roteador e use IP fixo ou DDNS.

## Linux com Docker

```bash
sudo ufw allow 21115:21117/tcp
sudo ufw allow 21116/udp
mkdir -p ~/hiperion-remoto && cd ~/hiperion-remoto
# copie o docker-compose.yml para esta pasta
docker compose up -d
cat data/id_ed25519.pub
```

A última linha mostra a **chave pública**. Copie para `$ChaveServidor` no `kit/config.ps1`.

## Painel de atividade

Ele sobe junto, pelo mesmo `docker-compose.yml`: o serviço `monitor` (Node.js + SQLite) fica atrás do `caddy`, que cuida do HTTPS.

1. Aponte um subdomínio (ex.: `painel.hiperion.com.br`) para o IP do servidor.
2. Libere também as portas **80 e 443/TCP** (o Caddy usa para emitir o certificado).
3. Crie o `.env`:
   ```bash
   cp .env.exemplo .env
   openssl rand -hex 32   # use em MONITOR_SEGREDO
   nano .env              # preencha segredo, senha do painel, domínio e IP do escritório
   docker compose up -d --build
   ```
4. No `kit/config.ps1`, preencha `$MonitorUrl = 'https://painel.hiperion.com.br'`. Coloque `$MonitorSegredo` com o mesmo segredo no `kit/config.local.ps1`, que fica fora do Git. O `instalar-pc-empresa.ps1` passa a instalar o agente.
5. Abra `https://painel.hiperion.com.br` e entre com o usuário e a senha do `.env`.

**Quem acessa o painel:** o usuário e a senha do `.env` criam o primeiro administrador, só na primeira subida. Depois de entrar, troque a senha e crie um usuário para cada pessoa em **Usuários**. Vincule cada funcionário ao PC dele na mesma tela. O login dura 12 horas, e cinco senhas erradas bloqueiam aquele usuário naquele IP por 15 minutos.

| Perfil | O que faz |
|---|---|
| **Admin** | Tudo: usuários, atualizações e ativar o coletor nos PCs |
| **Administração** | Vê a equipe, aprova justificativas e vê o relatório. Na lista de usuários, só consulta |
| **Funcionário** | Vê só o próprio dia |

Tudo isso também está **dentro do app**, sem abrir o navegador.

**Atividade online:** o funcionário marca quando começa e quando termina. Se esquecer aberta, ela fecha sozinha depois de 12 horas. É só acompanhamento: o ponto oficial continua no Flash.

**Almoço e justificativas:** o funcionário marca a saída e a volta do almoço com um clique. Esse tempo não conta como ativo nem como ausente, e um almoço esquecido aberto fecha sozinho depois de 4 horas. Ele também pode justificar uma ausência de até 7 dias atrás, com motivo e foto ou print opcional, e o administrador aprova ou recusa. O painel mostra o tempo justificado sem alterar o tempo ausente medido. Isso não substitui o controle de ponto oficial da empresa.

**Relatório mensal:** para Admin e Administração, **Relatório mensal** abre os totais do mês por funcionário: dias com acesso remoto, tempo ativo, ausente, justificado, no escritório e de almoço, e as justificativas. Dá para baixar a planilha, que abre direto no Excel. No navegador, também dá para imprimir e salvar em PDF.

**Fotos:** o administrador clica no círculo do cartão para colocar ou trocar a foto do funcionário. Sem foto, aparecem as iniciais. A foto vai para 256×256, fica só no banco do painel e só quem tem login vê.

![Exemplo do painel](../docs/hiperion/hoje-escuro.webp)

**Como o agente funciona:** é uma tarefa agendada que inicia no logon, na sessão do usuário do PC da empresa. Na h6, o Admin ativa em **Monitorar este PC**, no menu da conta; também dá para instalar pelo [kit](../kit/LEIAME.md#coletor-de-atividade). Sem ele, o PC aparece como **Sem coleta**. A cada minuto ele envia o nome do PC, se há acesso remoto aberto e há quantos segundos foi o último uso de teclado ou mouse. Mais nada.

| Status | Quando |
|---|---|
| Ativo | acesso remoto aberto e teclado/mouse usado nos últimos `MINUTOS_AUSENTE` |
| Ausente | acesso remoto aberto, sem uso há mais que isso |
| No escritório | sem acesso remoto, mas alguém usando o PC no local |
| Desconectado | PC ligado e logado, ninguém usando |
| Sem sinal | nenhum sinal há 3 min: PC desligado, sem internet ou ninguém logado |

**Proteções contra fraude:**
- Cada PC tem um token próprio (HMAC do nome do PC com o segredo), então um funcionário não consegue se passar por outro.
- Com `IPS_PERMITIDOS` = IP do escritório, o painel só aceita sinais vindos da rede da empresa. Um script rodando em casa não consegue fingir estar ativo.
- Limite: alguém com conhecimento técnico, conectado ao próprio PC da empresa, pode rodar algo que simule uso. Nenhuma ferramenta desse tipo impede isso 100%.

**LGPD:** antes de ligar o monitoramento, avise os funcionários por escrito: o que é coletado (status, tempos e foto, se usar), para quê e quem vê o painel. Há um modelo pronto em [`TERMO-LGPD.md`](TERMO-LGPD.md), para preencher e passar pelo jurídico.

**Precisa validar no piloto:** o agente detecta o acesso remoto pelo processo `HiperionRemoteWork.exe --cm`, que o app abre quando alguém conecta. Pelo código do RustDesk, ele fecha quando a sessão termina, mas isso precisa ser confirmado com o app compilado.

## Atualização dos apps

O app nunca consulta o RustDesk. Quem decide a versão é o **Admin**, em **Atualizações**, no app ou no painel:

1. Rode o workflow **Hiperion RemoteWork - Windows** ou **Hiperion RemoteWork - Linux**. O instalador novo aparece na lista **Versões no GitHub**, na seção do sistema dele.
2. Clique em **Liberar para os PCs** (no Linux, **Liberar**). Cada sistema tem liberação própria: liberar um não mexe no outro. No app, a seção do Linux aparece a partir da h7; antes disso, use o painel pelo navegador.
3. Quem está na h6 ou mais nova, no Windows, vê **Versão nova disponível** no app e atualiza com um clique. Os PCs com o coletor também atualizam sozinhos, ao ligar e às 3h. O arquivo só é instalado se o SHA-256 bater, e nunca com alguém conectado ao PC.
4. A tabela **PCs** mostra o resultado de cada um: atualizado, versão anterior ou falhou.

**Configurar (uma vez):**

1. No GitHub, crie um token em *Settings → Developer settings → Fine-grained tokens*:
   - **Repository access:** só `hiperion-remotework`;
   - **Permissions:** *Contents* = Read-only e *Variables* = Read and write.
2. No painel (variáveis da Vercel ou `.env` no servidor), coloque o token em `ATUALIZACAO_GITHUB_TOKEN` e publique de novo.
3. Nos PCs com h5 ou anterior, instale a versão nova à mão uma vez. Da h6 em diante o atualizador vem no instalador (veja [`../kit/LEIAME.md`](../kit/LEIAME.md#atualização)).

Como funciona por dentro:

- O token do GitHub fica só no painel. O PC recebe um link de download que vale poucos minutos.
- A versão liberada fica guardada numa variável do repositório, e não no banco, porque o banco da Vercel some quando a função reinicia: `HIPERION_LIBERADA` para o Windows e `HIPERION_LIBERADA_LINUX` para o Linux.
- Cada sistema tem o seu release: a tag `hiperion` com os `.exe` e a tag `hiperion-linux` com os `.deb`. O PC diz o sistema dele em `?sistema=linux`; sem isso, o painel responde a versão do Windows. Builds de teste do Linux (`hteste-...`) não aparecem na lista.
- Saber qual versão está liberada é público. O link do arquivo exige o login de quem clicou ou o token do coletor daquele PC. Por isso o PC de casa, sem coletor, só atualiza pelo clique.
- O atualizador antigo, do kit, usa um token próprio por PC, diferente do token do coletor.

**Limites:**

- **Suba o número `h` a cada build.** Compilar de novo com o mesmo número troca o arquivo, e é preciso liberar outra vez. O app só instala versão de número maior: não dá para voltar para uma anterior por aqui.
- **No Linux, por enquanto, a instalação é manual.** Liberar o `.deb` só marca a versão que deve ser usada: baixe-o e instale à mão em cada PC.
- **Sessões que partem do PC:** o atualizador só sabe quando alguém está conectado **ao** PC. No PC de casa, um acesso aberto dali para a empresa às 3h seria fechado pela atualização.
- **Comece por um PC.** A troca de versão foi testada num Windows real, com usuário comum e sem ninguém logado. Falta confirmar num PC da empresa.

## Cuidados

- **Faça backup de `data/id_ed25519` e `data/id_ed25519.pub`.** Se perder esses arquivos, todos os apps precisam ser recompilados com a chave nova.
- As versões recentes do hbbs já exigem a chave: cliente sem ela não usa o servidor.
- Atualizar: `docker compose pull && docker compose up -d`.
