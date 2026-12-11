# Keeps a reverse SSH tunnel from a VPS to this PC's Host, for phone
# access; the Windows version of start_tunnel.sh. Uses the OpenSSH client
# that comes with Windows 10/11.
#
#   scripts\start_tunnel.ps1 user@vps-host-or-ip
#
# Or set CODEFUSION_VPS_HOST in the environment or .env. Ctrl+C stops it.
param(
  [Parameter(Position = 0)][string]$VpsHost,
  # The Host port to forward to; codefusion_ctl.ps1 passes it so it can
  # tell this tunnel apart from one for another Host.
  [int]$LocalPort = 0
)

. "$PSScriptRoot\codefusion_common.ps1"
Import-CodeFusionEnv

if (-not $VpsHost) { $VpsHost = $env:CODEFUSION_VPS_HOST }
$RemotePort = if ($env:CODEFUSION_TUNNEL_REMOTE_PORT) { $env:CODEFUSION_TUNNEL_REMOTE_PORT } else { '7420' }
if ($LocalPort -eq 0) { $LocalPort = Get-HostPort }

if (-not $VpsHost) {
  Write-Host "Usage: $($MyInvocation.MyCommand.Name) <user@vps-host-or-ip>"
  Write-Host 'Or set CODEFUSION_VPS_HOST in your environment or .env file.'
  exit 1
}
$ssh = Get-Command ssh.exe -ErrorAction SilentlyContinue
if (-not $ssh) {
  Write-Host 'ssh was not found. Add the "OpenSSH Client" optional feature in Windows Settings.'
  exit 1
}

# What the options mean:
#   -N                       no remote shell, just forward the port
#   ServerAliveInterval/Max  drop a dead connection after ~90s so we reconnect
#   ExitOnForwardFailure     exit if the VPS port is taken (stale old tunnel)
#   BatchMode                never wait on a password prompt (fails instead)
#   -R remote:local          VPS 127.0.0.1:$RemotePort -> this PC's Host
# The VPS side only listens on its own loopback, so a reverse proxy there
# (Caddy/nginx) must serve https://<your domain> and proxy to that port.
$Forward = "${RemotePort}:127.0.0.1:${LocalPort}"

# A tunnel left over from an earlier run holds the VPS port, and every new
# attempt then fails with "remote port forwarding failed". Close it first.
Get-CimInstance Win32_Process -Filter "Name = 'ssh.exe'" |
  Where-Object { $_.CommandLine -and $_.CommandLine.Contains("-R $Forward") } |
  ForEach-Object { Stop-ProcessTree $_.ProcessId }

Write-Host "Starting reverse tunnel ($VpsHost`:$RemotePort -> 127.0.0.1:$LocalPort)..."
$sshProc = $null
try {
  while ($true) {
    # A child process, so stopping this script (Ctrl+C, or a tree kill from
    # codefusion_ctl.ps1) stops ssh too.
    $sshProc = Start-Process -FilePath $ssh.Source -NoNewWindow -PassThru -ArgumentList @(
      '-N',
      '-o', 'BatchMode=yes',
      '-o', 'ServerAliveInterval=30',
      '-o', 'ServerAliveCountMax=3',
      '-o', 'ExitOnForwardFailure=yes',
      '-R', $Forward,
      $VpsHost
    )
    $sshProc.WaitForExit()
    $sshProc = $null
    Write-Host "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') Tunnel dropped; reconnecting in 5s..."
    Start-Sleep -Seconds 5
  }
} finally {
  if ($sshProc -and -not $sshProc.HasExited) { Stop-ProcessTree $sshProc.Id }
}
