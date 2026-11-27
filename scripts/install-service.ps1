# Instala o servidor como serviço, sem console. Execute como Administrador.
# O diretório de instalação precisa conter runtime/, server/ e web/out/.
# Ex.: .\scripts\install-service.ps1 -InstallDir "$env:LOCALAPPDATA\Programs\Telao"
# Para remover apenas o serviço: acrescente -Remove (mantém dados e configuração).
param(
  [string]$InstallDir = (Split-Path -Parent $PSScriptRoot),
  [switch]$Remove
)
$ErrorActionPreference = 'Stop'
$InstallDir = (Resolve-Path -LiteralPath $InstallDir).Path
$sourceRoot = Split-Path -Parent $PSScriptRoot
$serviceDir = Join-Path $InstallDir 'service'
$wrapper = Join-Path $serviceDir 'TelaoService.exe'
function Check-Exit($operation) {
  if ($LASTEXITCODE -ne 0) { throw "$operation falhou (código $LASTEXITCODE)." }
}
if ($Remove) {
  if (Get-Service Telao -ErrorAction SilentlyContinue) {
    & $wrapper stop
    Check-Exit 'Parar serviço'
    & $wrapper uninstall
    Check-Exit 'Remover serviço'
  }
  Write-Host 'Serviço removido. Os arquivos, salas e configuração foram mantidos.'
  return
}
foreach ($file in @('runtime\node.exe', 'runtime\cloudflared.exe', 'server\src\index.js', 'web\out\index.html')) {
  if (-not (Test-Path -LiteralPath (Join-Path $InstallDir $file))) { throw "Arquivo necessário ausente: $file" }
}
if (-not (Select-String -LiteralPath (Join-Path $InstallDir 'server\src\index.js') -SimpleMatch 'TELAO_SERVICE' -Quiet)) {
  throw 'Atualize server/src/index.js para a versão com suporte a TELAO_SERVICE antes de instalar.'
}
if (Get-Service Telao -ErrorAction SilentlyContinue) { throw 'O serviço Telao já está instalado. Use Restart-Service Telao para reiniciar.' }
New-Item -ItemType Directory -Force -Path $serviceDir, (Join-Path $serviceDir 'logs'), (Join-Path $InstallDir 'server\.data') | Out-Null
Copy-Item -LiteralPath (Join-Path $sourceRoot 'launcher\TelaoService.xml') -Destination (Join-Path $serviceDir 'TelaoService.xml')
# A dependência garante que o túnel de mídia esteja ativo antes de iniciar o servidor.
if (Get-Service playitd -ErrorAction SilentlyContinue) {
  $xmlPath = Join-Path $serviceDir 'TelaoService.xml'
  $xmlText = [IO.File]::ReadAllText($xmlPath).Replace('</service>', '  <depend>playitd</depend>' + "`r`n</service>")
  [IO.File]::WriteAllText($xmlPath, $xmlText, [Text.UTF8Encoding]::new($false))
}
if (-not (Test-Path -LiteralPath $wrapper)) {
  # Versão estável, obtida exclusivamente do repositório oficial.
  Invoke-WebRequest 'https://github.com/winsw/winsw/releases/download/v2.12.0/WinSW.NET461.exe' -OutFile $wrapper
}
# LocalService lê a instalação e escreve apenas nos dados e logs.
& icacls.exe $InstallDir /grant '*S-1-5-19:(OI)(CI)RX' /Q
Check-Exit 'Permissão de leitura'
& icacls.exe (Join-Path $InstallDir 'server\.data') /grant '*S-1-5-19:(OI)(CI)M' /T /Q
Check-Exit 'Permissão dos dados'
& icacls.exe (Join-Path $serviceDir 'logs') /grant '*S-1-5-19:(OI)(CI)M' /T /Q
Check-Exit 'Permissão dos logs'
& $wrapper install
Check-Exit 'Instalar serviço'
# O lançador antigo reinicia o Node: pare primeiro o lançador, depois seu servidor.
# Não encerra o cloudflared existente, para preservar o link HTTPS na migração.
$launcherPath = Join-Path $InstallDir 'Telao.exe'
$nodePath = Join-Path $InstallDir 'runtime\node.exe'
Get-CimInstance Win32_Process -Filter "Name='Telao.exe'" |
  Where-Object { $_.ExecutablePath -eq $launcherPath } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Get-CimInstance Win32_Process -Filter "Name='node.exe'" |
  Where-Object { $_.ExecutablePath -eq $nodePath -and $_.CommandLine -match 'src[/\\]index\.js' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
try {
  & $wrapper start
  Check-Exit 'Iniciar serviço'
  $service = Get-Service Telao
  $service.WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
} catch {
  Write-Warning 'Confira service/logs. Para voltar ao modo console, remova o serviço e abra Telao.exe.'
  throw
}
Write-Host 'Telão instalado como serviço automático. Painel: http://localhost:3002'
Write-Host "Logs: $serviceDir\logs"
