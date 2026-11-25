# Hiperion Suporte (acesso pontual a cliente)

Ferramenta **portátil** para dar suporte à máquina de um cliente sem instalar nada.
O cliente executa, vê a janela, te passa o ID e a senha, você conecta, resolve e ele fecha.

É a mesma base do app dos funcionários, mas numa variante de build:

- **Não instala.** Roda só em modo portátil (`is_disable_installation` ligado): ignora
  `--install`, `--silent-install` e `--update`. Não cria serviço nem inicialização automática.
- **Nome próprio:** aparece como **"Hiperion Suporte"** e usa uma pasta de config separada
  (`%APPDATA%\HiperionSuporte`), sem colidir com o app fixo dos funcionários.
- **Sem marca RustDesk** (vem da marca já aplicada no app).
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

Por baixo, a CI aplica `kit/marca/aplicar-suporte.ps1` sobre o código já marcado, compila o
empacotador portátil e descarta a alteração. Nada disso é commitado.

## Como usar

**Cliente:**
1. Baixa e executa o `HiperionSuporte-...exe` (dois cliques, não instala).
2. Aparece a janela "Hiperion Suporte" com **ID** e **senha temporária**.
3. Passa esses dois dados pro técnico e acompanha a sessão.

**Técnico:** conecta pelo app, com o ID e a senha que o cliente passou.

Ao fechar, o empacotador portátil limpa a cópia temporária que extraiu. O que pode sobrar é a
pasta de config `%APPDATA%\HiperionSuporte`; para apagar também:

```powershell
Remove-Item "$env:APPDATA\HiperionSuporte" -Recurse -Force -ErrorAction SilentlyContinue
```

## Servidor

O suporte usa sempre o **servidor público do RustDesk** (o cliente externo só alcança o
público). O RemoteWork dos funcionários vai para o servidor **interno**, na máquina do escritório
(veja [`../../servidor/LEIAME.md`](../../servidor/LEIAME.md)).

1. **Feito:** o `kit/marca/aplicar-suporte.ps1` fixa `RENDEZVOUS_SERVERS` e `RS_PUB_KEY` do
   servidor público. Assim o Suporte não herda o servidor do escritório gravado no `config.rs`.
2. **Pendente:** técnico e cliente precisam estar no **mesmo servidor** para se enxergarem.
   Com o RemoteWork no escritório e o Suporte no público, o técnico não alcança o cliente.
   Falta decidir entre um RemoteWork do técnico no público ou o **modo de conexão "servidor do
   cliente"** no app dos funcionários. Até lá, o atendimento a clientes só funciona com um app
   que ainda use o servidor público.
