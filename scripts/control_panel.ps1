# Opens the CodeFusion Control Panel (apps\control_panel); the Windows
# version of control_panel.sh.
#
#   scripts\control_panel.ps1           # open it, building first if needed
#   scripts\control_panel.ps1 -Build    # rebuild, then open
#
# It only opens the panel window. It never starts or stops the Host or the
# app; that is what the panel's buttons do.
param([switch]$Build)

. "$PSScriptRoot\codefusion_common.ps1"

$PanelDir = Join-Path $RootDir 'apps\control_panel'
$Exe = Join-Path $PanelDir 'build\windows\x64\runner\Release\codefusion_control.exe'

# True when any source file is newer than the built panel.
function Test-Stale {
  $built = (Get-Item $Exe).LastWriteTime
  $sources = @(
    Get-ChildItem -Recurse -File (Join-Path $PanelDir 'lib')
    Get-ChildItem -Recurse -File (Join-Path $PanelDir 'windows\runner')
    Get-Item (Join-Path $PanelDir 'pubspec.yaml')
  )
  return [bool]($sources | Where-Object { $_.LastWriteTime -gt $built } | Select-Object -First 1)
}

if ($Build -or -not (Test-Path $Exe) -or (Test-Stale)) {
  Write-Host 'Building the Control Panel...'
  Push-Location $PanelDir
  & (Get-FlutterPath) build windows
  $code = $LASTEXITCODE
  Pop-Location
  if ($code -ne 0) { Write-Host 'Build failed.'; exit 1 }
}

$running = Get-CimInstance Win32_Process -Filter "Name = 'codefusion_control.exe'" |
  Where-Object { $_.ExecutablePath -eq $Exe }
if ($running) {
  Write-Host 'The Control Panel is already open.'
  exit 0
}
Start-Process -FilePath $Exe -WorkingDirectory (Split-Path $Exe)
