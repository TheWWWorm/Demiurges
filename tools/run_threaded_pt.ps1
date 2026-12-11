#requires -Version 5.1
<#
.SYNOPSIS
Runs the live project with the verified local threaded PT development engine.
.DESCRIPTION
This is an explicit opt-in. It does not install an engine, change project
defaults, or rewrite graphics preferences. The pinned development editor is
Godot 4.8 with the three fixes separate rendering needs (patches 0014 to 0016
in engine_patches/godot-4.8), but no NVIDIA/AMD SDK stack.
.PARAMETER EnginePath
Another location of the exact verified executable. Its SHA-256 must match.
.PARAMETER GpuIndex
Optional Godot Vulkan device index. This is not an nvidia-smi device index.
.PARAMETER ValidateOnly
Checks the executable and required PT interface, then prints the launch plan
as JSON without starting Godot, querying the GPU, or changing user data.
.EXAMPLE
./tools/run_threaded_pt.ps1 -GpuIndex 1 -ValidateOnly
.EXAMPLE
./tools/run_threaded_pt.ps1 -GpuIndex 1
#>
[CmdletBinding()]
param(
    [string]$EnginePath = '',
    [ValidateRange(0, 2147483647)][int]$GpuIndex,
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$projectPath = Join-Path $repoRoot 'game'
$ptPath = Join-Path $projectPath 'src/render/path_tracing.gd'
$effectPath = Join-Path $projectPath 'addons/godot_pathtracer/pt_effect.gd'
$expectedEngineHash = '153feeba8340365ea5adf39d102d807f62b1f95b112df63176e49226ec3e7a37'
if (-not $EnginePath) {
    $EnginePath = Join-Path $repoRoot 'build/engine-48-threaded/godot.windows.editor.x86_64.exe'
}
if (-not (Test-Path -LiteralPath $EnginePath -PathType Leaf)) {
    throw "Verified threaded PT engine not found: $EnginePath. Use -EnginePath with the verified local executable. Nothing was downloaded or launched."
}
$EnginePath = (Resolve-Path -LiteralPath $EnginePath).Path
$engineHash = (Get-FileHash -LiteralPath $EnginePath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($engineHash -ne $expectedEngineHash) {
    throw "Engine SHA-256 mismatch. Separate rendering requires the verified build $expectedEngineHash; got $engineHash. Nothing was launched."
}
if (-not (Test-Path -LiteralPath (Join-Path $projectPath 'project.godot') -PathType Leaf) -or
    -not (Test-Path -LiteralPath $ptPath -PathType Leaf) -or
    -not (Test-Path -LiteralPath $effectPath -PathType Leaf)) {
    throw "Live game sources are missing under $projectPath. Nothing was launched."
}

# Check the interface, not a source hash: normal development edits are allowed.
# Maintained PT submission/lifecycle tests validate the implementation itself.
$effectSource = Get-Content -LiteralPath $effectPath -Raw
$requiredMethods = @('submit', 'reset_history', '_accept_packet', 'queue_reset', '_accept_ops', 'release', '_retire')
$missingMethods = @($requiredMethods | Where-Object {
    $effectSource -notmatch ('(?m)^func ' + [regex]::Escape($_) + '\(')
})
if ($missingMethods.Count -gt 0 -or $effectSource -notmatch '(?m)^const RELEASED\s*:=') {
    throw "PT source lacks the ordered submission or terminal-release interface required for separate rendering. Missing methods: $($missingMethods -join ', '). Update the game sources; nothing was launched."
}

$engineArgs = @('--path', $projectPath, '--render-thread', 'separate', '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan')
$selectedGpu = $null
if ($PSBoundParameters.ContainsKey('GpuIndex')) {
    $selectedGpu = $GpuIndex
    $engineArgs += @('--gpu-index', $GpuIndex.ToString([Globalization.CultureInfo]::InvariantCulture))
}
$engineArgs += @('--', '--path-tracing')

$launchPlan = [ordered]@{
    status = 'validated'
    launch_performed = $false
    engine = $EnginePath
    engine_sha256 = $engineHash
    engine_source_commit = '6b1d9928daae3867beddb1110a99468b4b09cf34'
    project = $projectPath
    pt_source_sha256 = (Get-FileHash -LiteralPath $ptPath -Algorithm SHA256).Hash.ToLowerInvariant()
    required_pt_methods = $requiredMethods
    arguments = $engineArgs
    vulkan_gpu_index = $selectedGpu
    gpu_probe_performed = $false
    vendor_sdk_features = 'Unavailable in this development editor; existing SDK exports remain unchanged'
}
if ($ValidateOnly) {
    $launchPlan | ConvertTo-Json -Depth 6
    return
}

Write-Host 'Starting local threaded PT. This development editor has no NVIDIA/AMD SDK features.'
# Only fixed switches, a resolved directory ending in "game", and a validated
# integer enter this command line. Windows paths cannot contain double quotes;
# none of these arguments ends in a backslash. Quote each to preserve spaces.
$argumentLine = ($engineArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
$process = Start-Process -FilePath $EnginePath -ArgumentList $argumentLine -WorkingDirectory $projectPath -WindowStyle Normal -Wait -PassThru
exit $process.ExitCode
