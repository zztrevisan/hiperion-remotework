#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Instala so o atualizador automatico num PC que ja tem o Hiperion.
.DESCRIPTION
  Cria a tarefa agendada que, como SYSTEM, verifica o painel ao ligar o PC e todo
  dia as 3h e instala a versao que o administrador liberou. Nao reinstala o app,
  nao mexe na senha nem na configuracao do servidor.

  Use nos PCs que ja tem o app instalado mas foram preparados antes do atualizador
  existir. Precisa de $MonitorUrl (config.ps1) e $MonitorSegredo (config.local.ps1).
.EXAMPLE
  .\instalar-atualizador.ps1
  Instala a tarefa e roda a primeira verificacao agora, mostrando o log.
.EXAMPLE
  .\instalar-atualizador.ps1 -SemRodar
  So instala a tarefa; a primeira verificacao fica para o proximo boot ou as 3h.
#>
param(
    [switch]$SemRodar
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\comum.ps1"

if (-not $MonitorUrl -or -not $MonitorSegredo) {
    throw 'Preencha $MonitorUrl no config.ps1 e $MonitorSegredo no config.local.ps1 antes de rodar.'
}
if ($MonitorSegredo -eq 'COLE_AQUI_O_MONITOR_SEGREDO') {
    throw 'O $MonitorSegredo ainda esta com o texto de exemplo. Cole o MONITOR_SEGREDO real (o mesmo do painel) no config.local.ps1 antes de rodar.'
}
if (-not (Test-Path $AppExe)) {
    throw "$NomeApp nao esta instalado neste PC ($AppExe). Este script so adiciona o atualizador a um PC que ja tem o app; use instalar-pc-empresa.ps1 ou instalar-pc-casa.ps1 para instalar o app."
}

Install-Atualizador

$tarefa = "$NomeApp Atualizacao"
$log = "$env:ProgramData\$NomeApp\atualizador\atualizador.log"

if ($SemRodar) {
    Write-Host "Tarefa '$tarefa' criada. Vai rodar ao ligar o PC e todo dia as 3h."
} else {
    Write-Host 'Rodando a primeira verificacao agora (como SYSTEM)...'
    Start-ScheduledTask -TaskName $tarefa
    $limite = (Get-Date).AddMinutes(7)
    while ((Get-ScheduledTask -TaskName $tarefa).State -eq 'Running') {
        if ((Get-Date) -gt $limite) {
            Write-Warning 'A verificacao ainda esta rodando. Veja o log mais tarde.'
            break
        }
        Start-Sleep -Seconds 5
    }
    if (Test-Path $log) {
        Write-Host ''
        Write-Host '--- atualizador.log (ultimas linhas) ---'
        Get-Content $log -Tail 20
    }
}

Write-Host ''
Write-Host '==============================================' -ForegroundColor Green
Write-Host " Atualizador instalado em $env:COMPUTERNAME." -ForegroundColor Green
Write-Host "   Painel: $($MonitorUrl.TrimEnd('/'))" -ForegroundColor Green
Write-Host "   Log:    $log" -ForegroundColor Green
Write-Host '==============================================' -ForegroundColor Green
