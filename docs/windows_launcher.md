# Windows launcher

Extract the full Windows package or the **standalone launcher** ZIP to a writable
folder, then run **Demiurges Launcher.exe**. The standalone package includes the
launcher runtime without a game: choose **Install Demiurges** to download the
latest signed game release into that folder. Installation shows a spinner and
percentage and locks other controls. After verification and extraction, the
button becomes **Play** and the graphics check runs automatically. Failed or
cancelled installations can be retried; no game is marked installed prematurely.
Original Etherlords files are still supplied by the player through the game's
existing Steam discovery or folder/import setup.

The launcher offers
Play, a Compatibility recovery launch, startup graphics settings, a graphics
test, and optional game/launcher updates. Windows 10/11 with .NET Framework
4.8 or newer is required. `Demiurges Launcher.exe.config` declares that requirement, so on a
system without it Windows shows its standard prompt offering the .NET Framework
4.8 download instead of the launcher failing later. Updates never replace this
stable entry point or its config; only fresh downloads carry a changed copy. The interface ships with Electron; its native helper
handles game processes and authenticated updates. The interface disables GPU
acceleration so recovery remains available when the game cannot initialize Vulkan.

The compact **EN / RU** switch changes the interface immediately. The first
start follows the primary Windows display language: Russian for `ru`, English
otherwise. A manual choice is remembered in the launcher's own preferences,
independently of game settings. Buttons, help, graphics results and ordinary
update/error states are translated; low-level OS diagnostics retain their text.
Resizing and Windows display scaling preserve the Play, graphics actions and
recovery controls. Long settings/results scroll within the left panel.

Updates are checked automatically when the launcher opens and every hour while
it remains open. Checks run in the background without blocking Play. An available
release adds a pulsing dot beside Updates and a download/version button beside
the narrower Play button. Installing replaces the download icon with a spinner
and a combined download percentage; the other controls are locked until it
finishes. Launcher updates then offer Restart. A failed check leaves Play usable.

Settings are shared with the game's Options screen. Renderer, upscaler,
upscaling quality, frame generation, path tracing and Ray Reconstruction are
available. Compatibility disables the dependent features. The game validates
and saves settings using its existing migrations and atomic file writer.
Saving, testing and updating are blocked while a game is running. Recovery
launches explicitly select Compatibility without saving the launcher's form.
The launcher automatically checks runtime hardware support on new systems: unsupported
DLSS/FSR options are hidden, unsupported frame generation is disabled, and
NVIDIA-only Ray Reconstruction is hidden on other GPUs. FSR uses the version
reported by the installed SDK, including supported non-AMD GPUs.
The status immediately below Play shows which SDK is being checked, then the
GPU that is ready. **Recheck graphics** is optional. Play stays available during
the first check; if it interrupts detection, completed SDK checks are saved and
the rest resume after the game exits.

On systems with more than one GPU, **Graphics card** offers Automatic (the
discrete GPU, independently of display connection and vendor order) or any
listed adapter. The choice is saved in `launcher-gpu.json` and takes effect
immediately; each adapter keeps its own saved capability result, so switching
back does not repeat a check. The game process can number Vulkan adapters
differently from the launcher (vendor SDK interposers reorder them on some
hybrid laptops), so the launcher never trusts its own index: each probe reports
the adapter that actually rendered, the launcher tries the remaining indices
until it matches, and the verified `--gpu-index` is remembered for probes and
normal Forward+ launches. OpenGL recovery uses the Windows/driver choice because
that renderer does not support this GPU-index flag.

Graphics probes run on a private, invisible Windows desktop, so no test window
or taskbar entry appears while capabilities are checked.

The Vulkan test runs the shipped game in a separate process with a 60-second
timeout. It draws and reads back a lit, shadowed scene without original game
files. It reports the actual renderer/API, adapter and hardware/SDK feature
availability. It detects engine fallback, unavailable features, crashes and
timeouts. It tests the selected upscaler; ray tracing, frame generation and
Ray Reconstruction are capability checks, not full performance benchmarks.
Hardware capabilities are cached in `launcher-capabilities.json`, keyed by the
selected adapter, enumerated adapters, driver/API versions, engine/runtime DLL
fingerprint, Windows version, hardware-scheduling setting and probe revision.
Moving the installation or updating unrelated game content keeps this cache.
A changed graphics environment rechecks it automatically. Interrupted SDK checks
are retried; completed SDK checks can be resumed from the partial cache. The manual graphics
test remains available for a particular settings combination. Diagnostic
logs are under the existing user folder's `logs/launcher` directory; **Logs**
also exposes the game's ordinary logs.

Startup reads current-format preferences and cached capabilities in one native
request. `launcher-settings.json` supplies the exported game's defaults and
compiled features, so it does not start a hidden game to read settings. Saving
current-format graphics choices atomically merges only those keys, preserving
other preferences and hotkeys. Old formats and crash recovery still use the
game's migration/recovery code.

`renderer_auto` in the settings tells a renderer nobody chose (a default, or
the game's own step back to Compatibility after a failed start) from the
player's choice. While it is true, or no renderer is saved, the reply says
`renderer_unset` and the launcher picks Vulkan once its graphics check passes.
Play, Save and the game's Options set it to false. Files saved before it
existed have no such key: Compatibility in them counts as not chosen, so the
launcher picks once more, and Vulkan counts as chosen. A launcher start
never steps back by itself: after a failed one the launcher offers
Compatibility mode.

With NVIDIA DLSS, Play passes `--graphics-sdk-features=` so the engine loads
only the DLSS features the settings use (Ray Reconstruction, Frame
Generation); NVIDIA's NGX sets up every loaded feature before the game window
appears. The graphics check validates without it and loads every feature.
Switching on a feature that a run left out offers the game's usual restart,
which loads all features again. Engines without this support ignore it.

Play does not run a graphics test or start another game to save current-format
preferences. The settings-file hash detects outside changes. The launch marker
suppresses the game's automatic renderer/hardware testing. The launcher stays
visible with Starting until the game window appears, and distinguishes process
creation, the visible window and the first fully constructed game frame.

## Build and check

On Windows, install Node.js 26 and use .NET Framework's included C# compiler.
Dependencies and the Electron runtime are pinned in `launcher/package-lock.json`:

```powershell
./tools/build_launcher.ps1 -Test
python tools/check_launcher.py --godot C:/tools/Godot_console.exe --render
```

The first command builds the Electron application, native helper, bootstrap and
release tool, then checks the interface at four window sizes in both languages,
language selection, graphics dependencies and cancellation. It also checks
startup/hourly polling, update progress locking, AMD/Intel option filtering,
hybrid GPU selection and index mapping, update signatures, package checksums, bounded downloads, unsafe archive paths,
interrupted updates, cancellation, activation, rollback and process argument
quoting. The second runs the actual game protocol with isolated user data;
omit `--render` on machines without a graphics device. Use `--exported` when
`--godot` points to a packaged `Demiurges.exe`.

`-NativeOnly -Test` builds and verifies the native components without npm.
After packaging, run `node launcher/electron/check.cjs --root BUILD/INSTALLATION`
to test the shipped application against its game, including a real Vulkan test,
settings writes, and both normal and Compatibility launches with isolated user
data. Add `--profiles PATH/TO/profiles.json` to measure startup with registered
original content, copied into isolated test preferences with intro movies off.
It closes only the game processes it starts. Screenshots are saved under
`build/launcher-electron-check`.

For the full first-install path, run
`node launcher/electron/check-install.cjs BUILD/RELEASE_DIRECTORY` after packaging.
It copies the standalone package into an isolated QA folder, serves the generated
signed release files through a test-only local HTTP transport, installs the real
game, then checks automatic GPU detection and game launch. The shipped application
is unchanged and still accepts only its pinned signature and HTTPS release URLs.
The test never publishes assets; `--profiles PATH` also works here.

Export a stock Windows game:

```powershell
python -m pip install zstandard==0.23.0
python tools/export_windows.py --godot C:/tools/Godot_console.exe --output build/windows-launcher-game
```

The Python package is only a build-time dependency for compressed pack audits;
Python 3.14's built-in zstd support or a `zstd` executable also works.

For the NVIDIA/AMD integration, add `--template PATH/TO/PATCHED_TEMPLATE.exe`
and `--sdk-runtime PATH/TO/RUNTIMES`. Build that template as described in
`engine_patches/godot-4.8/README.md`. The runtime directory must contain the
pinned SDK DLLs and their licences, as produced by the engine build tools or
an existing complete Windows release. Exporting verifies every SDK file's
SHA-256 against `tools/engine/*-sdk.json`. Stock exports remain supported and
explain that the vendor SDKs are unavailable.

## Package a release

The public update-verification key is embedded from
`launcher/windows/update-public-key.xml`. Its private counterpart must stay
outside the repository and release artifacts. This checkout's initial private
key was generated at `%LOCALAPPDATA%/Demiurges/release-signing/update-private-key.xml`.
Back it up securely; release builders need access to the same signing key.
Do not regenerate it for each build: installed launchers trust the existing
public key. A future key rotation needs an update signed by the old key first.

```powershell
./tools/package_windows.ps1 `
  -GameDirectory build/windows-launcher-game `
  -SigningKey "$env:LOCALAPPDATA/Demiurges/release-signing/update-private-key.xml" `
  -Output build/windows-launcher-release
```

The output directory must be empty. The game version is read from
`game/project.godot`; `-Version` can override it, but must match the exported
game's response. Packaging executes the game protocol with isolated user data
and refuses an older export without launcher support. Keep the engine, PCK,
native DLLs, vendor runtimes and licences together in the input export.

A release that has to be published again under the same version gets a build
number: add it to `GameBuilds` in `ReleaseTool.cs` and raise the launcher
version. The number goes into the package and the signed manifest, and a
launcher from 1.0.11 on offers a build above the one installed as an update.

The release publisher includes these four generated files in the matching
`vVERSION` GitHub release:

- `Demiurges-VERSION-windows-x86_64.zip`: full first-install distribution.
- `Demiurges-Launcher-LAUNCHER_VERSION-windows-x86_64.zip`: the single launcher download, used for both fresh installations and automatic launcher updates.
- `Demiurges-VERSION-game-windows-x86_64.zip`: complete game update.
- `launcher-update.json`: RSA/SHA-256 signed metadata for both components.

Extract the launcher ZIP in full into a folder, then run `Demiurges Launcher.exe`.
It includes the complete Electron runtime and `current.json`, so it opens without
the game installed. The updater downloads this exact same signed ZIP and selects
the runtime from its `launcher/VERSION` directory. There is no separate standalone
asset or internal launcher update archive.

For normal releases, export the other platforms into an assets folder, commit
and push the release tag, then use the publisher. It builds and includes the
Windows launcher packages automatically, generates `SHA256SUMS`, uploads to a
draft release, verifies every GitHub asset digest and only then publishes:

```powershell
./tools/publish_release.ps1 `
  -GameDirectory build/windows-launcher-game `
  -AssetsDirectory build/release-assets `
  -NotesFile build/release-notes.md
```

The assets folder must also contain the matching Android, Linux, macOS and Web
packages. `-WindowsPackages` can reuse a previously built and tested Windows
package directory; its signature, versions and hashes are still verified.
`-PrepareOnly` validates local artifacts without uploading; `-StageOnly` uploads
and verifies the draft without publishing. Existing published assets are not
replaced unless `-ReplacePublished` is explicitly supplied. That option also
removes launcher ZIPs the new feed no longer names (the obsolete standalone ZIP,
or the previous launcher version when a release is republished with a newer launcher). The signing key defaults to the
local path above, or can be provided with `-SigningKey`. Keep using this command for future releases so the
launcher feed cannot be omitted from an otherwise complete game release.

The publisher adds the recommended launcher download and offline/other-platform
links above the supplied release notes automatically.

Packaging alone does not publish anything. The launcher checks the latest release's
`launcher-update.json` on startup, hourly, and on request. A release without that asset shows
an explanatory message and leaves Play available. Increase the game version
for changed game packages and the launcher version in `launcher/package.json`,
its lockfile, `LauncherHost.cs`, `ReleaseTool.cs` and the HTTP user agent for
launcher releases. The fixed
bootstrap and installation schema remain version 1.
When changing capability detection semantics, increase the capability revision
in `LauncherHost.HardwareKey` to invalidate old GPU results.

## Installation and updates

```text
Demiurges Launcher.exe          stable entry point
current.json                   active version directories
launcher/1.0.0/Launcher.exe     replaceable launcher application
launcher/1.0.0/resources/       UI archive and native LauncherHost.exe
launcher/1.0.0/...              complete matching Electron runtime and licences
game/VERSION/Demiurges.exe      game, PCK and matching runtime libraries
```

In the launcher-only ZIP, `current.json` contains only `schema` and `launcher`;
the `game` entry and folder are added atomically after installation. No settings
helper or GPU probe runs before then. If an installed game's EXE or PCK is missing,
the launcher also offers installation, even when the published version matches.
The first successful installation has no previous game to roll back to.
When updating, the runtime's version and receipt must match the signed release.
Only that runtime is activated in a new versioned child directory. The archive's
bootstrap and fresh-install `current.json` are discarded; they never replace the
player's active state, game path or rollback target.

Use a writable directory; the launcher never requests administrator access.
Downloads use HTTPS and require a valid pinned-key signature, exact package
size and SHA-256. Extraction rejects traversal, Windows device names, duplicate
files and symbolic links, and bounds the expanded size. All requested packages
are prepared in fresh directories before `current.json` is atomically switched.
Cancellation or failure keeps the active versions. The stable entry point
starts the selected launcher, so updating the launcher needs no replacement of
a running executable. After a launcher update, **Restart launcher** starts the
new version after the current process exits.

The previous game remains installed and **Restore previous version** switches back
to it. Saves, imported originals and settings stay in the existing Godot user
directory. Game rollback does not roll back save formats; a future release
with an incompatible save migration needs its own migration/recovery policy.
Unused version directories are retained; automatic pruning is not implemented.

The settings protocol is `--launcher-settings=REQUEST.json` with actions
`read`, `validate`, `write`; the graphics protocol is
`--launcher-probe=REQUEST.json` with action `probe`. Requests include
`protocol: 1`; responses are atomically written to `REQUEST.json.result.json`.
Helpers bypass the game scene, original-content setup and crash markers.
Game launches carry `--launcher-start` so the game's automatic renderer
selection does not override the explicit normal or recovery launch.
Ordinary direct game startup and the existing hardware check are unchanged.
