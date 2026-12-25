param(
    [Parameter(Mandatory = $true)][string]$GameDirectory,
    [Parameter(Mandatory = $true)][string]$AssetsDirectory,
    [Parameter(Mandatory = $true)][string]$NotesFile,
    [string]$WindowsPackages = '',
    [string]$SigningKey = "$env:LOCALAPPDATA/Demiurges/release-signing/update-private-key.xml",
    [string]$Version = '',
    [switch]$PrepareOnly,
    [switch]$StageOnly,
    [switch]$ReplacePublished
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
# Without its own signature the macOS app keeps the one of Godot's export
# template, which does not match it, and macOS calls the download damaged.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$macArchive = Join-Path $AssetsDirectory "Demiurges-$Version-macos-universal.zip"
if (-not (Test-Path -LiteralPath $macArchive -PathType Leaf)) { throw 'Missing macOS release artifact.' }
$macZip = [IO.Compression.ZipFile]::OpenRead($macArchive)
try { $macNames = @($macZip.Entries | ForEach-Object { $_.FullName }) }
finally { $macZip.Dispose() }
if ($macNames -notcontains 'Demiurges.app/Contents/_CodeSignature/CodeResources') { throw 'The macOS app is not signed. Export it with the ad-hoc code signature enabled and check the export log for CodeSign errors.' }
if ($macNames -notcontains 'README - macOS.txt') { throw 'Make the macOS package with tools/package_macos.py.' }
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
$downloadBase = "https://github.com/$repository/releases/download/v$Version"
# Keep this script ASCII: Windows PowerShell reads BOM-less scripts as ANSI.
$dash = [char]0x2014; $dot = [char]0x00B7
$downloadNotes = @"
## Downloads

**[Download the Windows launcher]($downloadBase/Demiurges-Launcher-$launcherVersion-windows-x86_64.zip)** $dash recommended. Extract the entire ZIP into a folder, run **Demiurges Launcher.exe**, and choose **Install Demiurges**. This same ZIP is also used for automatic launcher updates.

[Windows with the game included (offline package)]($downloadBase/Demiurges-$Version-windows-x86_64.zip) $dot [Linux]($downloadBase/Demiurges-$Version-linux-x86_64.tar.gz) $dot [macOS]($downloadBase/Demiurges-$Version-macos-universal.zip) $dot [Android]($downloadBase/Demiurges-$Version-android.apk) $dot [Play in your browser](https://demiurges.wwworm.com/)

**macOS:** the app is not notarized, so macOS blocks the first start. Close the message, then choose **Open Anyway** under **System Settings > Privacy & Security**.

Original Etherlords game files are required. The game component ZIP and JSON feed below are used automatically by the launcher.

"@
$publishedNotes = Join-Path $AssetsDirectory 'release-notes.generated.md'
[IO.File]::WriteAllText($publishedNotes, $downloadNotes + "`n" + (Get-Content -LiteralPath $NotesFile -Raw -Encoding UTF8), [Text.UTF8Encoding]::new($false))
if ($PrepareOnly) { "Prepared and verified $($names.Count) release assets, including the launcher feed."; return }
if ($StageOnly -and $ReplacePublished) { throw 'StageOnly cannot rewrite a published release.' }

$tag = 'v' + $Version
# Draft releases are staging only. Publication happens after every remote digest
# matches. Rewriting an existing release requires explicit ReplacePublished.
$savedNativePreference = $PSNativeCommandUseErrorActionPreference
$PSNativeCommandUseErrorActionPreference = $false
try {
    $json = & gh release view $tag --repo $repository --json isDraft,assets 2>$null
    if ($LASTEXITCODE -ne 0) {
        & gh release create $tag --repo $repository --verify-tag --draft --title "Demiurges $Version" --notes-file $publishedNotes
        if ($LASTEXITCODE -ne 0) { throw 'Creating the release failed.' }
        $json = & gh release view $tag --repo $repository --json isDraft,assets
        if ($LASTEXITCODE -ne 0) { throw 'Reading the new release failed.' }
    }
    $release = $json | ConvertFrom-Json
    $uploads = @()
    foreach ($name in $names) {
        $asset = $release.assets | Where-Object name -eq $name
        if ($asset.digest -ne ('sha256:' + $hashes[$name])) {
            if (-not $release.isDraft -and -not $ReplacePublished) { throw "Published asset differs or is missing: $name" }
            $uploads += Join-Path $AssetsDirectory $name
        }
    }
    if ($uploads.Count) {
        # Upload the feed last so it never advertises an archive still uploading.
        $archives = @($uploads | Where-Object { [IO.Path]::GetFileName($_) -ne 'launcher-update.json' })
        if ($archives.Count) {
            & gh release upload $tag --repo $repository --clobber @archives
            if ($LASTEXITCODE -ne 0) { throw 'Release asset upload failed.' }
        }
        $feed = @($uploads | Where-Object { [IO.Path]::GetFileName($_) -eq 'launcher-update.json' })
        if ($feed.Count) {
            & gh release upload $tag --repo $repository --clobber @feed
            if ($LASTEXITCODE -ne 0) { throw 'Release feed upload failed.' }
        }
    }
    # Only after the new feed is live: remove launcher downloads it no longer
    # names (the old standalone ZIP, or a launcher version this release replaced).
    if ($release.isDraft -or $ReplacePublished) {
        foreach ($asset in @($release.assets | Where-Object { $_.name -like 'Demiurges-Launcher-*-windows-x86_64.zip' -and $names -notcontains $_.name })) {
            & gh release delete-asset $tag $asset.name --repo $repository --yes
            if ($LASTEXITCODE -ne 0) { throw "Removing the superseded launcher download failed: $($asset.name)" }
        }
    }
    $json = & gh release view $tag --repo $repository --json isDraft,assets
    if ($LASTEXITCODE -ne 0) { throw 'Reading uploaded assets failed.' }
    $release = $json | ConvertFrom-Json
    if ($release.assets.Count -ne $names.Count) { throw 'Unexpected release asset count.' }
    foreach ($asset in $release.assets) {
        if (-not $hashes.ContainsKey($asset.name) -or $asset.digest -ne ('sha256:' + $hashes[$asset.name])) { throw "Remote checksum mismatch: $($asset.name)" }
        "Verified $($asset.name)"
    }
    if ($release.isDraft -or $ReplacePublished) {
        & gh release edit $tag --repo $repository --notes-file $publishedNotes
        if ($LASTEXITCODE -ne 0) { throw 'Updating the release download links failed.' }
    }
    if ($StageOnly) { 'Draft release verified; ready for publication.'; return }
    if ($release.isDraft) {
        & gh release edit $tag --repo $repository --draft=false --latest
        if ($LASTEXITCODE -ne 0) { throw 'Publishing the release failed.' }
    }
    & gh release view $tag --repo $repository --json tagName,isDraft,publishedAt,url
    if ($LASTEXITCODE -ne 0) { throw 'Published release verification failed.' }
} finally { $PSNativeCommandUseErrorActionPreference = $savedNativePreference }
