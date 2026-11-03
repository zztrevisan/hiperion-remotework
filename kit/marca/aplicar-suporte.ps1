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

  O servidor continua o mesmo do codigo base (hoje, o publico do RustDesk). Quando o servidor
  interno entrar no ar para os funcionarios, fixe aqui o servidor publico para o suporte.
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

# So portatil: sem instalar, sem --install / --silent-install / --update
Edit-Arquivo $config 'pub fn is_disable_installation\(\) -> bool \{\s*is_some_hard_opton\("disable-installation"\)\s*\}' "pub fn is_disable_installation() -> bool {`n    true`n}"

# Titulo visivel para o cliente (o literal so aparece uma vez em cada arquivo)
Edit-Arquivo 'flutter\lib\desktop\widgets\tabbar_widget.dart' '"HiperionRemoteWork"' '"Hiperion Suporte"'
Edit-Arquivo 'flutter\windows\runner\main.cpp' 'std::wstring app_name = L"HiperionRemoteWork";' 'std::wstring app_name = L"Hiperion Suporte";'

if ($falhas) {
    Write-Warning 'Nao encontrei estes trechos (o codigo base deve ter mudado):'
    $falhas | ForEach-Object { Write-Warning "  $_" }
    exit 1
}
Write-Host 'Variante de suporte aplicada.'
