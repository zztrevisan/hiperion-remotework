# Atualizador do Hiperion RemoteWork. Roda como SYSTEM ao ligar o PC e todo dia as 3h.
# Pergunta ao painel qual versao esta liberada e, se for outra, baixa, confere o tamanho e o
# SHA-256 e instala em silencio. Se alguem estiver conectado ao PC, deixa para a proxima vez.
$ErrorActionPreference = 'Stop'
$cfg = Get-Content "$PSScriptRoot\atualizador.json" -Raw | ConvertFrom-Json
$app = $cfg.app
$exe = "$env:ProgramFiles\$app\$app.exe"
$instalada = "$PSScriptRoot\instalada.txt"   # SHA-256 do ultimo instalador aplicado por aqui
$log = "$PSScriptRoot\atualizador.log"
$arquivo = "$PSScriptRoot\$app-atualizacao.exe"
$cabecalho = @{ Authorization = "Bearer $($cfg.token)" }
$pc = [uri]::EscapeDataString($cfg.pc)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Log([string]$Texto) {
    $linhas = @(if (Test-Path $log) { Get-Content $log -Tail 300 }) + "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Texto"
    Set-Content $log $linhas -Encoding UTF8
}

function Get-Instalada {
    if (Test-Path $instalada) { (Get-Content $instalada -Raw).Trim() }
}

function Send-Resultado([bool]$Ok, [string]$Mensagem) {
    $corpo = @{ sha256 = Get-Instalada; ok = $Ok; mensagem = $Mensagem } | ConvertTo-Json -Compress
    try {
        Invoke-RestMethod "$($cfg.url)/api/atualizacao/resultado?pc=$pc" -Method Post -Headers $cabecalho `
            -ContentType 'application/json' -Body $corpo -UseBasicParsing | Out-Null
    } catch {
        Write-Log "Nao consegui avisar o painel: $_"
    }
}

try {
    # logo depois de ligar, a rede pode demorar
    for ($tentativa = 1; ; $tentativa++) {
        try {
            $resposta = Invoke-RestMethod "$($cfg.url)/api/atualizacao?pc=$pc" -Headers $cabecalho -UseBasicParsing
            break
        } catch {
            if ($tentativa -ge 4) { throw }
            Start-Sleep -Seconds 30
        }
    }
    $versao = $resposta.versao
    if (-not $versao) { Send-Resultado $true 'Nenhuma versao liberada'; return }
    if ((Get-Instalada) -eq $versao.sha256) { Send-Resultado $true 'Em dia'; return }

    # o processo --cm e a janela de quem esta conectado a este PC
    $conectado = Get-CimInstance Win32_Process -Filter "Name = '$app.exe'" | Where-Object { $_.CommandLine -match '--cm' }
    if ($conectado) {
        Write-Log "Alguem conectado; $($versao.nome) fica para a proxima conferencia"
        Send-Resultado $true 'Alguem conectado, fica para a proxima conferencia'
        return
    }

    Write-Log "Baixando $($versao.nome)"
    $link = (Invoke-RestMethod "$($cfg.url)/api/atualizacao/link?pc=$pc&id=$($versao.id)" -Headers $cabecalho -UseBasicParsing).url
    Invoke-WebRequest $link -OutFile $arquivo -UseBasicParsing
    $hash = (Get-FileHash $arquivo -Algorithm SHA256).Hash.ToLower()
    if ((Get-Item $arquivo).Length -ne $versao.tamanho -or $hash -ne $versao.sha256) {
        throw 'O arquivo baixado nao confere com a versao liberada'
    }

    Write-Log "Instalando $($versao.nome)"
    $antes = if (Test-Path $exe) { (Get-Item $exe).LastWriteTimeUtc } else { [datetime]::MinValue }
    # sem -Wait: ele esperaria tambem o icone da bandeja, que o instalador deixa aberto
    (Start-Process $arquivo -ArgumentList '--silent-install' -PassThru).WaitForExit()
    # o instalador volta antes de terminar: espera o exe novo e o servico rodando
    $limite = (Get-Date).AddMinutes(5)
    while (-not ((Test-Path $exe) -and (Get-Item $exe).LastWriteTimeUtc -gt $antes -and
                 (Get-Service $app -ErrorAction SilentlyContinue).Status -eq 'Running')) {
        if ((Get-Date) -gt $limite) { throw 'A instalacao nao terminou em 5 minutos' }
        Start-Sleep -Seconds 5
    }
    Set-Content $instalada $versao.sha256
    Write-Log "Atualizado para $($versao.nome)"
    Send-Resultado $true "Atualizado para $($versao.nome)"
} catch {
    Write-Log "Erro: $_"
    Send-Resultado $false "$_"
} finally {
    Remove-Item $arquivo -Force -ErrorAction SilentlyContinue
}
