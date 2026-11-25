<#
.SYNOPSIS
  Transforma o codigo (ja com a marca Hiperion do app dos funcionarios) na variante
  de SUPORTE: portatil, sem opcao de instalar, para acesso pontual a maquina de cliente.
.DESCRIPTION
  Roda DEPOIS que o repositorio ja esta com a marca aplicada (estado commitado no main).
  Nao e para ser commitado: o workflow de suporte aplica isto na copia da CI, compila e
  descarta. O build dos funcionarios nao e tocado.

  O que muda em relacao ao app dos funcionarios:
    - APP_NAME vira "HiperionSuporte" (pasta de config propria, nao colide com o app fixo).
    - is_disable_installation() passa a retornar true: o .exe so roda portatil, nunca instala,
      e ignora --install / --silent-install / --update.
    - Titulo visivel vira "Hiperion Suporte".

  O servidor fica fixo no publico do RustDesk, mesmo com o codigo base apontando para o
  servidor do escritorio: o cliente externo so alcanca o publico.
.EXAMPLE
  .\aplicar-suporte.ps1 -Repo .
#>
param(
    [Parameter(Mandatory)] [string]$Repo   # raiz do repositorio, com o submodulo libs/hbb_common
)

$ErrorActionPreference = 'Stop'
$Repo = (Resolve-Path $Repo).Path
$utf8 = New-Object Text.UTF8Encoding $false
$falhas = @()

# Troca a primeira ocorrencia de $Padrao; registra falha se nao achar e a mudanca ainda nao estiver feita
function Edit-Arquivo([string]$Relativo, [string]$Padrao, [string]$Novo) {
    $caminho = Join-Path $Repo $Relativo
    $texto = [IO.File]::ReadAllText($caminho)
    $regex = [regex]$Padrao
    if (-not $regex.IsMatch($texto)) {
        if (-not $texto.Contains($Novo)) { $script:falhas += "$Relativo :: $Padrao" }
        return
    }
    [IO.File]::WriteAllText($caminho, $regex.Replace($texto, $Novo.Replace('$', '$$'), 1), $utf8)
}

Write-Host "Aplicando variante de SUPORTE em $Repo"

# Nome do app (pasta de config isolada do app dos funcionarios)
$config = 'libs\hbb_common\src\config.rs'
Edit-Arquivo $config 'APP_NAME: RwLock<String> = RwLock::new\("HiperionRemoteWork"' 'APP_NAME: RwLock<String> = RwLock::new("HiperionSuporte"'

# Servidor publico do RustDesk: nao herda o servidor do escritorio que o aplicar-marca embute
Edit-Arquivo $config 'pub const RENDEZVOUS_SERVERS: &\[&str\] = &\[[^\]]*\];' 'pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];'
Edit-Arquivo $config 'pub const RS_PUB_KEY: &str = "[^"]*";' 'pub const RS_PUB_KEY: &str = "OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=";'

# So portatil: sem instalar, sem --install / --silent-install / --update
Edit-Arquivo $config 'pub fn is_disable_installation\(\) -> bool \{\s*is_some_hard_opton\("disable-installation"\)\s*\}' "pub fn is_disable_installation() -> bool {`n    true`n}"

# Titulo visivel para o cliente (o literal so aparece uma vez em cada arquivo)
Edit-Arquivo 'flutter\lib\desktop\widgets\tabbar_widget.dart' '"HiperionRemoteWork"' '"Hiperion Suporte"'
Edit-Arquivo 'flutter\windows\runner\main.cpp' 'std::wstring app_name = L"HiperionRemoteWork";' 'std::wstring app_name = L"Hiperion Suporte";'

# Tela minima: so recebe conexao (janela compacta, sem o campo de conectar) e sem configuracoes
Edit-Arquivo $config 'pub fn is_incoming_only\(\) -> bool \{\s*HARD_SETTINGS\s*\.read\(\)\s*\.unwrap\(\)\s*\.get\("conn-type"\)\s*\.map_or\(false, \|x\| x == \("incoming"\)\)\s*\}' "pub fn is_incoming_only() -> bool {`n    true`n}"
Edit-Arquivo $config 'pub fn is_disable_settings\(\) -> bool \{\s*is_some_hard_opton\("disable-settings"\)\s*\}' "pub fn is_disable_settings() -> bool {`n    true`n}"
# so senha temporaria: senha permanente bloqueada (tela, IPC e --password); no RemoteWork ela continua liberada
Edit-Arquivo $config 'pub fn is_disable_change_permanent_password\(\) -> bool \{\s*BUILTIN_SETTINGS\s*\.read\(\)\s*\.unwrap\(\)\s*\.get\(keys::OPTION_DISABLE_CHANGE_PERMANENT_PASSWORD\)\s*\.map\(\|v\| v == "Y"\)\s*\.unwrap_or\(false\)\s*\}' "pub fn is_disable_change_permanent_password() -> bool {`n        true`n    }"

$inicio = 'flutter\lib\desktop\pages\desktop_home_page.dart'
# menu de configuracoes ao lado do ID
Edit-Arquivo $inicio 'buildPopupMenu\(context\)' 'const SizedBox.shrink()'
# icone do suporte no lugar do logo "HIPERION REMOTEWORK"
Edit-Arquivo $inicio 'child: loadLogo\(\),' 'child: loadIcon(72).marginOnly(top: 20),'
# titulo e instrucao para o cliente
$tecnico = 't' + [char]0xE9 + 'cnico'
Edit-Arquivo $inicio 'translate\("Your Desktop"\)' "'Suporte Hiperion'"
Edit-Arquivo $inicio 'translate\("desk_tip"\)' "'Passe o ID e a senha abaixo para o $tecnico da Hiperion. Feche esta janela quando o atendimento terminar.'"

# Icone do suporte (aguia com fone), em todos os tamanhos que o app e o empacotador usam
Add-Type -AssemblyName System.Drawing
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
        $lado = [byte]($tamanhos[$i] % 256)
        $w.Write($lado); $w.Write($lado); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32)
        $w.Write([uint32]$pngs[$i].Length); $w.Write([uint32]$offset)
        $offset += $pngs[$i].Length
    }
    foreach ($p in $pngs) { $w.Write($p) }
    $w.Close()
}
$img = [Drawing.Image]::FromFile((Resolve-Path "$PSScriptRoot\arte\icone-suporte.png").Path)
try {
    Save-Ico $img (Join-Path $Repo 'res\icon.ico')
    Save-Ico $img (Join-Path $Repo 'res\tray-icon.ico')
    Save-Ico $img (Join-Path $Repo 'flutter\windows\runner\resources\app_icon.ico')
    Save-Png $img 512 (Join-Path $Repo 'res\icon.png')
    Save-Png $img 32 (Join-Path $Repo 'res\32x32.png')
    Save-Png $img 64 (Join-Path $Repo 'res\64x64.png')
    Save-Png $img 128 (Join-Path $Repo 'res\128x128.png')
    Save-Png $img 256 (Join-Path $Repo 'res\128x128@2x.png')
    Save-Png $img 256 (Join-Path $Repo 'flutter\assets\icon.png')
} finally {
    $img.Dispose()
}

if ($falhas) {
    Write-Warning 'Nao encontrei estes trechos (o codigo base deve ter mudado):'
    $falhas | ForEach-Object { Write-Warning "  $_" }
    exit 1
}
Write-Host 'Variante de suporte aplicada.'
