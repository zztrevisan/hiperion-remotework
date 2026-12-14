#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Prepara o PC da empresa para o funcionario acessar de casa.
.DESCRIPTION
  Instala o app como servico, define senha permanente, aceita conexao so por senha,
  impede o PC de dormir e registra ID + senha na planilha de acessos.
  Se $MonitorUrl estiver no config.ps1, instala tambem o agente de atividade e o atualizador.
.EXAMPLE
  .\instalar-pc-empresa.ps1 -Funcionario "Maria Silva"
#>
param(
    [Parameter(Mandatory)] [string]$Funcionario,
    [string]$Senha,                                    # vazio = gera uma senha forte
    [string]$Instalador,                               # caminho/URL; vazio = usa o do config.ps1
    [string]$Planilha = "$PSScriptRoot\acessos.csv"
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\comum.ps1"
Assert-Configuracao

function New-SenhaForte([int]$Tamanho = 14) {
    # sem caracteres que confundem ao ditar (0/O, 1/l/I)
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'.ToCharArray()
    $bytes = New-Object byte[] $Tamanho
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}

if (-not $Senha) { $Senha = New-SenhaForte }

Install-App $Instalador

Write-Host 'Definindo senha permanente e regras de conexao...'
Invoke-App '--password', $Senha | Out-Null
# ninguem fica no escritorio para clicar em "aceitar": so senha, e so a permanente
Invoke-App '--option', 'approve-mode', 'password' | Out-Null
Invoke-App '--option', 'verification-method', 'use-permanent-password' | Out-Null
Restart-Service $NomeApp

Write-Host 'Impedindo o PC de suspender/hibernar na tomada...'
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0

# logo apos instalar o ID pode demorar alguns segundos para existir
$id = ''
for ($i = 0; $i -lt 10 -and -not $id; $i++) {
    $id = Invoke-App '--get-id'
    if (-not $id) { Start-Sleep -Seconds 3 }
}
if (-not $id) { throw "Nao consegui ler o ID. Abra o $NomeApp neste PC e confira." }

if ($MonitorUrl) { Install-Agente $Funcionario }

Install-Atualizador

[pscustomobject]@{
    Data        = Get-Date -Format 'yyyy-MM-dd HH:mm'
    Funcionario = $Funcionario
    Computador  = $env:COMPUTERNAME
    ID          = $id
    Senha       = $Senha
} | Export-Csv -Path $Planilha -Append -NoTypeInformation -Encoding UTF8

Write-Host ''
Write-Host '==============================================' -ForegroundColor Green
Write-Host " Pronto! Entregue ao funcionario ${Funcionario}:" -ForegroundColor Green
Write-Host "   ID:    $id" -ForegroundColor Green
Write-Host "   Senha: $Senha" -ForegroundColor Green
Write-Host '==============================================' -ForegroundColor Green
Write-Host "Registrado em $Planilha (guarde em local seguro: contem senhas)."
