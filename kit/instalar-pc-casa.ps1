#Requires -RunAsAdministrator
# Instala o app no PC de casa do funcionario, ja apontando para o servidor da Hiperion.
# Com MonitorUrl e MonitorSegredo no config, instala tambem o atualizador automatico.
param([string]$Instalador)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\comum.ps1"

try {
    Assert-Configuracao
    Install-App $Instalador
    Install-Atualizador
    Write-Host ''
    Write-Host "Pronto! Abra o $NomeApp pelo menu Iniciar e digite o ID do seu PC da empresa." -ForegroundColor Green
} catch {
    Write-Host "Deu erro: $_" -ForegroundColor Red
    Write-Host 'Mande um print desta tela para o suporte da Hiperion.'
}
Read-Host 'Pressione Enter para fechar'
