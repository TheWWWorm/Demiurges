param(
    [Parameter(Mandatory = $true)][string]$GameDirectory,
    [Parameter(Mandatory = $true)][string]$SigningKey,
    [Parameter(Mandatory = $true)][string]$Output,
    [string]$Version = ''
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if (-not $Version) {
    $project = Get-Content -LiteralPath (Join-Path $repo 'game/project.godot') -Raw
    $Version = [regex]::Match($project, 'config/version="([0-9.]+)"').Groups[1].Value
}
& (Join-Path $PSScriptRoot 'build_launcher.ps1') -Test
if ($LASTEXITCODE -ne 0) { throw 'Launcher build failed.' }
& (Join-Path $repo 'build/launcher/ReleaseTool.exe') pack $GameDirectory (Join-Path $repo 'build/launcher') $Output $Version $SigningKey
if ($LASTEXITCODE -ne 0) { throw 'Windows packaging failed.' }
