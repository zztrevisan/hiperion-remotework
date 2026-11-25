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

## Checklist da máquina do escritório

O servidor do RemoteWork é uma máquina no escritório. Antes de gravar o endereço dela no app, confira:

- [ ] **IP fixo ou DDNS.** Peça IP fixo ao provedor ou configure um DDNS (no roteador ou com um programa na máquina). Sem isso, o endereço muda e os apps perdem o servidor.
- [ ] **Portas no roteador.** Redirecione 21115/TCP, 21116/TCP **e** UDP e 21117/TCP para o IP interno da máquina (veja a tabela abaixo). Dê a ela um IP fixo na rede interna, para o redirecionamento não apontar para outro PC.
- [ ] **Não suspende.** Em *Configurações → Sistema → Energia*, deixe suspensão e hibernação em "Nunca". Máquina dormindo é servidor fora do ar.
- [ ] **Chave pública.** O instalador mostra a chave no fim. Ela também fica em `C:\HiperionServidor\id_ed25519.pub` (uma linha terminando em `=`). Faça backup desse arquivo e do `id_ed25519`.

Com tudo isso pronto, grave o servidor no app:

1. No `kit/config.ps1`, preencha `$ServidorHost` com o IP fixo ou o domínio do DDNS (só o host, sem `http://`) e `$ChaveServidor` com a chave.
2. No `libs/hbb_common/src/config.rs`, troque as mesmas duas informações:
   ```rust
   pub const RENDEZVOUS_SERVERS: &[&str] = &["remoto.hiperion.com.br"];
   pub const RS_PUB_KEY: &str = "<conteúdo do id_ed25519.pub>";
   ```
   É o que o `kit/marca/aplicar-marca.ps1` faz a partir do `config.ps1`. Os dois arquivos precisam ter os mesmos valores.
3. Faça commit dos dois arquivos e rode o workflow **Hiperion RemoteWork - Windows** para gerar o instalador novo.

O **Hiperion Suporte** não muda: ele continua no servidor público do RustDesk, mesmo com o `config.rs` apontando para o escritório (veja [`../kit/marca/SUPORTE.md`](../kit/marca/SUPORTE.md#servidor)).

## Teste na Vercel

A pasta `monitor` também sobe na Vercel, para testar a tela. Rode lá `vercel deploy --prod`, com `MONITOR_SEGREDO`, `PAINEL_SENHA`, `DEMO=1` e `DEMO_SENHA_FUNCIONARIO` nas variáveis do projeto. Essa última cria o usuário de teste `funcionario`, ligado ao PC-01.

A Vercel não tem disco: o banco fica em `/tmp` e some quando a função reinicia. Por isso, usuários e fotos não ficam guardados, e o `DEMO=1` mostra PCs de exemplo. Não serve para produção nem para receber os agentes.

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

**Quem acessa o painel:** o usuário e a senha do `.env` criam o primeiro administrador, só na primeira subida. Depois de entrar, troque a senha e crie um usuário para cada pessoa em **Usuários**. Há dois perfis: o **administrador** vê todos, gerencia usuários e aprova justificativas, e o **funcionário** vê só o próprio dia. Vincule cada funcionário ao PC dele em **Usuários**. O login dura 12 horas, e cinco senhas erradas bloqueiam aquele usuário naquele IP por 15 minutos.

**Almoço e justificativas:** o funcionário marca a saída e a volta do almoço com um clique. Esse tempo não conta como ativo nem como ausente, e um almoço esquecido aberto fecha sozinho depois de 4 horas. Ele também pode justificar uma ausência de até 7 dias atrás, com motivo e foto ou print opcional, e o administrador aprova ou recusa. O painel mostra o tempo justificado sem alterar o tempo ausente medido. Isso não substitui o controle de ponto oficial da empresa.

**Relatório mensal:** no menu do administrador, **Relatório mensal** abre os totais do mês por funcionário: dias com acesso remoto, tempo ativo, ausente, justificado, no escritório e de almoço, e as justificativas. Dá para baixar a planilha, que abre direto no Excel, ou imprimir e salvar em PDF.

**Fotos:** o administrador clica no círculo do cartão para colocar ou trocar a foto do funcionário. Sem foto, aparecem as iniciais. A foto vai para 256×256, fica só no banco do painel e só quem tem login vê.

![Exemplo do painel](monitor/exemplo-painel.png)

**Como o agente funciona:** é uma tarefa agendada que inicia no logon, na sessão do usuário do PC da empresa. A cada minuto ele envia o nome do PC, se há acesso remoto aberto e há quantos segundos foi o último uso de teclado ou mouse. Mais nada.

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

**LGPD:** antes de ligar o monitoramento, avise os funcionários por escrito: o que é coletado (status, tempos e foto, se usar), para quê e quem vê o painel.

**Precisa validar no piloto:** o agente detecta o acesso remoto pelo processo `HiperionRemoteWork.exe --cm`, que o app abre quando alguém conecta. Pelo código do RustDesk, ele fecha quando a sessão termina, mas isso precisa ser confirmado com o app compilado.

## Atualização dos apps

O RemoteWork não procura atualização sozinho: o app não consulta o RustDesk e nada aparece para o usuário. Quem decide é o administrador, no painel, em **menu → Atualizações**:

1. Rode o workflow **Hiperion RemoteWork - Windows**. O instalador novo aparece na lista **Versões no GitHub**.
2. Clique em **Liberar para os PCs**.
3. Cada PC confere ao ligar e todo dia às 3h. Se a versão liberada for outra, ele baixa, confere tamanho e SHA-256 e instala em silêncio. Se alguém estiver conectado ao PC naquela hora, fica para a próxima conferência.
4. A tabela **PCs** mostra o resultado de cada um: atualizado, versão anterior ou falhou.

**Configurar (uma vez):**

1. No GitHub, crie um token em *Settings → Developer settings → Fine-grained tokens*:
   - **Repository access:** só `hiperion-remotework`;
   - **Permissions:** *Contents* = Read-only e *Variables* = Read and write.
2. No painel (variáveis da Vercel ou `.env` no servidor), coloque o token em `ATUALIZACAO_GITHUB_TOKEN` e publique de novo.
3. Nos PCs, o kit instala o atualizador junto com o app quando `$MonitorUrl` e `$MonitorSegredo` estão preenchidos (veja [`../kit/LEIAME.md`](../kit/LEIAME.md)).

Como funciona por dentro:

- O token do GitHub fica só no painel. O PC recebe um link de download que vale poucos minutos.
- A versão liberada fica guardada na variável `HIPERION_LIBERADA` do repositório, e não no banco, porque o banco da Vercel some quando a função reinicia.
- Cada PC usa um token próprio para o atualizador, diferente do token do agente de atividade. Assim, o PC de casa não consegue mandar sinal de atividade.

**Limites:**

- **Cada build substitui o arquivo anterior no release.** Depois de compilar de novo, libere a versão nova; a anterior some da lista.
- **Sessões que partem do PC:** o atualizador só sabe quando alguém está conectado **ao** PC. No PC de casa, um acesso aberto dali para a empresa às 3h seria fechado pela atualização.
- **Precisa validar no piloto:** a instalação por cima de uma versão já instalada (`--silent-install`) e o atualizador rodando como SYSTEM.

## Cuidados

- **Faça backup de `data/id_ed25519` e `data/id_ed25519.pub`.** Se perder esses arquivos, todos os apps precisam ser recompilados com a chave nova.
- As versões recentes do hbbs já exigem a chave: cliente sem ela não usa o servidor.
- Atualizar: `docker compose pull && docker compose up -d`.
