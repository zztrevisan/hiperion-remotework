<#
.SYNOPSIS
  Agente de atividade do Hiperion RemoteWork (roda no PC da empresa, na sessao do usuario).
.DESCRIPTION
  A cada minuto envia ao painel so duas informacoes:
    - se ha um acesso remoto aberto neste PC;
    - quantos segundos desde o ultimo uso de teclado ou mouse.
  Nao captura tela, teclas, sites nem arquivos.
  Instalado pelo instalar-pc-empresa.ps1 como tarefa agendada no logon.
#>
param(
    [string]$Config = "$PSScriptRoot\agente.json",
    [switch]$UmaVez     # envia um sinal, mostra o resultado e sai (para teste)
)

$ErrorActionPreference = 'Stop'
$cfg = Get-Content $Config -Raw | ConvertFrom-Json

# um agente por sessao, mesmo se a tarefa disparar duas vezes. O teste (-UmaVez) fica fora:
# se ele pegasse a vez, o agente da tarefa sairia e o PC ficaria sem coleta ate o proximo logon
if (-not $UmaVez) {
    $criado = $false
    $mutex = New-Object Threading.Mutex($true, "Local\HiperionRemoteWorkAgente", [ref]$criado)
    if (-not $criado) { exit }
}

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class HiperionOcioso {
    [StructLayout(LayoutKind.Sequential)]
    struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
    [DllImport("user32.dll")]
    static extern bool GetLastInputInfo(ref LASTINPUTINFO info);
    // segundos desde o ultimo teclado/mouse, local ou vindo do acesso remoto
    public static uint Segundos() {
        var info = new LASTINPUTINFO();
        info.cbSize = (uint)Marshal.SizeOf(info);
        if (!GetLastInputInfo(ref info)) return 0;
        return unchecked((uint)Environment.TickCount - info.dwTime) / 1000;
    }
}
'@

# Com uma sessao aberta, o app inicia o gerenciador de conexao ("<app>.exe --cm") nesta sessao
function Test-AcessoRemoto {
    $sessao = (Get-Process -Id $PID).SessionId
    $procs = Get-CimInstance Win32_Process -Filter "Name = '$($cfg.app).exe'" -ErrorAction SilentlyContinue
    [bool]($procs | Where-Object { $_.SessionId -eq $sessao -and $_.CommandLine -match '\s--cm(\s|$)' })
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$cabecalho = @{ Authorization = "Bearer $($cfg.token)" }

# so as mudancas (comecou a falhar, voltou a enviar), para o arquivo nao crescer a cada minuto
$registro = "$env:LOCALAPPDATA\$($cfg.app)\agente.log"
New-Item -ItemType Directory -Force (Split-Path $registro) | Out-Null
function Write-Registro([string]$Texto) {
    Add-Content $registro "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Texto" -Encoding UTF8 -ErrorAction SilentlyContinue
}
$situacao = ''

while ($true) {
    $corpo = @{
        pc          = $cfg.pc
        funcionario = $cfg.funcionario
        conectado   = Test-AcessoRemoto
        ocioso      = [HiperionOcioso]::Segundos()
    }
    try {
        # em bytes: com texto, o PowerShell 5.1 manda em ISO-8859-1 e os acentos do nome se perdem
        $bytes = [Text.Encoding]::UTF8.GetBytes(($corpo | ConvertTo-Json -Compress))
        $r = Invoke-RestMethod "$($cfg.url)/api/sinal" -Method Post -Headers $cabecalho `
            -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 15
        if ($situacao -ne 'ok') { Write-Registro "Enviando para $($cfg.url) como $($cfg.pc)."; $situacao = 'ok' }
        if ($UmaVez) { $corpo; "Painel respondeu: $($r.status)"; break }
    } catch {
        # sem internet ou painel fora do ar: tenta de novo no proximo minuto
        if ($UmaVez) { $corpo; throw }
        $falha = "Falha ao enviar: $($_.Exception.Message)"
        if ($situacao -ne $falha) { Write-Registro $falha; $situacao = $falha }
    }
    Start-Sleep -Seconds 60
}
