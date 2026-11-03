# Funcoes usadas pelos instaladores do PC da empresa e do PC de casa.

. "$PSScriptRoot\config.ps1"

$AppExe = "$env:ProgramFiles\$NomeApp\$NomeApp.exe"

function Assert-Configuracao {
    if ($ServidorHost -eq 'PUBLICO') { return }
    foreach ($valor in $ServidorHost, $ChaveServidor) {
        if (-not $valor -or $valor -eq 'COLOQUE_AQUI') {
            throw 'Edite o config.ps1 com o endereco e a chave do servidor antes de rodar.'
        }
    }
}

# String de configuracao no formato do RustDesk: JSON -> base64 URL-safe -> invertido.
# O app com a marca ja vem com servidor e chave embutidos; isso garante o mesmo
# resultado se um dia o servidor mudar sem recompilar.
function Get-StringDeConfig {
    $json = @{ host = $ServidorHost; relay = $ServidorHost; api = ''; key = $ChaveServidor } | ConvertTo-Json -Compress
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
    -join $b64.ToCharArray()[($b64.Length - 1)..0]
}

# Aceita caminho local, compartilhamento de rede ou URL
function Get-Instalador([string]$Origem) {
    if (-not $Origem) { $Origem = $Instalador }
    if (-not $Origem) { throw 'Informe o instalador com -Instalador ou no config.ps1.' }
    if ($Origem -notmatch '^https?://') { return (Resolve-Path $Origem).Path }

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $destino = Join-Path $env:TEMP "$NomeApp-instalador.exe"
    Write-Host "Baixando instalador..."
    Invoke-WebRequest $Origem -OutFile $destino -UseBasicParsing
    $destino
}

# Comandos do exe sao de app grafico; o pipe faz o PowerShell esperar a saida
function Invoke-App([string[]]$Argumentos) {
    (& $AppExe @Argumentos | Out-String).Trim()
}

function Install-App([string]$Origem) {
    if (-not (Test-Path $AppExe)) {
        $exe = Get-Instalador $Origem
        Write-Host "Instalando $NomeApp..."
        Start-Process $exe -ArgumentList '--silent-install' -Wait
        # o instalador volta antes de terminar; espera o exe e o servico aparecerem
        $limite = (Get-Date).AddSeconds(120)
        while (-not ((Test-Path $AppExe) -and (Get-Service $NomeApp -ErrorAction SilentlyContinue))) {
            if ((Get-Date) -gt $limite) { throw "O $NomeApp nao terminou de instalar em 2 minutos." }
            Start-Sleep -Seconds 3
        }
    } else {
        Write-Host "$NomeApp ja instalado, so atualizando a configuracao."
    }

    if ($ServidorHost -ne 'PUBLICO') {
        Write-Host "Apontando para o servidor $ServidorHost..."
        Invoke-App '--config', (Get-StringDeConfig) | Out-Null
    }
}
