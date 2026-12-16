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
        # sem -Wait: ele esperaria tambem o icone da bandeja, que o instalador deixa aberto
        (Start-Process $exe -ArgumentList '--silent-install' -PassThru).WaitForExit()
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

# Agente de atividade (coletor): tarefa que roda na sessao de quem fizer logon neste PC
function Install-Agente([string]$Funcionario) {
    if (-not $MonitorUrl -or -not $MonitorSegredo) { throw 'Preencha $MonitorUrl no config.ps1 e $MonitorSegredo no config.local.ps1 (o mesmo do painel).' }
    if ($MonitorSegredo -eq 'COLE_AQUI_O_MONITOR_SEGREDO') {
        throw 'O $MonitorSegredo ainda esta com o texto de exemplo. Cole o MONITOR_SEGREDO real (o mesmo do painel) no config.local.ps1.'
    }
    Write-Host 'Instalando o agente de atividade...'
    $pasta = "$env:ProgramData\$NomeApp\agente"
    New-Item -ItemType Directory -Force $pasta | Out-Null
    Copy-Item "$PSScriptRoot\agente\agente-atividade.ps1" $pasta -Force

    # token so deste PC: HMAC(segredo, nome do PC), o mesmo calculo do servidor
    $hmac = New-Object Security.Cryptography.HMACSHA256 (,[Text.Encoding]::UTF8.GetBytes($MonitorSegredo))
    $token = -join ($hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes($env:COMPUTERNAME.ToLower())) | ForEach-Object { $_.ToString('x2') })
    @{ url = $MonitorUrl.TrimEnd('/'); token = $token; pc = $env:COMPUTERNAME; funcionario = $Funcionario; app = $NomeApp } |
        ConvertTo-Json | Set-Content "$pasta\agente.json" -Encoding UTF8

    # roda na sessao de quem fizer logon (S-1-5-32-545 = grupo Usuarios, em qualquer idioma)
    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$pasta\agente-atividade.ps1`""
    $config = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName "$NomeApp Atividade" -Action $acao -Trigger (New-ScheduledTaskTrigger -AtLogOn) `
        -Principal (New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited) -Settings $config -Force | Out-Null
    Start-ScheduledTask -TaskName "$NomeApp Atividade"
}

# Atualizador: tarefa do Windows que roda como SYSTEM ao ligar o PC e todo dia as 3h e instala
# a versao liberada no painel. Fica fora do app: nada aparece para o usuario.
function Install-Atualizador {
    if (-not $MonitorUrl -or -not $MonitorSegredo) {
        Write-Warning 'Sem MonitorUrl e MonitorSegredo no config: este PC nao vai receber atualizacoes automaticas.'
        return
    }
    if ($MonitorSegredo -eq 'COLE_AQUI_O_MONITOR_SEGREDO') {
        throw 'O $MonitorSegredo ainda esta com o texto de exemplo. Cole o MONITOR_SEGREDO real (o mesmo do painel) no config.local.ps1.'
    }
    Write-Host 'Instalando o atualizador...'
    $pasta = "$env:ProgramData\$NomeApp\atualizador"
    # quem nao e administrador pode criar estas pastas antes e, como dono, trocar o script que roda como SYSTEM
    foreach ($c in "$env:ProgramData\$NomeApp", $pasta) {
        if (-not (Test-Path -LiteralPath $c)) { continue }
        $item = Get-Item -LiteralPath $c -Force
        $dono = (Get-Acl -LiteralPath $c).GetOwner([Security.Principal.SecurityIdentifier]).Value
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $dono -notin 'S-1-5-18', 'S-1-5-32-544') {
            throw "A pasta $c foi criada por alguem que nao e administrador. Apague a pasta e rode de novo."
        }
    }
    New-Item -ItemType Directory -Force $pasta | Out-Null
    foreach ($c in "$env:ProgramData\$NomeApp", $pasta) { icacls $c /setowner '*S-1-5-32-544' | Out-Null }
    # o script roda como SYSTEM: so o sistema e os administradores mexem nesta pasta
    icacls $pasta /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    Copy-Item "$PSScriptRoot\agente\atualizador.ps1" $pasta -Force

    # token so do atualizador deste PC: HMAC(segredo, "atualizacao|" + nome do PC), o mesmo calculo do painel
    $hmac = New-Object Security.Cryptography.HMACSHA256 (,[Text.Encoding]::UTF8.GetBytes($MonitorSegredo))
    $token = -join ($hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes("atualizacao|$($env:COMPUTERNAME.ToLower())")) | ForEach-Object { $_.ToString('x2') })
    @{ url = $MonitorUrl.TrimEnd('/'); token = $token; pc = $env:COMPUTERNAME; app = $NomeApp } |
        ConvertTo-Json | Set-Content "$pasta\atualizador.json" -Encoding UTF8

    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$pasta\atualizador.ps1`""
    $aoLigar = New-ScheduledTaskTrigger -AtStartup
    $aoLigar.Delay = 'PT2M'
    $madrugada = New-ScheduledTaskTrigger -Daily -At '03:00'
    $config = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 1) -MultipleInstances IgnoreNew `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    Register-ScheduledTask -TaskName "$NomeApp Atualizacao" -Action $acao -Trigger $aoLigar, $madrugada `
        -Principal (New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest) `
        -Settings $config -Force | Out-Null
}
