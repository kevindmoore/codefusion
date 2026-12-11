<#
.SYNOPSIS
Builds the CodeFusion Windows installer for a GitHub release. The Windows
version of tool/release_mac.sh; see docs/PACKAGING.md.

.DESCRIPTION
Nothing is published: by default the files only land in build\release\.

  tool\release_windows.ps1              build, sign (when signing is set
                                        up; otherwise unsigned, with a
                                        warning), make the installer
  tool\release_windows.ps1 -Unsigned    skip signing even when it is set up
                                        (SmartScreen warns about an unsigned
                                        installer on other PCs)
  tool\release_windows.ps1 -Draft       also upload it to a *draft* GitHub
                                        release (the one the Mac script made
                                        for this version, or a new one),
                                        which only you can see until you
                                        press Publish

Needs, once:
  - Inno Setup 6 (winget install JRSoftware.InnoSetup)
  - for a signed installer, a code-signing setup (see docs/PACKAGING.md):
      CODEFUSION_SIGN_METADATA      Azure Artifact Signing (metadata.json;
                                    the plugin is found automatically, or
                                    set CODEFUSION_SIGN_DLIB)
      or CODEFUSION_SIGN_THUMBPRINT a certificate in your certificate store
    (they can go in the checkout's .env)
  - gh auth login (only for -Draft)
#>
[CmdletBinding()]
param(
  [switch]$Unsigned,
  [switch]$Draft
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\scripts\codefusion_common.ps1"
Import-CodeFusionEnv
Set-Location $RootDir

function Step([string]$Text) { Write-Host "`n==> $Text" -ForegroundColor Cyan }
function Fail([string]$Text) { Write-Host "Error: $Text" -ForegroundColor Red; exit 1 }

# Runs a program and stops the script when it fails (PowerShell 5.1 does
# not do that for native programs).
function Invoke-Checked([string]$Exe, [string[]]$Arguments) {
  & $Exe @Arguments
  if ($LASTEXITCODE -ne 0) { Fail "$(Split-Path -Leaf $Exe) failed (exit $LASTEXITCODE)" }
}

$pubspec = Get-Content (Join-Path $RootDir 'pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*([0-9.]+)') { Fail 'no version in pubspec.yaml' }
$Version = $Matches[1]
$Tag = "v$Version"
$Out = Join-Path $RootDir 'build\release'
$ReleaseDir = Join-Path $RootDir 'build\windows\x64\runner\Release'
$StageDir = Join-Path $RootDir 'build\windows_release'
$HostCache = Join-Path $RootDir 'build\codefusion_host_win'
$Installer = Join-Path $Out "CodeFusion-$Version-Setup.exe"

# The CPU of Windows itself. A 32-bit PowerShell reports x86 in
# PROCESSOR_ARCHITECTURE even on 64-bit Windows; PROCESSOR_ARCHITEW6432
# then holds the real one. Either can be missing in a stripped environment,
# so .NET is asked last.
function Get-OsArchitecture {
  foreach ($value in @($env:PROCESSOR_ARCHITEW6432, $env:PROCESSOR_ARCHITECTURE)) {
    if ($value) { return $value.ToUpper() }
  }
  try {
    $arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
    if ("$arch" -eq 'X64') { return 'AMD64' }
    return "$arch".ToUpper()
  } catch {
    return 'unknown'
  }
}

# The CPU an .exe is built for, from its PE header: 'x64', 'arm64', 'x86'.
function Get-ExeMachine([string]$Path) {
  $bytes = [IO.File]::ReadAllBytes($Path)
  $pe = [BitConverter]::ToInt32($bytes, 0x3C)
  switch ([BitConverter]::ToUInt16($bytes, $pe + 4)) {
    0x8664 { return 'x64' }
    0xAA64 { return 'arm64' }
    0x014C { return 'x86' }
    default { return 'unknown' }
  }
}

Step "Checking what this release needs (version $Version)"
$osArch = Get-OsArchitecture
if ($osArch -ne 'AMD64') {
  Fail ("build on an x64 PC: the bundled Host is built for this PC's CPU only " +
    "(this PC reports '$osArch'; PROCESSOR_ARCHITECTURE='$env:PROCESSOR_ARCHITECTURE', " +
    "PROCESSOR_ARCHITEW6432='$env:PROCESSOR_ARCHITEW6432')")
}

$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) {
  $iscc = @(
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
  ) | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) { Fail 'Inno Setup 6 was not found; run: winget install JRSoftware.InnoSetup' }

# Signing happens when it is set up; otherwise the installer is built
# unsigned, with a warning. -Unsigned skips signing even when set up.
$signArgs = $null
$unsignedReason = $null
$azureSign = $env:CODEFUSION_SIGN_DLIB -or $env:CODEFUSION_SIGN_METADATA

# Where Microsoft's signing client tools (winget
# Microsoft.Azure.ArtifactSigningClientTools, formerly ...TrustedSigning...)
# put the Azure plugin and their own, new enough signtool.exe.
function Find-SigningClientFile([string]$Name) {
  $roots = @(
    (Join-Path $env:LOCALAPPDATA 'Microsoft'),
    $env:ProgramFiles,
    ${env:ProgramFiles(x86)}
  ) | Where-Object { $_ -and (Test-Path $_) }
  foreach ($root in $roots) {
    $found = Get-ChildItem $root -Directory -Filter '*SigningClientTools*' -ErrorAction SilentlyContinue |
      ForEach-Object { Get-ChildItem $_.FullName -Recurse -Filter $Name -ErrorAction SilentlyContinue } |
      Where-Object { $_.FullName -notmatch '\\(x86|arm64)\\' } |
      Select-Object -First 1 -ExpandProperty FullName
    if ($found) { return $found }
  }
  return $null
}

if ($Unsigned) {
  $unsignedReason = '-Unsigned'
} elseif (-not $azureSign -and -not $env:CODEFUSION_SIGN_THUMBPRINT) {
  $unsignedReason = 'no signing set up; see docs/PACKAGING.md'
  Write-Host ('Note: no signing set up (CODEFUSION_SIGN_METADATA for Azure Artifact Signing, ' +
    'or CODEFUSION_SIGN_THUMBPRINT); the installer will be unsigned.') -ForegroundColor Yellow
} else {
  $signtool = $null
  if ($azureSign) {
    # The Azure plugin needs a recent signtool; the client tools ship one.
    $signtool = Find-SigningClientFile 'signtool.exe'
  }
  if (-not $signtool) { $signtool = (Get-Command signtool.exe -ErrorAction SilentlyContinue).Source }
  if (-not $signtool) {
    $signtool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe" -ErrorAction SilentlyContinue |
      Sort-Object { [version]($_.Directory.Parent.Name) } | Select-Object -Last 1 -ExpandProperty FullName
  }
  if (-not $signtool) { Fail 'signtool.exe was not found (install the Windows SDK), or pass -Unsigned' }
  Write-Host "signtool: $signtool"
  if ($azureSign) {
    $metadata = $env:CODEFUSION_SIGN_METADATA
    if (-not $metadata) { Fail 'Azure Artifact Signing needs CODEFUSION_SIGN_METADATA (the metadata.json file)' }
    if (-not (Test-Path $metadata)) { Fail "CODEFUSION_SIGN_METADATA: file not found: $metadata" }
    $dlib = $env:CODEFUSION_SIGN_DLIB
    if (-not $dlib) { $dlib = Find-SigningClientFile 'Azure.CodeSigning.Dlib.dll' }
    if (-not $dlib) {
      Fail ('Azure.CodeSigning.Dlib.dll was not found; run: winget install -e --id ' +
        'Microsoft.Azure.ArtifactSigningClientTools (or set CODEFUSION_SIGN_DLIB to it)')
    }
    if (-not (Test-Path $dlib)) { Fail "CODEFUSION_SIGN_DLIB: file not found: $dlib" }
    try {
      $null = Get-Content -Raw $metadata | ConvertFrom-Json
    } catch {
      Fail "CODEFUSION_SIGN_METADATA is not valid JSON: $metadata"
    }
    $signArgs = @('sign', '/v', '/fd', 'SHA256',
      '/tr', 'http://timestamp.acs.microsoft.com', '/td', 'SHA256',
      '/dlib', $dlib, '/dmdf', $metadata)
    Write-Host "Signing with Azure Artifact Signing ($dlib)"
  } else {
    $signArgs = @('sign', '/v', '/fd', 'SHA256',
      '/tr', 'http://timestamp.digicert.com', '/td', 'SHA256',
      '/sha1', $env:CODEFUSION_SIGN_THUMBPRINT)
    Write-Host "Signing with certificate $env:CODEFUSION_SIGN_THUMBPRINT"
  }
}

$existingDraft = $false
if ($Draft) {
  $gh = Get-Command gh -ErrorAction SilentlyContinue
  if (-not $gh) { Fail 'gh was not found; run: winget install GitHub.cli' }
  & gh auth status *> $null
  if ($LASTEXITCODE -ne 0) { Fail 'gh is not signed in; run: gh auth login' }
  $isDraft = & gh release view $Tag --json isDraft --jq .isDraft 2>$null
  if ($LASTEXITCODE -eq 0) {
    if ($isDraft -ne 'true') { Fail "release $Tag is already published; bump the version in pubspec.yaml" }
    $existingDraft = $true
  }
}
if (git status --porcelain) {
  Write-Host 'Note: the working tree has uncommitted changes; they go into this build.'
}

Step 'Building the app'
# Earlier versions of this script signed Flutter's output in place, and
# Flutter keeps an unchanged .exe: remove a signed one so it is relinked.
$builtExe = Join-Path $ReleaseDir 'codefusion.exe'
if ((Test-Path $builtExe) -and (Get-AuthenticodeSignature $builtExe).Status -ne 'NotSigned') {
  Write-Host 'Removing a codefusion.exe signed by an earlier run, so Flutter builds it again.'
  Remove-Item -Force $builtExe
}
Invoke-Checked (Get-FlutterPath) @('build', 'windows', '--release')

Step 'Building the Host'
$dart = Get-FlutterDart
if (Test-Path $HostCache) { Remove-Item -Recurse -Force $HostCache }
Push-Location (Join-Path $RootDir 'services\host')
try {
  Invoke-Checked $dart @('build', 'cli', '-t', 'bin/codefusion_host.dart', '-o', $HostCache, '--verbosity=warning')
} finally {
  Pop-Location
}
Step 'Putting the app and the Host together'
# A copy of Flutter's output, signed and packaged here. Signing in place
# would leave a signature in build\windows that a later unsigned build
# (Flutter doesn't relink an unchanged .exe) would quietly ship.
if (Test-Path $StageDir) { Remove-Item -Recurse -Force $StageDir }
Copy-Item -Recurse $ReleaseDir $StageDir
# Left there by earlier versions of this script.
Remove-Item -Recurse -Force -ErrorAction SilentlyContinue (Join-Path $StageDir 'CodeFusionHost')
if ((Get-AuthenticodeSignature (Join-Path $StageDir 'codefusion.exe')).Status -ne 'NotSigned') {
  Fail "codefusion.exe in Flutter's build output is already signed. Delete build\windows and run this script again."
}
# The layout HostLauncher looks for: CodeFusionHost\bin\codefusion_host.exe
# next to codefusion.exe, with its native libraries in CodeFusionHost\lib.
$HostDest = Join-Path $StageDir 'CodeFusionHost'
Copy-Item -Recurse (Join-Path $HostCache 'bundle') $HostDest
$HostExe = Join-Path $HostDest 'bin\codefusion_host.exe'
if (-not (Test-Path $HostExe)) { Fail 'the Host was not built' }
# The app is the x64 build; the Host must match it.
$hostMachine = Get-ExeMachine $HostExe
if ($hostMachine -ne 'x64') {
  Fail "the Host was built for $hostMachine, not x64 (is this Flutter SDK an ARM64 one?)"
}
Write-Host 'Host CPU: x64'

Step 'Checking that the bundled Host starts'
# A throwaway data folder and a spare port, so a running Host and the
# user's data are not touched.
$probeDir = Join-Path ([IO.Path]::GetTempPath()) "codefusion-probe-$PID"
$probePort = 7499
$saved = @{}
$probeEnv = @{
  CODEFUSION_DATA_DIR = $probeDir
  CODEFUSION_HOST_PORT = "$probePort"
  CODEFUSION_LOGIN_PATH_RESOLVED = '1'
}
foreach ($k in $probeEnv.Keys) {
  $saved[$k] = [Environment]::GetEnvironmentVariable($k)
  [Environment]::SetEnvironmentVariable($k, $probeEnv[$k])
}
try {
  if (Test-HostUp $probePort) { Fail "something already answers on port $probePort; stop it and retry" }
  $probe = Start-Process -FilePath $HostExe -PassThru -WindowStyle Hidden
  $up = $false
  for ($i = 0; $i -lt 40 -and -not $up; $i++) {
    Start-Sleep -Milliseconds 250
    $up = Test-HostUp $probePort
  }
  Stop-ProcessTree $probe.Id
  if (-not $up) { Fail "the bundled Host did not answer /health; see $probeDir\host.log" }
  Write-Host 'The bundled Host answered /health.'
} finally {
  foreach ($k in $saved.Keys) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
}
Start-Sleep -Milliseconds 500
Remove-Item -Recurse -Force $probeDir -ErrorAction SilentlyContinue

if ($signArgs) {
  Step 'Signing the app and the Host'
  Invoke-Checked $signtool ($signArgs + @((Join-Path $StageDir 'codefusion.exe'), $HostExe))
}

Step 'Making the installer'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
Remove-Item -Force -ErrorAction SilentlyContinue $Installer, "$Installer.sha256"
Invoke-Checked $iscc @('/Q', "/DAppVersion=$Version", "/DSourceDir=$StageDir",
  "/DOutputDir=$Out", (Join-Path $RootDir 'packaging\windows\codefusion.iss'))
if (-not (Test-Path $Installer)) { Fail 'Inno Setup did not write the installer' }

if ($signArgs) {
  Step 'Signing the installer'
  Invoke-Checked $signtool ($signArgs + @($Installer))
  Invoke-Checked $signtool @('verify', '/pa', '/q', $Installer)
} else {
  Write-Host "`nNot signed ($unsignedReason): Windows SmartScreen will warn about this installer on other PCs." -ForegroundColor Yellow
}

Step 'Writing the checksum and release notes'
$sha = (Get-FileHash -Algorithm SHA256 $Installer).Hash.ToLower()
$installerName = Split-Path -Leaf $Installer
Set-Content -Encoding ascii -Path "$Installer.sha256" -Value "$sha  $installerName"
$notes = Join-Path $Out 'notes-windows.md'
@"
### Windows

Download **$installerName** and run it. It installs for your user only (no
administrator prompt) into ``%LOCALAPPDATA%\Programs\CodeFusion`` and adds
CodeFusion to the Start menu. Updates install over it the same way.

Needs 64-bit Windows 10 (1809) or 11, plus Git for Windows and at least one
AI coding tool (Claude Code, Codex or Antigravity). Settings > Setup checks
them for you.

SHA-256: ``$sha``
"@ | Set-Content -Encoding utf8 -Path $notes

if ($Draft) {
  if ($existingDraft) {
    Step "Adding the installer to the draft release $Tag (not published)"
    Invoke-Checked 'gh' @('release', 'upload', $Tag, $Installer, "$Installer.sha256", '--clobber')
    Write-Host "Add the Windows section from $notes to the draft's notes."
  } else {
    Step 'Uploading a draft release (not published)'
    $head = (git rev-parse HEAD).Trim()
    Invoke-Checked 'gh' @('release', 'create', $Tag, $Installer, "$Installer.sha256",
      '--draft', '--target', $head, '--title', "CodeFusion $Version", '--notes-file', $notes)
  }
  Write-Host "Draft $Tag is ready. Edit the notes and press Publish on GitHub:"
  & gh release view $Tag --json url --jq .url
}

Step 'Done'
Write-Host "Installer:  $Installer"
Write-Host "Checksum:   $Installer.sha256"
Write-Host "Notes:      $notes"
if (-not $Draft) {
  Write-Host "`nTo upload it as a draft yourself:"
  Write-Host "  gh release create $Tag '$Installer' '$Installer.sha256' --draft --title 'CodeFusion $Version' --notes-file '$notes'"
}
