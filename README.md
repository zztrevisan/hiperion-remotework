# Hiperion RemoteWork

Acesso remoto da Hiperion Assessoria Contábil. Uso interno, sem venda ou distribuição externa. Do mesmo código saem dois apps:

| App | Para quem | Como roda | Baixar |
|---|---|---|---|
| **Hiperion RemoteWork** | Funcionários: acessam de casa o PC da empresa. Também é o app do técnico. | Instalado. Aceita senha permanente. | [Windows](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion) · [Linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-linux) |
| **Hiperion Suporte** | Clientes: recebem atendimento da Hiperion no próprio computador. | Portátil, sem instalar. Só senha temporária. | [Windows e Linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-suporte) |

Use sempre o arquivo com o maior número `h`. O repositório é privado, então esses links só abrem para quem tem acesso a ele.

## Hiperion RemoteWork

- **Login obrigatório:** o funcionário entra com o usuário e a senha do painel de atividade. O login vale 12 horas, inclusive sem internet. Sem login o app não conecta a outro PC, mas o PC da empresa continua **recebendo** conexão.
- **Conexões:** os PCs aparecem em cartões, com o nome da pessoa, separados em online e offline. Arquivos, câmera, terminal e túnel TCP ficam no menu de cada um.
- **Monitor dentro do app:** Meu dia, Hoje, Justificativas, Relatório mensal, Usuários e Atualizações. O que cada um vê depende do perfil:

| Perfil | Acesso |
|---|---|
| **Admin** | Tudo, inclusive usuários e atualizações |
| **Administração** | Vê a equipe, aprova justificativas e vê o relatório. A lista de usuários é só para consulta. |
| **Funcionário** | Só o próprio dia, o almoço e as justificativas |

- **Registro de atividade:** o monitor só tem dados dos PCs da empresa com o coletor instalado. A partir da h6, no Windows, o Admin ativa pelo próprio app, em **Monitorar este PC**, no menu da conta.
- **Tela de privacidade:** no Windows, mostra a marca da Hiperion, o nome do funcionário e o do PC.

### Atualizar o app

O Admin libera a versão em **Atualizações**. Quem usa o app no Windows vê **Versão nova disponível** e atualiza com um clique, sem ser administrador do PC. Os PCs com o coletor também atualizam sozinhos, ao ligar e às 3h.

- Quem está na h5 ou anterior precisa instalar a nova versão à mão uma vez.
- No Linux não há esse botão: instale o `.deb` novo.

## Origem

Este projeto é uma versão modificada do [RustDesk](https://github.com/rustdesk/rustdesk) 1.5.1, com a biblioteca [hbb_common](https://github.com/rustdesk/hbb_common) incluída como pasta. Os commits exatos de partida estão em [HIPERION-BASE.txt](HIPERION-BASE.txt).

O RustDesk é da Purslane Tech Pte. Ltd. e tem licença AGPL-3.0. Este projeto segue a mesma licença: veja [LICENCE](LICENCE). Hiperion RemoteWork não é um produto oficial do RustDesk nem tem vínculo com seus autores.

## Modificações em relação ao RustDesk

Alterações feitas a partir de 30/10/2026:

- **Nome e marca:** app renomeado para `HiperionRemoteWork`, com nome, ícones, logos e propriedades do `.exe` trocados, inclusive no instalador.
- **Tela inicial:** texto "Desenvolvido por RustDesk" removido. O copyright original continua em Configurações → Sobre.
- **Barra de abas:** título fixo trocado pelo nome do app.
- **Contas do RustDesk:** login, aba Conta e catálogo de endereços desativados.
- **Links e termos:** links de privacidade, site, preços e acordo de licença do RustDesk removidos da interface. A instalação mostra um aviso da Hiperion. O Sobre mostra a autoria de Guilherme Trevisan e mantém o crédito e o copyright do RustDesk.
- **Pedido de senha:** ao conectar, o texto não cita mais o nome do app ("Digite a senha que aparece na tela do outro computador").
- **Instalação:** o instalador agora renomeia o `.exe` para o nome do app, como a rotina de atualização já fazia.
- **Telas próprias:** login, conexões, monitor e atualizações ficam em [`flutter/lib/hiperion/`](flutter/lib/hiperion).
- **Atualização:** o instalador do Windows registra uma tarefa do sistema que só instala a versão liberada no painel, conferindo o SHA-256.
- **Modo de privacidade:** tela com a marca da Hiperion, montada na CI por [`kit/marca/privacidade/`](kit/marca/privacidade).
- **Compilação:** workflows reduzidos a Windows x64, com os workflows manuais `hiperion-windows.yml` (RemoteWork) e `hiperion-suporte-windows.yml` (Suporte). O `hiperion-suporte-linux.yml` gera o Suporte em AppImage. O `hiperion-linux.yml` gera o `.deb` do RemoteWork para Linux x86_64; na CI, o [`kit/marca/aplicar-linux.py`](kit/marca/aplicar-linux.py) troca os nomes do pacote (`rustdesk` → `hiperionremotework`).
- **Repositório:** `libs/hbb_common` entra como pasta, não como submódulo, e o `.gitignore` não ignora mais PNG e SVG.

### Rede

Por enquanto os dois apps usam o servidor público do RustDesk. Depois vão para o servidor próprio da Hiperion ([`servidor/`](servidor/LEIAME.md)). O servidor público pode pedir que quem conecta entre com uma conta (Google ou GitHub, por exemplo); quem recebe a conexão não precisa.

## Hiperion Suporte

Ferramenta para atender clientes sem instalar nada na máquina deles. O cliente abre o arquivo (`.exe` no Windows, `.AppImage` no Linux), vê a janela com o ID e a senha e passa os dois para o técnico, que conecta pelo RemoteWork. O atendimento é sempre com o cliente presente e vendo a sessão.

Diferenças em relação ao RemoteWork:

- **Não instala:** roda só em modo portátil e ignora `--install`, `--silent-install` e `--update`.
- **Tela mínima:** só recebe conexão. A janela é compacta e mostra o ícone, uma instrução curta, o ID e a senha. Não tem campo para conectar a outro PC, menu nem configurações.
- **Só senha temporária:** a senha permanente fica bloqueada (tela, IPC e `--password`).
- **Sem modo de privacidade:** o técnico não consegue cobrir a tela do cliente.
- **Identidade própria:** nome "Hiperion Suporte", ícone da águia com fone e pasta de configuração separada (`%APPDATA%\HiperionSuporte`). O crédito ao RustDesk, que a licença exige, fica no `LICENCA.txt` dentro do pacote.
- **Não se atualiza sozinho:** a cada versão, mande o arquivo novo ao cliente.

No Linux, o cliente marca o arquivo como executável antes de abrir.

O Suporte não tem código próprio no repositório. Na compilação, a CI aplica o [`kit/marca/aplicar-suporte.ps1`](kit/marca/aplicar-suporte.ps1) por cima do código do RemoteWork e descarta a alteração no fim. Detalhes em [`kit/marca/SUPORTE.md`](kit/marca/SUPORTE.md).

## Estrutura

| Pasta | O que tem |
|---|---|
| raiz (`src/`, `flutter/`, `libs/`...) | Código do app, baseado no RustDesk |
| [`kit/`](kit/LEIAME.md) | Scripts para instalar nos PCs da empresa e de casa, o agente de atividade e a marca |
| [`kit/marca/`](kit/marca/LEIAME.md) | Marca do RemoteWork e a variante Suporte ([SUPORTE.md](kit/marca/SUPORTE.md)) |
| [`servidor/`](servidor/LEIAME.md) | Servidor próprio em Windows e o painel de atividade |
| [`servidor/monitor/`](servidor/monitor) | Painel (submódulo → [`hiperion-remotework-painel`](https://github.com/zztrevisan/hiperion-remotework-painel)): login, perfis, almoço, justificativas, fotos, relatório mensal e atualizações dos PCs |

Os apps, o kit e o painel rodam separados. Só os apps passam pela compilação do GitHub Actions.

O painel fica num repositório próprio, ligado aqui como submódulo em `servidor/monitor`. Num clone novo, traga o conteúdo dele com:

```bash
git submodule update --init servidor/monitor
```

## Testes do painel

Precisa do Node.js 24.

```bash
cd servidor/monitor
npm test
```

## Compilar

Em **Actions**, escolha o workflow e clique em **Run workflow**:

| Workflow | Gera | Onde fica |
|---|---|---|
| **Hiperion RemoteWork - Windows** | `HiperionRemoteWork-1.5.1-h<n>-x86_64.exe` | **Releases → hiperion** e artefato `hiperion-instalador` |
| **Hiperion Suporte - Windows** | `HiperionSuporte-1.5.1-h<n>-x86_64.exe` | **Releases → hiperion-suporte** e artefato `hiperion-suporte` |
| **Hiperion Suporte - Linux** | `HiperionSuporte-1.5.1-h<n>-x86_64.AppImage` | **Releases → hiperion-suporte** e artefato `hiperion-suporte-linux` |
| **Hiperion RemoteWork - Linux** | `HiperionRemoteWork-1.5.1-h<n>-x86_64.deb` (Ubuntu, Debian, Mint) | **Releases → hiperion-linux** e artefato `hiperion-linux` |

Cada compilação leva de 35 a 55 minutos e já publica o arquivo na página de Releases. No RemoteWork, os PCs só recebem a versão depois que o Admin liberar em **Atualizações**.

No **Run workflow** há o campo **Numero da build Hiperion**. O `1.5.1` é a versão do RustDesk e não muda; o `h<n>` é a numeração da Hiperion — suba esse número a cada release (h1, h2, h3…) para o painel e o nome do arquivo distinguirem uma build da outra.

## Código-fonte

Quem usa qualquer um dos apps tem direito a receber este código-fonte, se pedir.
