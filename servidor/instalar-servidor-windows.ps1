<#
.SYNOPSIS
  Instala o servidor do Hiperion RemoteWork numa maquina Windows, sem Docker.
.DESCRIPTION
  Baixa hbbs e hbbr (servidor de ID e relay) e o Caddy (HTTPS), libera o firewall e cria
  tarefas que sobem junto com o Windows, mesmo sem ninguem logado.
  Rode como administrador. O Node.js 24 precisa estar instalado: winget install OpenJS.NodeJS.LTS
.EXAMPLE
  .\instalar-servidor-windows.ps1 -Dominio painel.hiperion.com.br
#>
param(
    [string]$Pasta = 'C:\HiperionServidor',
    [string]$Dominio = ''                     # sem dominio, o painel fica so na rede local, sem HTTPS
)

$ErrorActionPreference = 'Stop'
$identidade = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $identidade.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Rode como administrador.' }
$node = (Get-Command node -ErrorAction SilentlyContinue).Source
if (-not $node) { throw 'Instale o Node.js 24: winget install OpenJS.NodeJS.LTS' }

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
New-Item -ItemType Directory -Force $Pasta, "$Pasta\dados" | Out-Null

function Get-Zip([string]$Url, [string]$Destino) {
    $zip = Join-Path $env:TEMP ([IO.Path]::GetRandomFileName() + '.zip')
    Invoke-WebRequest $Url -OutFile $zip -UseBasicParsing
    Expand-Archive $zip $Destino -Force
    Remove-Item $zip
}

# Tarefa como SYSTEM, ao ligar o PC, reiniciando se o programa cair
function Add-Tarefa([string]$Nome, [string]$Exe, [string]$Argumentos) {
    $acao = New-ScheduledTaskAction -Execute $Exe -Argument $Argumentos -WorkingDirectory $Pasta
    $regras = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
        -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero)
    Register-ScheduledTask -TaskName $Nome -Action $acao -Settings $regras -Force `
        -Trigger (New-ScheduledTaskTrigger -AtStartup) `
        -Principal (New-ScheduledTaskPrincipal -UserId 'SYSTEM' -RunLevel Highest) | Out-Null
    Start-ScheduledTask -TaskName $Nome
}

Write-Host 'Baixando o servidor de ID e relay...'
$rustdesk = 'https://github.com/rustdesk/rustdesk-server/releases/latest/download/rustdesk-server-windows-x86_64-unsigned.zip'
$extraido = "$Pasta\tmp-rustdesk"
Get-Zip $rustdesk $extraido
Get-ChildItem $extraido -Recurse -Include hbbs.exe, hbbr.exe | Copy-Item -Destination $Pasta -Force
Remove-Item $extraido -Recurse -Force

Copy-Item "$PSScriptRoot\monitor" $Pasta -Recurse -Force
if (-not (Test-Path "$Pasta\.env")) {
    Copy-Item "$PSScriptRoot\.env.exemplo" "$Pasta\.env"
    throw "Preencha $Pasta\.env e rode de novo."
}

# Carrega o .env e inicia o painel
@'
Get-Content "$PSScriptRoot\.env" | Where-Object { $_ -match '^[A-Z_]+=' } | ForEach-Object {
    $nome, $valor = $_ -split '=', 2
    [Environment]::SetEnvironmentVariable($nome, $valor)
}
$env:BANCO = "$PSScriptRoot\dados\monitor.db"
Set-Location "$PSScriptRoot\monitor"
& node server.js
'@ | Set-Content "$Pasta\iniciar-monitor.ps1" -Encoding UTF8

Write-Host 'Liberando o firewall...'
$regras = @(
    @{ Nome = 'TCP'; Protocolo = 'TCP'; Portas = '21115-21117' },
    @{ Nome = 'UDP'; Protocolo = 'UDP'; Portas = '21116' }
)
foreach ($r in $regras) {
    $nome = "Hiperion RemoteWork $($r.Nome)"
    Remove-NetFirewallRule -DisplayName $nome -ErrorAction SilentlyContinue
    New-NetFirewallRule -DisplayName $nome -Direction Inbound -Action Allow -Protocol $r.Protocolo -LocalPort $r.Portas | Out-Null
}

Write-Host 'Criando as tarefas...'
Add-Tarefa 'Hiperion hbbr' "$Pasta\hbbr.exe" ''
Add-Tarefa 'Hiperion hbbs' "$Pasta\hbbs.exe" ''
Add-Tarefa 'Hiperion Painel' 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$Pasta\iniciar-monitor.ps1`""

if ($Dominio) {
    Write-Host 'Baixando o Caddy para o HTTPS...'
    $versao = (Invoke-RestMethod 'https://api.github.com/repos/caddyserver/caddy/releases/latest').tag_name.TrimStart('v')
    Get-Zip "https://github.com/caddyserver/caddy/releases/download/v$versao/caddy_${versao}_windows_amd64.zip" "$Pasta\caddy"
    "$Dominio {`n`treverse_proxy 127.0.0.1:8080`n}" | Set-Content "$Pasta\Caddyfile" -Encoding ASCII
    New-NetFirewallRule -DisplayName 'Hiperion RemoteWork HTTPS' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 80, 443 -ErrorAction SilentlyContinue | Out-Null
    Add-Tarefa 'Hiperion Caddy' "$Pasta\caddy\caddy.exe" "run --config `"$Pasta\Caddyfile`""
}

Start-Sleep -Seconds 5
if (Test-Path "$Pasta\id_ed25519.pub") {
    Write-Host "Chave publica (vai em `$ChaveServidor no config.ps1):"
    Get-Content "$Pasta\id_ed25519.pub"
}
Write-Host 'Pronto. Faca backup de id_ed25519 e id_ed25519.pub.'
