#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Instala so o coletor de atividade num PC da empresa que ja tem o Hiperion.
.DESCRIPTION
  Cria a tarefa que manda ao painel, uma vez por minuto, se ha acesso remoto aberto e ha quanto
  tempo o teclado e o mouse estao parados. Nao reinstala o app nem mexe na senha do PC.
  No fim, envia um registro de teste e mostra a resposta do painel.

  Precisa de $MonitorUrl (config.ps1) e $MonitorSegredo (config.local.ps1).
.EXAMPLE
  .\instalar-coletor.ps1 -Funcionario "Maria Silva"
#>
param(
    [Parameter(Mandatory)] [string]$Funcionario
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\comum.ps1"

Install-Agente $Funcionario

Write-Host 'Enviando um registro de teste...'
$pasta = "$env:ProgramData\$NomeApp\agente"
try {
    & "$pasta\agente-atividade.ps1" -UmaVez | Out-String | Write-Host
} catch {
    throw "O coletor foi instalado, mas o painel nao aceitou o registro: $($_.Exception.Message) (401 = o MonitorSegredo e diferente do painel)"
}

Write-Host '==============================================' -ForegroundColor Green
Write-Host " Coletor funcionando em $env:COMPUTERNAME ($Funcionario)." -ForegroundColor Green
Write-Host " Confira no app em Equipe > Hoje. Em Usuarios, o PC deve ser $($env:COMPUTERNAME.ToUpper())." -ForegroundColor Green
Write-Host '==============================================' -ForegroundColor Green
