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
| `instalar-atualizador.ps1` | Adiciona só o atualizador a um PC que já tem o app (sem reinstalar nem mexer na senha) |
| `instalar-coletor.ps1` | Adiciona só o coletor de atividade a um PC da empresa que já tem o app. Sem ele, o monitor não recebe nada desse PC |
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
6. **Funcionários:** entregue o ID, a senha, a pasta `config.ps1 + comum.ps1 + instalar-pc-casa.*` e o guia.

## Atualização automática

Com `$MonitorUrl` e `$MonitorSegredo` preenchidos, os dois instaladores criam a tarefa **HiperionRemoteWork Atualizacao**. Ela roda como sistema ao ligar o PC e todo dia às 3h e instala a versão que o administrador liberou no painel (veja [`../servidor/LEIAME.md`](../servidor/LEIAME.md#atualização-dos-apps)). O log fica em `C:\ProgramData\HiperionRemoteWork\atualizador\atualizador.log`.

O PC de casa só recebe o atualizador se for instalado com o `config.local.ps1`, que tem o segredo. A cópia entregue ao funcionário não leva esse arquivo. Por isso, para ter atualização automática em casa, a instalação precisa ser feita pela TI da Hiperion (por acesso remoto ou com o PC em mãos). Sem o segredo, o instalador avisa e instala o app sem o atualizador.

### PCs que já têm o app (instalados antes do atualizador)

Num PC que já roda o app mas não tem a tarefa de atualização, não é preciso reinstalar. Com `$MonitorUrl` e `$MonitorSegredo` preenchidos, abra o PowerShell como administrador e rode:

```powershell
powershell -ExecutionPolicy Bypass -File .\instalar-atualizador.ps1
```

Ele cria a tarefa e já roda a primeira verificação, mostrando o `atualizador.log` no fim. Use `-SemRodar` para só criar a tarefa. **Faça primeiro num PC piloto:** a instalação da versão liberada por cima de uma já existente, como sistema, deve ser conferida num PC antes de liberar para todos.

## Coletor de atividade em PCs que já têm o app

O monitor só registra os PCs que têm o coletor. Instalar só o app não basta. Com `$MonitorUrl` e `$MonitorSegredo` preenchidos, abra o PowerShell como administrador no PC da empresa e rode:

```powershell
powershell -ExecutionPolicy Bypass -File .\instalar-coletor.ps1 -Funcionario "Nome"
```

No fim ele envia um registro de teste e mostra a resposta do painel. Se o envio falhar depois, o motivo fica em `%LOCALAPPDATA%\HiperionRemoteWork\agente.log`.

## Checklist dos PCs da empresa
- [ ] Na BIOS: **ligar automaticamente após queda de energia** (*Restore on AC Power Loss*)
- [ ] Nobreak ou, no mínimo, essa opção da BIOS ligada
- [ ] Windows Update fora do horário de trabalho
- [ ] `acessos.csv` guardado em local seguro (**contém senhas**). O `.gitignore` do kit já o deixa fora do Git
