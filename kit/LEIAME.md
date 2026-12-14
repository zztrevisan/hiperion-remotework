# Hiperion RemoteWork: acesso ao PC da empresa no home office

Baseado no RustDesk (gratuito, AGPL-3.0), com a marca Hiperion e servidor próprio.

```
[PC de casa] ──► [Servidor Hiperion: hbbs + hbbr] ◄── [PC da empresa: serviço + senha fixa]
```

## Arquivos

| Arquivo | Para quê |
|---|---|
| `config.ps1` | **Único lugar para editar**: servidor, chave, nome do app e instalador |
| `config.local.ps1` | Segredos, como `$MonitorSegredo`. Fica fora do Git: crie na máquina que for instalar |
| `agente/` | Agente de atividade (PC da empresa) e atualizador automático (PCs da empresa e de casa) |
| `marca/` | Script que aplica a marca no código do app e guia de compilação no GitHub Actions |
| `instalar-pc-empresa.ps1` | Roda no PC da empresa: instala, define senha, impede o PC de dormir e salva ID e senha em `acessos.csv` |
| `instalar-pc-casa.cmd` / `.ps1` | Vai para o funcionário instalar em casa |
| `instalar-atualizador.ps1` | Adiciona só o atualizador do kit a um PC que já tem o app. Da h6 em diante não precisa |
| `instalar-coletor.ps1` | Adiciona só o coletor de atividade a um PC da empresa que já tem o app. Na h6 dá para fazer pelo app |
| `GUIA-FUNCIONARIO.md` | Instruções de 1 página para o funcionário |

## Ordem para colocar no ar
1. **Servidor:** defina onde vai rodar e siga [`../servidor/LEIAME.md`](../servidor/LEIAME.md). Anote o IP/domínio e a chave.
2. **Config:** preencha `config.ps1`.
3. **App com a marca:** siga `marca/LEIAME.md` e coloque o caminho/URL do .exe em `$Instalador`.
4. **Piloto:** teste com 1 ou 2 funcionários antes de liberar para todo mundo.
5. **PCs da empresa:** em cada um, abra o PowerShell como administrador e rode:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\instalar-pc-empresa.ps1 -Funcionario "Nome"
   ```
6. **Funcionários:** entregue o ID, a senha, a pasta `config.ps1 + comum.ps1 + instalar-pc-casa.*` e o guia. Crie também o usuário de cada um em **Usuários**, no app: sem login não dá para conectar.

## Atualização

**A partir da h6, o próprio app cuida disso.** O instalador do Windows registra a tarefa **HiperionRemoteWork Atualizador**, sem precisar do segredo nem do kit. O Admin libera a versão em **Atualizações** (veja [`../servidor/LEIAME.md`](../servidor/LEIAME.md#atualização-dos-apps)) e:

- **Quem tem o app** vê **Versão nova disponível** e atualiza com um clique, sem ser administrador do PC.
- **PC com o coletor** também atualiza sozinho, 2 minutos depois de ligar e às 3h.
- Com alguém conectado ao PC, a atualização não roda: tente de novo quando a pessoa sair.

O log fica em `C:\ProgramData\HiperionRemoteWork\atualizador\atualizador.log`.

**PC com h5 ou anterior:** instale a h6 (ou mais nova) à mão uma vez. Daí em diante o botão aparece.

**Linux:** não há atualização pelo app. Baixe o `.deb` novo e instale.

### Atualizador do kit

Com `$MonitorUrl` e `$MonitorSegredo` preenchidos, os dois instaladores também criam a tarefa **HiperionRemoteWork Atualizacao**, anterior à da h6. Ela roda ao ligar o PC e às 3h e instala a versão liberada. Sem o segredo, o instalador avisa e segue sem essa tarefa.

Para pôr essa tarefa num PC antigo sem reinstalar o app, abra o PowerShell como administrador:

```powershell
powershell -ExecutionPolicy Bypass -File .\instalar-atualizador.ps1
```

Ele já faz a primeira verificação e mostra o log no fim. Use `-SemRodar` para só criar a tarefa. Comece por um PC piloto.

## Coletor de atividade

O monitor só registra os PCs que têm o coletor. Instalar só o app não basta.

**Pelo app (h6 ou mais nova, no Windows):** no PC da empresa, entre com um usuário **Admin**, abra o menu da conta, no canto de baixo, e escolha **Monitorar este PC**. Escolha a pessoa e confirme a permissão de administrador do Windows. Não precisa do segredo.

**Pelo kit:** o `instalar-pc-empresa.ps1` já instala o coletor. Num PC que só tem o app, com `$MonitorUrl` e `$MonitorSegredo` preenchidos, rode como administrador:

```powershell
powershell -ExecutionPolicy Bypass -File .\instalar-coletor.ps1 -Funcionario "Nome"
```

No fim ele envia um registro de teste e mostra a resposta do painel. Se o envio falhar depois, o motivo fica em `%LOCALAPPDATA%\HiperionRemoteWork\agente.log`.

## Checklist dos PCs da empresa
- [ ] Na BIOS: **ligar automaticamente após queda de energia** (*Restore on AC Power Loss*)
- [ ] Nobreak ou, no mínimo, essa opção da BIOS ligada
- [ ] Windows Update fora do horário de trabalho
- [ ] `acessos.csv` guardado em local seguro (**contém senhas**). O `.gitignore` do kit já o deixa fora do Git
