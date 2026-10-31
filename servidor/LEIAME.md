# Servidor

Funciona em qualquer Linux com Docker: uma VPS ou uma máquina da empresa.

## Portas que precisam estar abertas para a internet

| Porta | Protocolo | Para quê |
|---|---|---|
| 21115 | TCP | teste de NAT |
| 21116 | TCP **e** UDP | ID e hole punching |
| 21117 | TCP | relay |

> As portas 21118/21119 só servem para o cliente web, não precisa abrir.

- **VPS:** libere no firewall do painel (na Oracle Cloud fica em *Security List*) **e** no `ufw`.
- **Servidor da empresa:** faça o redirecionamento dessas portas no roteador e use IP fixo ou DDNS.

## Subindo

```bash
sudo ufw allow 21115:21117/tcp
sudo ufw allow 21116/udp
mkdir -p ~/hiperion-remoto && cd ~/hiperion-remoto
# copie o docker-compose.yml para esta pasta
docker compose up -d
cat data/id_ed25519.pub
```

A última linha mostra a **chave pública**. Copie para `ChaveServidor` no `config.ps1`.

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
4. No `config.ps1`, preencha `$MonitorUrl = 'https://painel.hiperion.com.br'` e `$MonitorSegredo` com o mesmo segredo. O `instalar-pc-empresa.ps1` passa a instalar o agente.
5. Abra `https://painel.hiperion.com.br` e entre com o usuário e a senha do `.env`.

**Quem acessa o painel:** o usuário e a senha do `.env` criam o primeiro administrador, só na primeira subida. Depois de entrar, troque a senha e crie um usuário para cada pessoa em **Usuários**. Administrador cria, remove e redefine senhas. Os outros só veem o painel. O login dura 12 horas, e cinco senhas erradas bloqueiam aquele usuário naquele IP por 15 minutos.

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

## Cuidados

- **Faça backup de `data/id_ed25519` e `data/id_ed25519.pub`.** Se perder esses arquivos, todos os apps precisam ser recompilados com a chave nova.
- As versões recentes do hbbs já exigem a chave: cliente sem ela não usa o servidor.
- Atualizar: `docker compose pull && docker compose up -d`.
