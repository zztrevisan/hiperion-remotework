# Configuracao central do acesso remoto Hiperion.
# Valores sem segredo ficam aqui. Segredos (como $MonitorSegredo) vao no config.local.ps1,
# que fica fora do Git e e lido no fim deste arquivo.

# IP publico ou dominio do servidor (ex.: 'remoto.hiperion.com.br' ou '200.100.50.25')
# 'PUBLICO' = modo de teste: usa os servidores publicos do RustDesk e ignora a chave abaixo
$ServidorHost = 'PUBLICO'

# Conteudo do arquivo data/id_ed25519.pub do servidor (uma linha, termina com '=')
$ChaveServidor = 'pyVwQCcEy3uy3zODFL3zewGHuvh77X0dGjewXZzYr+c='

# Nome do app com a marca. So letras e numeros, SEM espaco: vira o nome do .exe,
# da pasta em Arquivos de Programas, do servico do Windows e do link "nome://".
$NomeApp = 'HiperionRemoteWork'

# Empresa que aparece nas propriedades do .exe
$Empresa = 'Hiperion'

# Instalador do app com a marca (o .exe gerado pelo GitHub Actions do fork).
# Pode ser um caminho local/rede ou uma URL. Vazio = pede no parametro -Instalador.
$Instalador = ''

# Painel de atividade (opcional). Vazio = o instalador do PC da empresa nao instala o agente.
$MonitorUrl = 'https://hiperion-remotework-painel.vercel.app'        # ex.: 'https://painel.hiperion.com.br'
$MonitorSegredo = ''    # o mesmo MONITOR_SEGREDO do .env do servidor: defina no config.local.ps1 (nao aqui, este arquivo vai para o Git)

if (Test-Path "$PSScriptRoot\config.local.ps1") { . "$PSScriptRoot\config.local.ps1" }
