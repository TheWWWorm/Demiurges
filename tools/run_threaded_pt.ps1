#requires -Version 5.1
<#
.SYNOPSIS
Runs the live project with the verified local threaded PT development engine.
.DESCRIPTION
This is an explicit opt-in. It does not install an engine, change project
defaults, or rewrite graphics preferences. The pinned development editor has
the queued-image and shutdown ownership fixes, but no NVIDIA/AMD SDK stack.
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
$expectedEngineHash = 'efe0a3684fd745c41aeb032d77b15ef6ca804f0583f609ff634b34735a5e4da9'
if (-not $EnginePath) {
    $EnginePath = Join-Path $repoRoot 'build/engine-472-backport/clang-vm-experiment/supported-clang/bin/godot.windows.editor.x86_64.clang-vm.exe'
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
    -not (Test-Path -LiteralPath $ptPath -PathType Leaf)) {
    throw "Live game sources are missing under $projectPath. Nothing was launched."
}

# Check the interface, not a source hash: normal development edits are allowed.
# Maintained PT submission/lifecycle tests validate the implementation itself.
$ptSource = Get-Content -LiteralPath $ptPath -Raw
$effectStart = [regex]::Match($ptSource, '(?m)^class Effect extends CompositorEffect:')
if (-not $effectStart.Success) { throw 'PT source has no Effect class. Nothing was launched.' }
$effectSource = $ptSource.Substring($effectStart.Index)
$requiredMethods = @('submit', 'reset_history', '_enqueue_render', '_accept_packet', 'queue_reset', '_accept_ops', 'release', '_retire')
$missingMethods = @($requiredMethods | Where-Object {
    $effectSource -notmatch ('(?m)^[\t ]+func ' + [regex]::Escape($_) + '\(')
})
if ($missingMethods.Count -gt 0 -or $effectSource -notmatch '(?m)^[\t ]+const RELEASED\s*:=') {
    throw "PT source lacks the ordered submission or terminal-release interface required for separate rendering. Missing methods: $($missingMethods -join ', '). Update the game sources; nothing was launched."
}

$engineArgs = @('--path', $projectPath, '--render-thread', 'separate', '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan')
$selectedGpu = $null
if ($PSBoundParameters.ContainsKey('GpuIndex')) {
    $selectedGpu = $GpuIndex
    $engineArgs += @('--gpu-index', $GpuIndex.ToString([Globalization.CultureInfo]::InvariantCulture))
}
$engineArgs += @('--', '--path-tracing')

# Immutable evidence references for the pinned binary, not a per-launch suite.
# The native reference used the phase4 candidate; current source semantics are
# maintained by the project's PT regression tests. No shipping SDK claim.
$evidence = @(
    [ordered]@{
        path = 'build/engine-472-backport/clang-vm-experiment/supported-clang/build.json'
        sha256 = 'bf8777515e246a017994ab5c8a50a6a4ece60638e403b9dbeacfba60042641bd'
        scope = 'Exact 4.7.2 source, both rendering fixes, optimized clang-cl VM and binary provenance'
    },
    [ordered]@{
        path = 'build/engine-472-backport/clang-vm-experiment/supported-clang/isolated-controls-rtx3090-verified/verdict.json'
        sha256 = 'd4503dc028ce271f691553c5a27e31d0b4283873cb8b8b670dbf95f3d72bf8f1'
        scope = 'Five RTX 3090 upload/readback/shutdown controls with classified diagnostics'
    },
    [ordered]@{
        path = 'build/dense-map-pt-performance/thread-alignment/native-lifecycle/native-separate-clang-rtx3090-01/timing-gate.json'
        sha256 = 'f5ce317e98e96c4b8735a9bdc743f7522df4729753f7f5a83e40682fe3d081dc'
        scope = '462 native lifecycle checks; pre-existing shader StringName retention remains documented'
    }
)
$launchPlan = [ordered]@{
    status = 'validated'
    launch_performed = $false
    engine = $EnginePath
    engine_sha256 = $engineHash
    engine_source_commit = 'ed1daf0bf001b61586d9930840f2f1394092c079'
    project = $projectPath
    pt_source_sha256 = (Get-FileHash -LiteralPath $ptPath -Algorithm SHA256).Hash.ToLowerInvariant()
    required_pt_methods = $requiredMethods
    arguments = $engineArgs
    vulkan_gpu_index = $selectedGpu
    gpu_probe_performed = $false
    vendor_sdk_features = 'Unavailable in this development editor; existing SDK exports remain unchanged'
    evidence = $evidence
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
