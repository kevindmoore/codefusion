# Stops the desktop app and the Host, starts the Host from source (and the
# phone tunnel when CODEFUSION_VPS_HOST is set), then runs the app in this
# window with `flutter run -d windows`; the Windows version of
# restart_dev.sh. Press q in the window to quit the app; the Host keeps
# running.
. "$PSScriptRoot\codefusion_common.ps1"
Import-CodeFusionEnv

Write-Host 'Stopping existing CodeFusion Desktop and Host...'
$appBinary = Join-Path $RootDir 'build\windows\x64\runner\Debug\codefusion.exe'
Get-CimInstance Win32_Process -Filter "Name = 'codefusion.exe'" |
  Where-Object { $_.ExecutablePath -eq $appBinary } |
  ForEach-Object { Stop-ProcessTree $_.ProcessId }
foreach ($p in Get-ProcessByCommandLine @('flutter_tools.snapshot run -d windows')) {
  Stop-ProcessTree $p.ProcessId
}
if (-not (Stop-CodeFusionHost)) { exit 1 }

if (-not (Start-CodeFusionHost)) { exit 1 }
Write-Host "Logs: $(Join-Path (Get-CodeFusionDataDir) 'host.log')"
if (-not $env:CODEFUSION_VPS_HOST) {
  Write-Host 'CODEFUSION_VPS_HOST not set; skipping phone tunnel.'
}

Write-Host 'Launching CodeFusion Desktop...'
Set-Location $RootDir
& (Get-FlutterPath) run -d windows
exit $LASTEXITCODE
