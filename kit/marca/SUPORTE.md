# Hiperion Suporte (acesso pontual a cliente)

Ferramenta **portátil** para dar suporte à máquina de um cliente sem instalar nada.
O cliente executa, vê a janela, te passa o ID e a senha, você conecta, resolve e ele fecha.

É a mesma base do app dos funcionários, mas numa variante de build:

- **Não instala.** Roda só em modo portátil (`is_disable_installation` ligado): ignora
  `--install`, `--silent-install` e `--update`. Não cria serviço nem inicialização automática.
- **Nome próprio:** aparece como **"Hiperion Suporte"** e usa uma pasta de config separada
  (`%APPDATA%\HiperionSuporte`), sem colidir com o app fixo dos funcionários.
- **Sem marca RustDesk** nas telas e nas propriedades do arquivo. O crédito que a licença exige
  fica no `LICENCA.txt`, dentro do pacote.
- **Sem modo de privacidade:** o técnico não consegue cobrir a tela do cliente. O programa do
  técnico guarda essa opção ligada e a religava sozinho; no suporte o pedido é recusado.
- **Ícone próprio:** a águia com fone (`kit/marca/arte/icone-suporte.png`), para o cliente não
  confundir com o app dos funcionários.
- **Tela mínima:** só recebe conexão. A janela é compacta e mostra o ícone, uma instrução curta,
  o **ID** e a **senha**. Não tem campo para conectar a outro PC, menu nem configurações.
- **Só senha temporária:** a senha permanente fica bloqueada no suporte (tela, IPC e
  `--password`). No RemoteWork ela continua liberada em Configurações → Segurança.

O build dos funcionários **não muda**: a variante só existe durante a compilação na CI.

## Como funciona (importante)

Este modelo é de **suporte com o cliente presente e ciente**. A sessão fica visível na tela
dele e ele te entrega uma senha de uso único. Não é, e não deve virar, acesso oculto ou sem
o cliente saber — isso é o que te protege (LGPD e confiança).

## Como gerar o executável

1. No GitHub, aba **Actions** → workflow **"Hiperion Suporte - Windows"** → **Run workflow**. No campo **Numero da build Hiperion**, informe o número desta build (h1, h2…).
2. Ao terminar, baixe o executável em um destes lugares:
   - artefato **`hiperion-suporte`** da própria execução; ou
   - release com a tag **`hiperion-suporte`** (`HiperionSuporte-1.5.1-h<n>-x86_64.exe`).

Para Linux, o workflow é **"Hiperion Suporte - Linux"** e sai um AppImage (64 bits), que abre sem
instalar: o cliente marca o arquivo como executável e dá dois cliques.

Por baixo, a CI aplica `kit/marca/aplicar-suporte.ps1` sobre o código já marcado, compila o
empacotador portátil e descarta a alteração. Nada disso é commitado.

## Como usar

**Cliente:**
1. Abre o `HiperionSuporte-...` (dois cliques, não instala). No Linux, antes marca o arquivo como executável em Propriedades.
2. Aparece a janela "Hiperion Suporte" com **ID** e **senha temporária**.
3. Passa esses dois dados pro técnico e acompanha a sessão.
4. Se o técnico precisar de permissão de administrador, clica em **Aceitar e elevar** (só no Windows).

**Técnico:** conecta pelo RemoteWork, com o ID e a senha que o cliente passou. Se o modo de privacidade
estiver ligado no programa dele, aparece um aviso de "não suportado": é só clicar em OK.

O Suporte não se atualiza sozinho. A cada versão, mande o arquivo novo.

Ao fechar, o empacotador portátil limpa a cópia temporária que extraiu. O que pode sobrar é a
pasta de config `%APPDATA%\HiperionSuporte`; para apagar também:

```powershell
Remove-Item "$env:APPDATA\HiperionSuporte" -Recurse -Force -ErrorAction SilentlyContinue
```

## Servidor

Por enquanto o suporte usa o **servidor público do RustDesk**, igual ao app. Depois os dois vão para
a rede da Hiperion. Técnico e cliente precisam estar no **mesmo servidor** para se enxergarem.

- O servidor público pode exigir que o **técnico** entre com uma conta (Google ou GitHub, por
  exemplo). O cliente não precisa de conta.
- Na mudança para a rede da Hiperion, o servidor precisa aceitar conexões da internet, porque o
  cliente está fora da empresa. Será preciso gerar o Suporte de novo e mandar o arquivo novo aos clientes.
