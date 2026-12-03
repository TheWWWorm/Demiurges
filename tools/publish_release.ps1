param(
    [Parameter(Mandatory = $true)][string]$GameDirectory,
    [Parameter(Mandatory = $true)][string]$AssetsDirectory,
    [Parameter(Mandatory = $true)][string]$NotesFile,
    [string]$WindowsPackages = '',
    [string]$SigningKey = "$env:LOCALAPPDATA/Demiurges/release-signing/update-private-key.xml",
    [string]$Version = '',
    [switch]$PrepareOnly,
    [switch]$StageOnly
)
# This is the release entry point: launcher packages and the signed feed are
# mandatory, so a normal game release cannot silently strand installed launchers.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$repository = 'TheWWWorm/Demiurges'
if (-not $Version) {
    $project = Get-Content -LiteralPath (Join-Path $repoRoot 'game/project.godot') -Raw
    $Version = [regex]::Match($project, 'config/version="([0-9.]+)"').Groups[1].Value
}
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw 'A stable game version is required.' }
$launcherVersion = (Get-Content -LiteralPath (Join-Path $repoRoot 'launcher/package.json') -Raw | ConvertFrom-Json).version
$AssetsDirectory = [IO.Path]::GetFullPath($AssetsDirectory)
$NotesFile = [IO.Path]::GetFullPath($NotesFile)
if (-not (Test-Path -LiteralPath $NotesFile -PathType Leaf)) { throw 'Release notes are required.' }
New-Item -ItemType Directory -Force -Path $AssetsDirectory | Out-Null
if (-not $WindowsPackages) {
    $WindowsPackages = Join-Path $repoRoot ('build/release-windows-' + $Version + '-' + [guid]::NewGuid().ToString('N'))
    & (Join-Path $PSScriptRoot 'package_windows.ps1') -GameDirectory $GameDirectory -SigningKey $SigningKey -Output $WindowsPackages -Version $Version
    if ($LASTEXITCODE -ne 0) { throw 'Windows release packaging failed.' }
}
$WindowsPackages = [IO.Path]::GetFullPath($WindowsPackages)
& (Join-Path $PSScriptRoot 'build_launcher.ps1') -ToolsOnly
if ($LASTEXITCODE -ne 0) { throw 'Release tool build failed.' }
& (Join-Path $repoRoot 'build/launcher/ReleaseTool.exe') verify $WindowsPackages (Join-Path $repoRoot 'launcher/windows/update-public-key.xml')
if ($LASTEXITCODE -ne 0) { throw 'Signed release verification failed.' }
$envelope = Get-Content -LiteralPath (Join-Path $WindowsPackages 'launcher-update.json') -Raw | ConvertFrom-Json
$manifest = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($envelope.payload)) | ConvertFrom-Json
if ($manifest.game.version -ne $Version -or $manifest.launcher.version -ne $launcherVersion) { throw 'Package versions do not match this release.' }
foreach ($component in @($manifest.game, $manifest.launcher)) {
    if (-not $component.url.StartsWith("https://github.com/$repository/releases/download/v$Version/", [StringComparison]::Ordinal)) { throw 'The signed feed targets a different release.' }
}
$windowsNames = @(
    "Demiurges-$Version-windows-x86_64.zip",
    "Demiurges-$Version-game-windows-x86_64.zip",
    "Demiurges-Launcher-$launcherVersion-windows-x86_64.zip",
    "Demiurges-Launcher-$launcherVersion-standalone-windows-x86_64.zip",
    'launcher-update.json'
)
foreach ($name in $windowsNames) {
    $source = Join-Path $WindowsPackages $name
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing Windows release artifact: $name" }
    if ($AssetsDirectory -ne $WindowsPackages) { Copy-Item -LiteralPath $source -Destination (Join-Path $AssetsDirectory $name) -Force }
}
$names = @(
    "Demiurges-$Version-android.apk",
    "Demiurges-$Version-linux-x86_64.tar.gz",
    "Demiurges-$Version-macos-universal.zip",
    "Demiurges-$Version-web.zip"
) + $windowsNames
$hashes = @{}
foreach ($name in $names) {
    $file = Join-Path $AssetsDirectory $name
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing release artifact: $name" }
    $hashes[$name] = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
}
$checksumFile = Join-Path $AssetsDirectory 'SHA256SUMS'
[IO.File]::WriteAllText($checksumFile, (($names | Sort-Object | ForEach-Object { $hashes[$_] + '  ' + $_ }) -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
$hashes['SHA256SUMS'] = (Get-FileHash -LiteralPath $checksumFile -Algorithm SHA256).Hash.ToLowerInvariant()
$names += 'SHA256SUMS'
if ($PrepareOnly) { "Prepared and verified $($names.Count) release assets, including the launcher feed."; return }

$tag = 'v' + $Version
# Draft releases are staging only. Publication happens after every remote digest
# matches; no public asset is replaced in place and the feed cannot appear early.
$savedNativePreference = $PSNativeCommandUseErrorActionPreference
$PSNativeCommandUseErrorActionPreference = $false
try {
    $json = & gh release view $tag --repo $repository --json isDraft,assets 2>$null
    if ($LASTEXITCODE -ne 0) {
        & gh release create $tag --repo $repository --verify-tag --draft --title "Demiurges $Version" --notes-file $NotesFile
        if ($LASTEXITCODE -ne 0) { throw 'Creating the release failed.' }
        $json = & gh release view $tag --repo $repository --json isDraft,assets
        if ($LASTEXITCODE -ne 0) { throw 'Reading the new release failed.' }
    }
    $release = $json | ConvertFrom-Json
    $uploads = @()
    foreach ($name in $names) {
        $asset = $release.assets | Where-Object name -eq $name
        if ($asset.digest -ne ('sha256:' + $hashes[$name])) {
            if (-not $release.isDraft) { throw "Published asset differs or is missing: $name" }
            $uploads += Join-Path $AssetsDirectory $name
        }
    }
    if ($uploads.Count) {
        & gh release upload $tag --repo $repository --clobber @uploads
        if ($LASTEXITCODE -ne 0) { throw 'Release upload failed. The release remains a draft.' }
    }
    $json = & gh release view $tag --repo $repository --json isDraft,assets
    if ($LASTEXITCODE -ne 0) { throw 'Reading uploaded assets failed.' }
    $release = $json | ConvertFrom-Json
    if ($release.assets.Count -ne $names.Count) { throw 'Unexpected release asset count.' }
    foreach ($asset in $release.assets) {
        if (-not $hashes.ContainsKey($asset.name) -or $asset.digest -ne ('sha256:' + $hashes[$asset.name])) { throw "Remote checksum mismatch: $($asset.name)" }
        "Verified $($asset.name)"
    }
    if ($StageOnly) { 'Draft release verified; ready for publication.'; return }
    if ($release.isDraft) {
        & gh release edit $tag --repo $repository --draft=false --latest
        if ($LASTEXITCODE -ne 0) { throw 'Publishing the release failed.' }
    }
    & gh release view $tag --repo $repository --json tagName,isDraft,publishedAt,url
    if ($LASTEXITCODE -ne 0) { throw 'Published release verification failed.' }
} finally { $PSNativeCommandUseErrorActionPreference = $savedNativePreference }
