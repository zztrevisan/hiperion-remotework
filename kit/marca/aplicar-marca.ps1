<#
.SYNOPSIS
  Aplica a marca Hiperion num clone do RustDesk (fork), com servidor e chave embutidos.
.DESCRIPTION
  Altera nome do app, servidor, chave, propriedades do .exe e icones.
  Testado contra o RustDesk 1.5.1. Se o upstream mudar, o script avisa o que nao achou.
.EXAMPLE
  .\aplicar-marca.ps1 -Repo C:\dev\rustdesk
#>
param(
    [Parameter(Mandatory)] [string]$Repo,                  # clone do fork, com o submodulo libs/hbb_common
    [string]$Icone = "$PSScriptRoot\arte\icone.png",       # PNG quadrado 512x512, fundo transparente
    [string]$Logo = "$PSScriptRoot\arte\logo.png",         # PNG horizontal 300x60 da tela inicial (tema claro)
    [string]$LogoEscuro = "$PSScriptRoot\arte\logo_dark.png"  # mesma coisa para o tema escuro
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\config.ps1"
Add-Type -AssemblyName System.Drawing

if ($NomeApp -notmatch '^[A-Za-z][A-Za-z0-9]*$') { throw "NomeApp '$NomeApp' invalido: use so letras e numeros, sem espaco." }
$ServidorHost = "$ServidorHost".Trim()
$ChaveServidor = "$ChaveServidor".Trim()
$servidorPublico = $ServidorHost -eq 'PUBLICO'
if (-not $servidorPublico) {
    foreach ($valor in $ServidorHost, $ChaveServidor) {
        if (-not $valor -or $valor -eq 'COLOQUE_AQUI') { throw 'Preencha ServidorHost e ChaveServidor no config.ps1.' }
    }
    # mesma regra do Assert-Configuracao (kit/comum.ps1)
    if ($ServidorHost -notmatch '^[A-Za-z0-9.-]+(:[0-9]{1,5})?$') {
        throw "ServidorHost invalido no config.ps1: '$ServidorHost'. Use so o host ou IP, opcionalmente com :porta (sem http://)."
    }
    if ($ChaveServidor -notmatch '^[A-Za-z0-9+/]{43}=$') {
        throw 'ChaveServidor invalida no config.ps1: cole o conteudo de id_ed25519.pub (base64 de 44 caracteres terminando em =).'
    }
}

$Repo = (Resolve-Path $Repo).Path
$Icone = (Resolve-Path $Icone).Path
$utf8 = New-Object Text.UTF8Encoding $false
$falhas = @()

# Troca a primeira ocorrencia de $Padrao; registra falha se nao achar nada
function Edit-Arquivo([string]$Relativo, [string]$Padrao, [string]$Novo) {
    $caminho = Join-Path $Repo $Relativo
    $texto = [IO.File]::ReadAllText($caminho)
    $regex = [regex]$Padrao
    if (-not $regex.IsMatch($texto)) {
        # sem o trecho original e com o novo no lugar: a marca ja foi aplicada antes
        if (-not $texto.Contains($Novo)) { $script:falhas += "$Relativo :: $Padrao" }
        return
    }
    [IO.File]::WriteAllText($caminho, $regex.Replace($texto, $Novo.Replace('$', '$$'), 1), $utf8)
}

function Save-Png([Drawing.Image]$Origem, [int]$Tamanho, [string]$Destino) {
    $bmp = New-Object Drawing.Bitmap $Tamanho, $Tamanho
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.SmoothingMode = 'HighQuality'
    $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($Origem, 0, 0, $Tamanho, $Tamanho)
    $g.Dispose()
    $bmp.Save($Destino, [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

# ICO com varias resolucoes, cada uma guardada como PNG (aceito desde o Windows Vista)
function Save-Ico([Drawing.Image]$Origem, [string]$Destino) {
    $tamanhos = 16, 24, 32, 48, 64, 128, 256
    $pngs = foreach ($t in $tamanhos) {
        $tmp = [IO.Path]::GetTempFileName()
        Save-Png $Origem $t $tmp
        , [IO.File]::ReadAllBytes($tmp)
        Remove-Item $tmp
    }
    $fs = [IO.File]::Create($Destino)
    $w = New-Object IO.BinaryWriter $fs
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$tamanhos.Count)
    $offset = 6 + 16 * $tamanhos.Count
    for ($i = 0; $i -lt $tamanhos.Count; $i++) {
        $lado = [byte]($tamanhos[$i] % 256)   # 256 vira 0, como pede o formato
        $w.Write($lado); $w.Write($lado); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32)
        $w.Write([uint32]$pngs[$i].Length); $w.Write([uint32]$offset)
        $offset += $pngs[$i].Length
    }
    foreach ($p in $pngs) { $w.Write($p) }
    $w.Close()
}

Write-Host "Aplicando marca '$NomeApp' em $Repo"

# 1. Nome, servidor e chave (submodulo hbb_common)
$config = 'libs\hbb_common\src\config.rs'
Edit-Arquivo $config 'APP_NAME: RwLock<String> = RwLock::new\("[^"]*"' "APP_NAME: RwLock<String> = RwLock::new(`"$NomeApp`""
if (-not $servidorPublico) {
    Edit-Arquivo $config 'pub const RENDEZVOUS_SERVERS: &\[&str\] = &\[[^\]]*\];' "pub const RENDEZVOUS_SERVERS: &[&str] = &[`"$ServidorHost`"];"
    Edit-Arquivo $config 'pub const RS_PUB_KEY: &str = "[^"]*";' "pub const RS_PUB_KEY: &str = `"$ChaveServidor`";"
}

# 2. Propriedades do .exe
$copyright = "Copyright (c) $((Get-Date).Year) $Empresa. Baseado no RustDesk (AGPL-3.0)."
Edit-Arquivo 'Cargo.toml' 'description = "[^"]*"' "description = `"$NomeApp`""
Edit-Arquivo 'Cargo.toml' 'LegalCopyright = "[^"]*"' "LegalCopyright = `"$copyright`""
Edit-Arquivo 'Cargo.toml' 'ProductName = "[^"]*"' "ProductName = `"$NomeApp`""
Edit-Arquivo 'Cargo.toml' 'FileDescription = "[^"]*"' "FileDescription = `"$NomeApp`""

$rc = 'flutter\windows\runner\Runner.rc'
Edit-Arquivo $rc '"CompanyName", "[^"]*"' "`"CompanyName`", `"$Empresa`""
Edit-Arquivo $rc '"FileDescription", "[^"]*"' "`"FileDescription`", `"$NomeApp`""
Edit-Arquivo $rc '"LegalCopyright", "[^"]*"' "`"LegalCopyright`", `"$copyright`""
Edit-Arquivo $rc '"ProductName", "[^"]*"' "`"ProductName`", `"$NomeApp`""

# instalador (o .exe que empacota o app)
$portable = 'libs\portable\Cargo.toml'
Edit-Arquivo $portable 'description = "[^"]*"' "description = `"$NomeApp`""
Edit-Arquivo $portable 'LegalCopyright = "[^"]*"' "LegalCopyright = `"$copyright`""
Edit-Arquivo $portable 'ProductName = "[^"]*"' "ProductName = `"$NomeApp`""
Edit-Arquivo $portable 'OriginalFilename = "[^"]*"' "OriginalFilename = `"$NomeApp.exe`""
Edit-Arquivo $portable 'FileDescription = "[^"]*"' "FileDescription = `"$NomeApp`""

# o .gitignore do RustDesk ignora imagens: sem isso, ficam fora do repositorio e a compilacao quebra
$ignore = Join-Path $Repo '.gitignore'
[IO.File]::WriteAllText($ignore, ([IO.File]::ReadAllText($ignore) -replace '(?m)^\*(png|svg)\r?\n', ''), $utf8)

# o instalador copia rustdesk.exe e espera <NomeApp>.exe: so a rotina de atualizacao renomeava
$windows = 'src\platform\windows.rs'
$renomeia = 'copy_exe = format!("{}{}", copy_exe_cmd(&src_exe, &exe, &path)?, rename_exe_cmd(&src_exe, &path)?),'
if (-not [IO.File]::ReadAllText((Join-Path $Repo $windows)).Contains($renomeia)) {
    Edit-Arquivo $windows 'copy_exe = copy_exe_cmd\(&src_exe, &exe, &path\)\?,' $renomeia
}

# Sem conta, login e catalogo de enderecos: nao ha servidor de contas e o login levava ao RustDesk
Edit-Arquivo $config 'is_some_hard_opton\("disable-ab"\)' 'true'
Edit-Arquivo $config 'is_some_hard_opton\("disable-account"\)' 'true'

# Janela de saida da instalacao
Edit-Arquivo $windows '"RustDesk Output"' "`"$NomeApp`""

# Dica "configure seu proprio servidor", que abria a pagina de precos
Edit-Arquivo 'flutter\lib\desktop\pages\connection_page.dart' 'offstage: !\(!_svcStopped\.value &&\s+stateGlobal\.svcStatus\.value == SvcStatus\.ready &&\s+_svcIsUsingPublicServer\.value\),' 'offstage: true,'

# Termos da instalacao: troca o acordo e o link do RustDesk por um aviso da Hiperion
$aviso = 'Uso exclusivo de funcion' + [char]0xE1 + 'rios autorizados da Hiperion.'
Edit-Arquivo 'flutter\lib\desktop\pages\install_page.dart' "(?s)Text\(translate\('agreement_tip'\)\)\s*\.marginOnly\(bottom: em\),\s*InkWell\(.*?\]\),\s*\),\s*\),\r?\n" "Text('$aviso'),`n"

# Sobre: sem links e slogan do RustDesk. O credito e o copyright ficam, a licenca exige
$sobre = 'flutter\lib\desktop\pages\desktop_setting_page.dart'
Edit-Arquivo $sobre "(?s)InkWell\(\s*onTap: \(\) \{\s*launchUrlString\('https://rustdesk\.com/privacy\.html'\);.*?launchUrlString\('https://rustdesk\.com'\);.*?\.marginSymmetric\(vertical: 4\.0\)\),\r?\n\s*" ''
Edit-Arquivo $sobre '''[^''\r\n]*Purslane Tech Pte\. Ltd\.\\n\$license'',' ("'Hiperion RemoteWork - Copyright " + [char]0xA9 + " 2026 Guilherme Trevisan\nBaseado no RustDesk. Copyright " + [char]0xA9 + " Purslane Tech Pte. Ltd.\n`$license',")
Edit-Arquivo $sobre "(?s)\s*Text\(\s*translate\('Slogan_tip'\),.*?color: Colors\.white\),\s*\)" ''
Edit-Arquivo $sobre 'BoxDecoration\(color: Color\(0xFF2c8cff\)\)' 'BoxDecoration(color: Color(0xFF16213B))'

# tira o "Desenvolvido por RustDesk" da tela inicial; o copyright continua em Configuracoes > Sobre
Edit-Arquivo 'flutter\lib\common.dart' '(?s)Widget loadPowered\(BuildContext context\) \{.*?\r?\n\}\r?\n' "Widget loadPowered(BuildContext context) {`n  return SizedBox.shrink();`n}`n"
# titulo fixo da barra de abas
Edit-Arquivo 'flutter\lib\desktop\widgets\tabbar_widget.dart' '"(RustDesk|HiperionRemoteWork)",(\r?\n\s+style: TextStyle\(fontSize: 13\))' "`"$NomeApp`",`n                              style: TextStyle(fontSize: 13)"

# sem busca de atualizacao no RustDesk oficial: ela baixaria o RustDesk comum por cima do app
Edit-Arquivo 'src\common.rs' 'pub async fn do_check_software_update\(\) -> hbb_common::ResultType<\(\)> \{\r?\n    let \(request, url\) =' "pub async fn do_check_software_update() -> hbb_common::ResultType<()> {`n    // Hiperion: a versao nova sai do nosso repositorio; a do RustDesk oficial substituiria o app`n    if true {`n        clear_software_update_url();`n        return Ok(());`n    }`n    let (request, url) ="

# pedido de senha ao conectar: texto neutro, sem o nome do app de quem conecta
Edit-Arquivo 'src\lang\pt_BR.rs' '\("verify_rustdesk_password_tip", "[^"]*"\),' '("verify_rustdesk_password_tip", "Digite a senha que aparece na tela do outro computador"),'
Edit-Arquivo 'src\lang\en.rs' '\("verify_rustdesk_password_tip", "[^"]*"\),' '("verify_rustdesk_password_tip", "Enter the password shown on the other computer"),'

# nome usado pela janela antes da DLL responder
Edit-Arquivo 'flutter\windows\runner\main.cpp' 'std::wstring app_name = L"[^"]*";' "std::wstring app_name = L`"$NomeApp`";"

# 3. Icones
$img = [Drawing.Image]::FromFile($Icone)
try {
    Save-Ico $img (Join-Path $Repo 'res\icon.ico')
    Save-Ico $img (Join-Path $Repo 'res\tray-icon.ico')
    Save-Ico $img (Join-Path $Repo 'flutter\windows\runner\resources\app_icon.ico')
    Save-Png $img 512 (Join-Path $Repo 'res\icon.png')
    Save-Png $img 32 (Join-Path $Repo 'res\32x32.png')
    Save-Png $img 64 (Join-Path $Repo 'res\64x64.png')
    Save-Png $img 128 (Join-Path $Repo 'res\128x128.png')
    Save-Png $img 256 (Join-Path $Repo 'res\128x128@2x.png')
    # o app tenta icon.png primeiro e so cai no icon.svg se ele faltar
    Save-Png $img 256 (Join-Path $Repo 'flutter\assets\icon.png')
} finally {
    $img.Dispose()
}

# o app procura logo_light/logo_dark e cai no logo.png se nao achar
if ($Logo) {
    Copy-Item (Resolve-Path $Logo).Path (Join-Path $Repo 'flutter\assets\logo.png') -Force
}
if ($LogoEscuro) {
    Copy-Item (Resolve-Path $LogoEscuro).Path (Join-Path $Repo 'flutter\assets\logo_dark.png') -Force
}

if ($falhas) {
    Write-Warning "Nao encontrei estes trechos (o codigo do RustDesk deve ter mudado):"
    $falhas | ForEach-Object { Write-Warning "  $_" }
    exit 1
}
Write-Host 'Marca aplicada. Revise com "git diff" nos dois repositorios antes de commitar.'
