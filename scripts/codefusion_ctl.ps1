# Starts and stops the CodeFusion Host (the "server") and the desktop app
# while developing on Windows; the Windows version of codefusion_ctl.sh.
#
#   scripts\codefusion_ctl.ps1 start          # Host, then the app
#   scripts\codefusion_ctl.ps1 stop           # app and Host
#   scripts\codefusion_ctl.ps1 server-start   # start only the Host
#   scripts\codefusion_ctl.ps1 server-stop    # stop only the Host
#   scripts\codefusion_ctl.ps1 server-restart # restart only the Host (alias: server)
#   scripts\codefusion_ctl.ps1 app-start      # start only the app
#   scripts\codefusion_ctl.ps1 app-stop       # stop only the app
#   scripts\codefusion_ctl.ps1 app-restart    # restart only the app (alias: app)
#   scripts\codefusion_ctl.ps1 status         # prints: server=up|down app=up|down|starting
#
# The Host runs from source (dart run), so Host changes take effect on
# restart. The app runs with `flutter run -d windows`; its output goes to
# %USERPROFILE%\.codefusion\app.log and the Host's to host.log there.
param([Parameter(Position = 0)][string]$Command)

. "$PSScriptRoot\codefusion_common.ps1"
Import-CodeFusionEnv

$LogDir = Get-CodeFusionDataDir
$AppBinary = Join-Path $RootDir 'build\windows\x64\runner\Debug\codefusion.exe'
$AppPidFile = Join-Path $LogDir 'app_flutter_run.pid'

function Get-AppProcess {
  Get-CimInstance Win32_Process -Filter "Name = 'codefusion.exe'" |
    Where-Object { $_.ExecutablePath -eq $AppBinary }
}

function Test-AppUp { return [bool](Get-AppProcess) }

function Test-AppStarting {
  if (-not (Test-Path $AppPidFile)) { return $false }
  $id = [int](Get-Content $AppPidFile -Raw).Trim()
  return [bool](Get-Process -Id $id -ErrorAction SilentlyContinue)
}

function Stop-App {
  Write-Host 'Stopping the app...'
  if (Test-Path $AppPidFile) {
    # `flutter run` and the app it started.
    Stop-ProcessTree ([int](Get-Content $AppPidFile -Raw).Trim())
    Remove-Item -Force $AppPidFile
  }
  foreach ($p in Get-AppProcess) { Stop-ProcessTree $p.ProcessId }
  if (-not (Wait-Until { -not (Test-AppUp) } 20 250)) {
    Write-Host 'The app is still running.'
    return $false
  }
  Write-Host 'App stopped.'
  return $true
}

function Start-App {
  if (Test-AppUp) { Write-Host 'The app is already running.'; return $true }
  if (Test-AppStarting) { Write-Host 'The app is already starting.'; return $true }
  Write-Host 'Starting the app (building first can take a minute)...'
  $proc = Start-Process -FilePath (Get-FlutterPath) -ArgumentList 'run', '-d', 'windows' `
    -WorkingDirectory $RootDir -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $LogDir 'app.log') `
    -RedirectStandardError (Join-Path $LogDir 'app.err.log')
  Set-Content -Path $AppPidFile -Value $proc.Id
  Write-Host "App is starting. Output: $(Join-Path $LogDir 'app.log')"
  return $true
}

function Get-Status {
  $s = if (Test-HostUp) { 'up' } else { 'down' }
  $a = if (Test-AppUp) { 'up' } elseif (Test-AppStarting) { 'starting' } else { 'down' }
  Write-Host "server=$s app=$a"
  return $true
}

$ok = switch ($Command) {
  'start' { (Start-CodeFusionHost) -and (Start-App) }
  'stop' { $app = Stop-App; $server = Stop-CodeFusionHost; $app -and $server }
  'server-start' { Start-CodeFusionHost }
  'server-stop' { Stop-CodeFusionHost }
  { $_ -in 'server-restart', 'server' } { (Stop-CodeFusionHost) -and (Start-CodeFusionHost) }
  'app-start' { Start-App }
  'app-stop' { Stop-App }
  { $_ -in 'app-restart', 'app' } { (Stop-App) -and (Start-App) }
  'status' { Get-Status }
  default {
    Write-Host "usage: $($MyInvocation.MyCommand.Name) start|stop|server-start|server-stop|server-restart|app-start|app-stop|app-restart|status"
    exit 2
  }
}
if (-not $ok) { exit 1 }
