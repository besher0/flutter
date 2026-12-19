<#
Builds the Windows app and its installer (Coursaty-Setup-<version>.exe).

    powershell -ExecutionPolicy Bypass -File tool\build_windows_installer.ps1

Needs Flutter and Inno Setup 6 (once: winget install JRSoftware.InnoSetup).
Output: build\windows\installer\Coursaty-Setup-<version>.exe
-SkipBuild packs the existing release build without rebuilding.
#>
param([switch]$SkipBuild)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Version shown to users = pubspec's version without the build number.
$line = Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*([0-9.]+)' | Select-Object -First 1
if (-not $line) { throw 'No version in pubspec.yaml' }
$version = $line.Matches[0].Groups[1].Value

if (-not $SkipBuild) {
    flutter build windows --release
    if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed' }
}

$release = Join-Path $root 'build\windows\x64\runner\Release'
if (-not (Test-Path (Join-Path $release 'Coursaty.exe'))) { throw "No release build in $release" }

# Staging = the release folder without linker leftovers, plus the Visual C++
# runtime next to the exe (a PC without it could not start the app).
$out = Join-Path $root 'build\windows\installer'
$staging = Join-Path $out 'staging'
if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
New-Item -ItemType Directory -Force $staging | Out-Null
Copy-Item -Recurse -Path (Join-Path $release '*') -Destination $staging
Get-ChildItem $staging -Include *.lib, *.exp, *.pdb, *.ilk -Recurse | Remove-Item -Force
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    $src = Join-Path $env:SystemRoot "System32\$dll"
    if (-not (Test-Path $src)) { throw "$dll not found in System32 (install the Visual C++ 2015-2022 x64 runtime)" }
    Copy-Item $src $staging
}

$iscc = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $iscc) {
    $cmd = Get-Command iscc -ErrorAction SilentlyContinue
    if ($cmd) { $iscc = $cmd.Source }
}
if (-not $iscc) { throw 'Inno Setup 6 not found. Install it once: winget install JRSoftware.InnoSetup' }

& $iscc "/DAppVersion=$version" "/DSourceDir=$staging" "/DOutputDir=$out" (Join-Path $root 'windows\installer\coursaty.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup failed' }

Write-Host ''
Write-Host "Installer: $(Join-Path $out "Coursaty-Setup-$version.exe")"
