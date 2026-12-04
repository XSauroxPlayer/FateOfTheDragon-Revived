# Builds the playable release: the game folder from the original material plus our DLL, launcher, settings and readme.
# Usage: powershell -ExecutionPolicy Bypass -File tools/make_dist.ps1
# Writes dist\I Tre Regni\ and dist\FateOfTheDragon-Revived.zip. Needs the material where README.md ("Building") says,
# Python 3, 7-Zip and Visual Studio 2022 (C++).
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root "dist"
$game = Join-Path $dist "I Tre Regni"
$zip = Join-Path $dist "FateOfTheDragon-Revived.zip"
$sevenZip = "$env:ProgramFiles\7-Zip\7z.exe"
if (-not (Test-Path $sevenZip)) { throw "7-Zip not found: $sevenZip" }

& (Join-Path $root "build.bat")
if ($LASTEXITCODE) { throw "build failed" }

Remove-Item $dist -Recurse -Force -ErrorAction SilentlyContinue
python (Join-Path $root "tools\build.py") --out $game
if ($LASTEXITCODE) { throw "tools\build.py failed" }

& $sevenZip a -tzip -mx=7 $zip $game | Out-Null
if ($LASTEXITCODE) { throw "zip failed" }
Write-Output "$zip ($([math]::Round((Get-Item $zip).Length / 1MB)) MB)"
