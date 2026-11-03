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
| `agente/` | Agente de atividade que o instalador coloca no PC da empresa |
| `marca/` | Script que aplica a marca no código do app e guia de compilação no GitHub Actions |
| `instalar-pc-empresa.ps1` | Roda no PC da empresa: instala, define senha, impede o PC de dormir e salva ID e senha em `acessos.csv` |
| `instalar-pc-casa.cmd` / `.ps1` | Vai para o funcionário instalar em casa |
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

## Checklist dos PCs da empresa
- [ ] Na BIOS: **ligar automaticamente após queda de energia** (*Restore on AC Power Loss*)
- [ ] Nobreak ou, no mínimo, essa opção da BIOS ligada
- [ ] Windows Update fora do horário de trabalho
- [ ] `acessos.csv` guardado em local seguro (**contém senhas**). O `.gitignore` do kit já o deixa fora do Git
