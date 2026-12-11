# Helpers shared by the Windows scripts in this folder; dot-source it:
#
#   . "$PSScriptRoot\codefusion_common.ps1"
#
# Windows PowerShell 5.1 and PowerShell 7 both work.

$RootDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# Loads KEY=value lines from the checkout's .env into this process's
# environment, like `set -a; source .env` in the macOS scripts.
function Import-CodeFusionEnv {
  $path = Join-Path $RootDir '.env'
  if (-not (Test-Path $path)) { return }
  foreach ($line in Get-Content $path) {
    if ($line -match '^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
      $value = $Matches[2]
      if ($value -match '^"(.*)"$' -or $value -match "^'(.*)'$") { $value = $Matches[1] }
      Set-Item -Path "env:$($Matches[1])" -Value $value
    }
  }
}

# Where the Host keeps its data and logs: %USERPROFILE%\.codefusion, or
# CODEFUSION_DATA_DIR (the Host uses the same rule).
function Get-CodeFusionDataDir {
  $dir = $env:CODEFUSION_DATA_DIR
  if (-not $dir) { $dir = Join-Path $env:USERPROFILE '.codefusion' }
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  return $dir
}

function Get-HostPort {
  if ($env:CODEFUSION_HOST_PORT) { return [int]$env:CODEFUSION_HOST_PORT }
  return 7420
}

function Test-HostUp([int]$Port = (Get-HostPort)) {
  try {
    $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 2 -Uri "http://127.0.0.1:$Port/health"
    return $r.StatusCode -eq 200
  } catch {
    return $false
  }
}

# flutter.bat on PATH; the Dart that comes with it.
function Get-FlutterPath {
  $flutter = Get-Command flutter -ErrorAction SilentlyContinue
  if (-not $flutter) { throw 'Flutter was not found on PATH.' }
  return $flutter.Source
}

function Get-FlutterDart {
  $dart = Join-Path (Split-Path (Get-FlutterPath)) 'cache\dart-sdk\bin\dart.exe'
  if (-not (Test-Path $dart)) {
    throw "The Flutter SDK's Dart executable was not found: $dart (run 'flutter --version' once)."
  }
  return $dart
}

# Processes whose command line contains any of $Patterns (this script's own
# process excluded). Both slash directions are tried.
function Get-ProcessByCommandLine([string[]]$Patterns) {
  $all = @()
  foreach ($p in $Patterns) {
    $all += $p
    $all += $p.Replace('/', '\')
  }
  Get-CimInstance Win32_Process | Where-Object {
    $cl = $_.CommandLine
    $_.ProcessId -ne $PID -and $cl -and ($all | Where-Object { $cl.Contains($_) })
  }
}

# Ends a process and everything it started (Windows doesn't end children
# with their parent).
function Stop-ProcessTree([int]$Id) {
  & taskkill.exe /PID $Id /T /F 2>&1 | Out-Null
}

function Get-PortListeners([int]$Port) {
  Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue |
    Select-Object -ExpandProperty OwningProcess -Unique |
    Where-Object { $_ -ne 0 }
}

# Keeps a log bounded: past 5 MB it moves to <name>.1.
function Invoke-LogRotation([string]$Path) {
  if ((Test-Path $Path) -and (Get-Item $Path).Length -ge 5MB) {
    Move-Item -Force $Path "$Path.1"
  }
}

function Wait-Until([scriptblock]$Condition, [int]$Tries, [int]$DelayMs) {
  for ($i = 0; $i -lt $Tries; $i++) {
    if (& $Condition) { return $true }
    Start-Sleep -Milliseconds $DelayMs
  }
  return [bool](& $Condition)
}

$HostPatterns = @(
  'bin/codefusion_host.dart',
  # The app's built-in Host.
  'CodeFusionHost/bin/codefusion_host'
)
$TunnelPattern = 'scripts/start_tunnel.ps1'

# Stops only the Host on this script's port (and its tunnel), so stopping a
# second Host on another port leaves the main one running.
function Stop-CodeFusionHost {
  Write-Host 'Stopping the Host...'
  $port = Get-HostPort
  foreach ($p in Get-ProcessByCommandLine @($TunnelPattern)) {
    if ($p.CommandLine -match "-LocalPort $port(\s|$)") { Stop-ProcessTree $p.ProcessId }
  }
  foreach ($id in Get-PortListeners $port) {
    # `dart run` starts the Host as a child; stop the launcher with it.
    $parent = (Get-CimInstance Win32_Process -Filter "ProcessId = $id").ParentProcessId
    $launcher = Get-CimInstance Win32_Process -Filter "ProcessId = $parent" -ErrorAction SilentlyContinue
    if ($launcher -and ($HostPatterns | Where-Object { $launcher.CommandLine -and $launcher.CommandLine.Contains($_) })) {
      Stop-ProcessTree $parent
    }
    Stop-ProcessTree $id
  }
  if (-not (Wait-Until { -not (Test-HostUp $port) } 20 250)) {
    Write-Host "The Host is still answering on port $port."
    return $false
  }
  Write-Host 'Host stopped.'
  return $true
}

# Starts the Host from source in the background. It keeps running when this
# window closes. Its own log is host.log; anything it prints to the console
# goes to host.console.log.
function Start-CodeFusionHost {
  $port = Get-HostPort
  if (Test-HostUp $port) { Write-Host 'The Host is already running.'; return $true }
  $dart = Get-FlutterDart
  $logDir = Get-CodeFusionDataDir
  Invoke-LogRotation (Join-Path $logDir 'host.log')
  Write-Host 'Starting the Host...'
  Start-Process -FilePath $dart -ArgumentList 'run', 'bin/codefusion_host.dart' `
    -WorkingDirectory (Join-Path $RootDir 'services\host') -WindowStyle Hidden `
    -RedirectStandardOutput (Join-Path $logDir 'host.console.log') `
    -RedirectStandardError (Join-Path $logDir 'host.console.err.log') | Out-Null
  if (-not (Wait-Until { Test-HostUp $port } 60 500)) {
    Write-Host "The Host did not start. See $(Join-Path $logDir 'host.log')"
    return $false
  }
  if ($env:CODEFUSION_VPS_HOST) { Start-CodeFusionTunnel }
  Write-Host 'Host is up.'
  return $true
}

# Runs start_tunnel.ps1 in the background; its output goes to tunnel.log.
function Start-CodeFusionTunnel {
  $logDir = Get-CodeFusionDataDir
  Write-Host "Starting reverse tunnel to $($env:CODEFUSION_VPS_HOST) (logs: $(Join-Path $logDir 'tunnel.log'))..."
  Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden `
    -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$RootDir\scripts\start_tunnel.ps1`"", '-LocalPort', "$(Get-HostPort)" `
    -RedirectStandardOutput (Join-Path $logDir 'tunnel.log') `
    -RedirectStandardError (Join-Path $logDir 'tunnel.err.log') | Out-Null
}
