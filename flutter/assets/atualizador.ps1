<#
  Atualizador do Hiperion RemoteWork. Vai dentro do app e usa so o que ja vem no Windows.
  -Registrar: chamado pelo instalador do app; cria a tarefa que roda como sistema.
  Sem parametro: e a propria tarefa. Roda quando a pessoa clica em Atualizar (mesmo sem ser
  administradora do PC), ao ligar o PC e todo dia as 3h. So instala o arquivo que o painel diz
  que esta liberado, conferindo o SHA-256.
#>
param([switch]$Registrar)

$ErrorActionPreference = 'Stop'
$Painel = 'https://hiperion-remotework-painel.vercel.app'
$raiz = (Get-Item "$PSScriptRoot\..\..\..").FullName
$app = Split-Path $raiz -Leaf
$exe = "$raiz\$app.exe"
$pasta = "$env:ProgramData\$app\atualizador"
$tarefa = "$app Atualizador"

# Quem nao e administrador consegue criar estas pastas antes da instalacao e ficar como dono delas.
# O dono pode mudar as permissoes e trocar o que a tarefa do sistema executa: entao o atualizador nao roda.
function Test-PastaSegura {
    $itens = @("$env:ProgramData\$app", $pasta, "$pasta\pedido")
    if (Test-Path -LiteralPath $pasta) { $itens += Get-ChildItem -LiteralPath $pasta -Force | Where-Object Name -ne 'pedido' | ForEach-Object FullName }
    foreach ($c in $itens) {
        if (-not (Test-Path -LiteralPath $c)) { continue }
        try {
            if ((Get-Item -LiteralPath $c -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
            $dono = (Get-Acl -LiteralPath $c).GetOwner([Security.Principal.SecurityIdentifier]).Value
        } catch { return $false }
        if ($dono -notin 'S-1-5-18', 'S-1-5-32-544') { return $false }
    }
    $true
}

if ($Registrar) {
    if (-not (Test-PastaSegura)) {
        Get-ScheduledTask -TaskName $tarefa -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false
        Write-Error "A pasta $pasta foi criada por alguem que nao e administrador. Apague a pasta e instale de novo."
        exit 1
    }
    New-Item -ItemType Directory -Force "$pasta\pedido" | Out-Null
    foreach ($p in "$env:ProgramData\$app", $pasta, "$pasta\pedido") { icacls $p /setowner '*S-1-5-32-544' | Out-Null }
    # a tarefa roda como sistema: as pessoas so leem a pasta, e so escrevem em "pedido"
    icacls $pasta /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    icacls "$pasta\pedido" /grant:r '*S-1-5-32-545:(OI)(CI)M' | Out-Null
    # durante uma atualizacao e a propria tarefa que instala: ela ja esta registrada
    $atual = Get-ScheduledTask -TaskName $tarefa -ErrorAction SilentlyContinue
    if ($atual -and $atual.State -eq 'Running') { exit 0 }
    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $aoLigar = New-ScheduledTaskTrigger -AtStartup
    $aoLigar.Delay = 'PT2M'
    $ajustes = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 1) -MultipleInstances IgnoreNew `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    Register-ScheduledTask -TaskName $tarefa -Action $acao -Trigger $aoLigar, (New-ScheduledTaskTrigger -Daily -At '03:00') `
        -Principal (New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest) `
        -Settings $ajustes -Force | Out-Null
    # qualquer usuario do PC pode mandar rodar, mas nao mudar a tarefa
    $servico = New-Object -ComObject Schedule.Service
    $servico.Connect()
    $servico.GetFolder('\').GetTask($tarefa).SetSecurityDescriptor('D:(A;;FA;;;BA)(A;;FA;;;SY)(A;;GRGX;;;BU)', 0)
    exit 0
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue' # a barra de progresso deixa o download muito lento
$baixado = "$pasta\$app-atualizacao.exe"
$pedido = "$pasta\pedido\link.txt"

function Get-Numero {
    try { [int](Get-Content "$PSScriptRoot\hiperion-build.txt" -Raw).Trim() } catch { 0 }
}

function Set-Estado([string]$Etapa, [string]$Mensagem) {
    $json = @{ etapa = $Etapa; mensagem = $Mensagem; numero = Get-Numero
               quando = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText("$pasta\estado.json", $json)
    Add-Content "$pasta\atualizador.log" "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ${Etapa}: $Mensagem" -Encoding UTF8
}

if (-not (Test-PastaSegura)) { exit 1 }

try {
    $link = ''
    if (Test-Path $pedido) {
        $link = "$(Get-Content $pedido -TotalCount 1)".Trim()
        Remove-Item $pedido -Force
        # qualquer usuario do PC escreve o pedido: um caminho de rede faria o sistema se identificar nele
        if ($link -notmatch '^https://') { $link = '' }
    }
    $versao = (Invoke-RestMethod "$Painel/api/app/versao" -UseBasicParsing -TimeoutSec 30).versao
    if (-not $versao -or $versao.numero -le (Get-Numero)) { Set-Estado 'pronto' 'Este PC ja esta na versao liberada.'; exit 0 }

    # o processo --cm e a janela de quem esta conectado a este PC
    if (Get-CimInstance Win32_Process -Filter "Name = '$app.exe'" | Where-Object { $_.CommandLine -match '\s--cm(\s|$)' }) {
        Set-Estado 'erro' 'Ha alguem conectado a este PC. Tente de novo quando a pessoa sair.'
        exit 0
    }
    if (-not $link) {
        # sem clique (PC ligando ou 3h): so os PCs com o coletor tem como pedir o arquivo sozinhos
        $agente = "$env:ProgramData\$app\agente\agente.json"
        if (-not (Test-Path $agente)) { exit 0 }
        $cfg = Get-Content $agente -Raw -Encoding UTF8 | ConvertFrom-Json
        $link = (Invoke-RestMethod "$Painel/api/app/link?id=$($versao.id)&pc=$([uri]::EscapeDataString($cfg.pc))" `
            -Headers @{ Authorization = "Bearer $($cfg.token)" } -UseBasicParsing -TimeoutSec 30).url
    }

    Set-Estado 'baixando' $versao.nome
    Invoke-WebRequest $link -OutFile $baixado -UseBasicParsing
    if ((Get-FileHash $baixado -Algorithm SHA256).Hash -ne $versao.sha256) { throw 'O arquivo baixado nao e o da versao liberada.' }

    Set-Estado 'instalando' $versao.nome
    # sem -Wait: ele esperaria tambem o icone da bandeja, que o instalador deixa aberto
    (Start-Process $baixado -ArgumentList '--silent-install' -PassThru).WaitForExit()
    # o instalador volta antes de terminar: espera os arquivos novos e o servico rodando
    $limite = (Get-Date).AddMinutes(5)
    while (-not ((Get-Numero) -eq $versao.numero -and (Test-Path $exe) -and
                 (Get-Service $app -ErrorAction SilentlyContinue).Status -eq 'Running')) {
        if ((Get-Date) -gt $limite) { throw 'A instalacao nao terminou em 5 minutos.' }
        Start-Sleep -Seconds 3
    }
    # o instalador, rodando como sistema, abre o icone da bandeja onde ninguem ve, e o app deixa de abrir o dele
    Start-Sleep -Seconds 3
    Get-CimInstance Win32_Process -Filter "Name = '$app.exe' AND SessionId = 0" |
        Where-Object { $_.CommandLine -match '\s--tray(\s|$)' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Set-Estado 'pronto' "Atualizado para $($versao.nome)"
} catch {
    Set-Estado 'erro' "$($_.Exception.Message)"
} finally {
    Remove-Item $baixado -Force -ErrorAction SilentlyContinue
}
