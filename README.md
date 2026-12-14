<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="kit/marca/arte/hiperion-remotework-branco.png">
  <img src="kit/marca/arte/hiperion-remotework.png" alt="Hiperion RemoteWork" width="460">
</picture>

### O PC da empresa, de onde você estiver.

Acesso remoto, acompanhamento da equipe e suporte a clientes<br>
da **Hiperion Assessoria Contábil**, num app só nosso.

<a href="https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion"><img src="docs/hiperion/baixar-windows.svg" alt="Baixar o RemoteWork para Windows" height="60"></a>&nbsp;
<a href="https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-linux"><img src="docs/hiperion/baixar-linux.svg" alt="Baixar o RemoteWork para Linux" height="60"></a>&nbsp;
<a href="https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-suporte"><img src="docs/hiperion/baixar-suporte.svg" alt="Baixar o Hiperion Suporte, para clientes" height="60"></a>

[O app](#o-app) · [Suporte](#hiperion-suporte) · [Como funciona](#como-funciona) · [Instalar](#instalar) · [Compilar](#compilar) · [Guias](#guias) · [Licença](#origem-e-licença)

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hiperion/conexoes-escuro.webp">
  <img src="docs/hiperion/conexoes-claro.webp" alt="Tela de conexões, com os PCs da equipe separados em online e offline" width="900">
</picture>

<sub>As pessoas, os PCs e os números das imagens são inventados.</sub>

</div>

## Dois apps, um código

| | Hiperion RemoteWork | Hiperion Suporte |
|---|---|---|
| **Para quem** | Funcionários e técnicos | Clientes em atendimento |
| **Para quê** | Usar de casa o PC da empresa | Receber ajuda no próprio computador |
| **Como roda** | Instalado, com login | Portátil: abre e usa, sem instalar |
| **Senha** | Permanente ou temporária | Só temporária |
| **Baixar** | [Windows](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion) · [Linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-linux) | [Windows e Linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-suporte) |

> [!TIP]
> Baixe sempre o arquivo com o maior número `h`. O repositório é privado: os links só abrem para quem tem acesso a ele.

## O app

### Conecte em um clique

Cada PC aparece com o nome da pessoa e se está online. Transferência de arquivos, câmera, terminal e túnel TCP ficam no menu de cada cartão.

O **login é obrigatório** para acessar outro PC e vale 12 horas, mesmo se a internet cair. O PC da empresa continua recebendo conexão sem ninguém logado no app.

### Veja a equipe agora

Quem está ativo, ausente, no almoço ou no escritório, com o tempo de cada um.

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/hiperion/hoje-escuro.webp">
  <img src="docs/hiperion/hoje-claro.webp" alt="Tela Hoje, com o resumo da equipe e um cartão por pessoa" width="820">
</picture>
</div>

<br>

<table>
  <tr>
    <td width="50%"><img src="docs/hiperion/meu-dia.webp" alt="Tela Meu dia, com a atividade online e a linha do tempo do PC"></td>
    <td width="50%"><img src="docs/hiperion/justificativas.webp" alt="Tela Justificativas, com os botões Recusar e Aprovar"></td>
  </tr>
  <tr>
    <td valign="top"><b>Meu dia</b><br>Cada um vê os próprios tempos, marca o almoço e justifica ausências.</td>
    <td valign="top"><b>Justificativas</b><br>Chegam com o motivo e, se houver, uma foto. Um clique aprova ou recusa.</td>
  </tr>
</table>

O app também tem **relatório mensal** com exportação para planilha, **usuários** e **atualizações**.

> [!IMPORTANT]
> A atividade online é só acompanhamento. O ponto oficial continua no **Flash**.

### Cada um vê o que precisa

| | Funcionário | Administração | Admin |
|---|:---:|:---:|:---:|
| Conectar aos PCs | ✅ | ✅ | ✅ |
| Meu dia, almoço e justificativas próprias | ✅ | ✅ | ✅ |
| Ver a equipe e o relatório | | ✅ | ✅ |
| Aprovar justificativas | | ✅ | ✅ |
| Usuários | | só consulta | ✅ |
| Liberar atualizações e monitorar PCs | | | ✅ |

### O que o monitor registra

Uma vez por minuto, o PC da empresa envia **se há acesso remoto aberto** e **há quanto tempo não se usa teclado ou mouse**. Não registra tela, teclas, sites nem arquivos.

Só aparecem dados dos PCs com o coletor ativado. Da h6 em diante, no Windows, o Admin ativa em **Monitorar este PC**, no menu da conta.

### Atualiza com um clique

1. O Admin libera a versão em **Atualizações**.
2. No Windows, o app mostra **Versão nova disponível**.
3. A pessoa clica em **Atualizar**. O arquivo é conferido antes de instalar, e ela não precisa ser administradora do PC.

Os PCs com o coletor também atualizam sozinhos, ao ligar e às 3h. Quem está na h5 ou anterior instala a nova à mão uma vez. No Linux, é sempre pelo `.deb` novo.

## Hiperion Suporte

<img src="docs/hiperion/suporte.webp" alt="Janela do Hiperion Suporte, com o ID e a senha de uso único" width="250" align="right">

Para atender um cliente sem instalar nada na máquina dele:

1. O cliente abre o arquivo: `.exe` no Windows, `.AppImage` no Linux.
2. Passa o **ID** e a **senha** para o técnico.
3. O técnico conecta pelo RemoteWork.

O cliente fica no controle:

- **Vê tudo:** o técnico não consegue cobrir a tela.
- **Senha só daquele atendimento:** não existe senha permanente.
- **Só recebe conexão:** não há menu, configurações nem campo para acessar outros PCs.
- **Sem instalação:** fechou a janela, acabou o atendimento.

No Linux, é preciso marcar o arquivo como executável antes de abrir. O Suporte não se atualiza sozinho: a cada versão, mande o arquivo novo.

Detalhes em [`kit/marca/SUPORTE.md`](kit/marca/SUPORTE.md).

<br clear="right">

## Como funciona

```mermaid
flowchart LR
    casa["<b>PC de casa</b><br>RemoteWork"]
    rede(["Servidor de conexão"])
    empresa["<b>PC da empresa</b><br>RemoteWork + coletor"]
    cliente["<b>PC do cliente</b><br>Suporte"]
    painel[("<b>Painel</b><br>login, atividade<br>e versões")]

    casa <-->|acesso remoto| rede
    rede <--> empresa
    rede <-->|atendimento| cliente
    casa -.->|login| painel
    empresa -.->|sinal por minuto| painel
```

- **Servidor de conexão:** faz os PCs se encontrarem. Por enquanto é o público do RustDesk; depois será o [servidor próprio da Hiperion](servidor/LEIAME.md). O público pode pedir que quem conecta entre com uma conta, como Google ou GitHub. Quem recebe a conexão não precisa.
- **Painel:** guarda os usuários, a atividade e a versão liberada. Também abre no navegador. Fica no repositório [`hiperion-remotework-painel`](https://github.com/zztrevisan/hiperion-remotework-painel).

## Instalar

**Um PC só:** baixe o arquivo em [Windows](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion) ou [Linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-linux), instale e entre com o usuário que o Admin criou.

**Vários PCs com Windows:** use o [kit de instalação](kit/LEIAME.md), que prepara o PC da empresa e o de casa.

Para quem vai usar, mande o [guia do funcionário](kit/GUIA-FUNCIONARIO.md).

## Compilar

Em **Actions**, escolha o workflow, clique em **Run workflow** e informe o número da versão:

| Workflow | Gera | Publica em |
|---|---|---|
| **Hiperion RemoteWork - Windows** | `.exe` | [hiperion](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion) |
| **Hiperion RemoteWork - Linux** | `.deb` (Ubuntu, Debian, Mint) | [hiperion-linux](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-linux) |
| **Hiperion Suporte - Windows** | `.exe` | [hiperion-suporte](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-suporte) |
| **Hiperion Suporte - Linux** | `.AppImage` | [hiperion-suporte](https://github.com/zztrevisan/hiperion-remotework/releases/tag/hiperion-suporte) |

Leva de 35 a 55 minutos e publica sozinho. Nos PCs, a versão só chega depois que o Admin liberar.

No nome `1.5.1-h6`, `1.5.1` é a versão do RustDesk e `h6` é a nossa. **Suba o `h` a cada versão.**

<details>
<summary><b>Rodar os testes do painel</b></summary>

<br>

Precisa do Node.js 24. O painel entra aqui como submódulo:

```bash
git submodule update --init servidor/monitor
cd servidor/monitor
npm test
```

</details>

## Guias

| Guia | Para quê |
|---|---|
| [Guia do funcionário](kit/GUIA-FUNCIONARIO.md) | Instalar em casa e usar no dia a dia |
| [Kit de instalação](kit/LEIAME.md) | Preparar os PCs da empresa e de casa |
| [Servidor e painel](servidor/LEIAME.md) | Subir o servidor próprio, o painel e as atualizações |
| [Marca](kit/marca/LEIAME.md) | Trocar nome, logos e servidor do app |
| [Suporte](kit/marca/SUPORTE.md) | Como o app de atendimento é gerado e usado |

<details>
<summary><b>Onde fica cada coisa no código</b></summary>

<br>

| Pasta | O que tem |
|---|---|
| [`flutter/lib/hiperion/`](flutter/lib/hiperion) | Telas próprias: login, conexões, monitor e atualizações |
| [`kit/`](kit) | Scripts de instalação, coletor de atividade e marca |
| [`servidor/`](servidor) | Servidor próprio e o painel (`servidor/monitor`) |
| `src/`, `flutter/`, `libs/` | Código do app, baseado no RustDesk |

O Suporte não tem código separado: na compilação, o [`aplicar-suporte.ps1`](kit/marca/aplicar-suporte.ps1) transforma o RemoteWork em Suporte.

</details>

## Origem e licença

Versão modificada do [RustDesk](https://github.com/rustdesk/rustdesk) 1.5.1, com a biblioteca [hbb_common](https://github.com/rustdesk/hbb_common) incluída como pasta. Os commits de partida estão em [HIPERION-BASE.txt](HIPERION-BASE.txt).

O RustDesk é da Purslane Tech Pte. Ltd. e tem licença **AGPL-3.0**. Este projeto segue a mesma licença: veja [LICENCE](LICENCE). Quem usa qualquer um dos apps tem direito a receber este código-fonte, se pedir. O Hiperion RemoteWork não é um produto oficial do RustDesk nem tem vínculo com seus autores.

<details>
<summary><b>Modificações em relação ao RustDesk</b> (a partir de 30/10/2026)</summary>

<br>

- **Nome e marca:** app renomeado para `HiperionRemoteWork`, com nome, ícones, logos e propriedades do `.exe` trocados, inclusive no instalador.
- **Telas próprias:** login, conexões, monitor e atualizações ficam em [`flutter/lib/hiperion/`](flutter/lib/hiperion).
- **Tela inicial:** texto "Desenvolvido por RustDesk" removido. O copyright original continua em Configurações → Sobre.
- **Barra de abas:** título fixo trocado pelo nome do app.
- **Contas do RustDesk:** login, aba Conta e catálogo de endereços desativados.
- **Links e termos:** links de privacidade, site, preços e acordo de licença do RustDesk removidos da interface. A instalação mostra um aviso da Hiperion. O Sobre mostra a autoria de Guilherme Trevisan e mantém o crédito e o copyright do RustDesk.
- **Pedido de senha:** ao conectar, o texto não cita mais o nome do app ("Digite a senha que aparece na tela do outro computador").
- **Instalação:** o instalador renomeia o `.exe` para o nome do app, como a rotina de atualização já fazia.
- **Atualização:** o instalador do Windows registra uma tarefa do sistema que só instala a versão liberada no painel, conferindo o SHA-256.
- **Modo de privacidade:** no Windows, a tela mostra a marca da Hiperion, o nome do funcionário e o do PC. É montada na CI por [`kit/marca/privacidade/`](kit/marca/privacidade).
- **Suporte:** nome, ícone e pasta de configuração próprios, só recebe conexão, só senha temporária, sem instalação e sem modo de privacidade. O crédito ao RustDesk fica no `LICENCA.txt` dentro do pacote.
- **Compilação:** só os workflows manuais da Hiperion. No Linux, o [`aplicar-linux.py`](kit/marca/aplicar-linux.py) troca os nomes do pacote na CI (`rustdesk` → `hiperionremotework`).
- **Repositório:** `libs/hbb_common` entra como pasta, não como submódulo, e o `.gitignore` não ignora mais PNG e SVG.

</details>
