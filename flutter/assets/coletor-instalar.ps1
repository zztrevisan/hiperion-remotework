<#
  Liga (ou desliga) o coletor de atividade neste PC. Aberto pelo app, como administrador,
  quando o Admin toca em "Monitorar este PC". Usa so o que ja vem no Windows.
#>
param(
    [string]$Dados,      # JSON em base64: url, token, pc, funcionario, app
    [string]$App,        # com -Remover
    [switch]$Remover
)

$ErrorActionPreference = 'Stop'
try {
    if ($Remover) {
        Get-ScheduledTask -TaskName "$App Atividade" -ErrorAction SilentlyContinue | ForEach-Object {
            $_ | Stop-ScheduledTask
            $_ | Unregister-ScheduledTask -Confirm:$false
        }
        Remove-Item "$env:ProgramData\$App\agente\agente.json" -ErrorAction SilentlyContinue
        exit 0
    }

    $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Dados))
    $cfg = $json | ConvertFrom-Json
    $pasta = "$env:ProgramData\$($cfg.app)\agente"
    New-Item -ItemType Directory -Force $pasta | Out-Null
    Set-Content "$pasta\agente.json" $json -Encoding UTF8

    $tarefa = "$($cfg.app) Atividade"
    Get-ScheduledTask -TaskName $tarefa -ErrorAction SilentlyContinue | Stop-ScheduledTask
    # o agente fica na pasta do app: atualizar o app atualiza o agente
    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSScriptRoot\coletor-agente.ps1`" -Config `"$pasta\agente.json`""
    $ajustes = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    # roda na sessao de quem fizer logon (S-1-5-32-545 = grupo Usuarios, em qualquer idioma)
    Register-ScheduledTask -TaskName $tarefa -Action $acao -Trigger (New-ScheduledTaskTrigger -AtLogOn) `
        -Principal (New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited) -Settings $ajustes -Force | Out-Null
    Start-ScheduledTask -TaskName $tarefa
} catch {
    Write-Error $_ -ErrorAction Continue
    exit 1
}
