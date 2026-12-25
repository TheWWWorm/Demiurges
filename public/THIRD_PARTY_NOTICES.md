# Third-party notices

The MMP texture decoder and Nival registry reader in `src/content/` are adapted
from the Apache-2.0 licensed Cursed Lands engine by TheWWWorm. Their source is
maintained at https://github.com/TheWWWorm/CursedLands . The FIG mesh layout and
coordinate conversion also follow that engine and direct inspection of the user’s
original Etherlords files. See LICENSE.md.

The optional adventure terrain detail in `src/render/adventure_terrain.gdshader`
adapts the texture-derived relief and bounded contrast technique from the
Apache-2.0 licensed Cursed Lands engine by TheWWWorm, for Etherlords' tile atlas.

The path tracer in `addons/godot_pathtracer` is the Apache-2.0 licensed
godot-pathtracer by TheWWWorm, which began as this engine's own.

The optional shadow filtering follows the quality-setting approach of the
Apache-2.0 licensed Cursed Lands engine by TheWWWorm.

Godot is distributed under the MIT license and its own third-party notices.
Original Etherlords and Etherlords II content is supplied by the player and is
not part of this engine’s source or license.

## Windows launcher

Electron and Chromium carry their own licences and third-party notices, shipped
in the complete Windows launcher runtime (`LICENSE`, `LICENSES.chromium.html`).
The launcher's supplied Etherlords promotional illustration is separate from
the engine's Apache-2.0 code license; original rights remain with their holders.
The Demiurges wordmark was generated for this launcher using the supplied cover
as a lettering-style reference. See `launcher/assets/README.md` for provenance.

The Lua 4.0 binary reader and virtual-machine semantics in `src/content/lua_*.gd`
are a new Godot adaptation informed by Lua 4.0's `lundump.c`, `lopcodes.h`, and
`lvm.c`, copyright (C) 1994–2000 TeCGraf, PUC-Rio. This is an altered implementation,
not the original Lua runtime. The original permission notice is included in
`licenses/Lua-4.0.txt`. Reference source: https://www.lua.org/ftp/lua-4.0.tar.gz .

The custom-map script compiler `game/native/el_lua.c` builds the unmodified Lua 4.0.1
parser and code generator in `game/native/lua40/` (copyright (C) 1994–2000 TeCGraf,
PUC-Rio; permission notice in `game/native/lua40/COPYRIGHT` and `licenses/Lua-4.0.txt`).
`src/content/lua_compiler.gd` is a GDScript adaptation of the same compiler.

## Bink movie decoder

`src/content/bink.gd` and `src/content/bink_audio.gd` are GDScript ports of the
Bink container, video and audio decoders of FFmpeg (`libavformat/bink.c`,
`libavcodec/bink.c`, `libavcodec/binkdsp.c`, `libavcodec/binkdata.h`,
`libavcodec/binkaudio.c`; Konstantin Shishkov, Peter Ross and the FFmpeg
developers), taken from the Cursed Lands engine by TheWWWorm, where they were
first ported. These two files are licensed under the
[GNU Lesser General Public License 2.1](licenses/LGPL-2.1.txt) (or later), not
under the project's Apache-2.0 license. Their FFmpeg reference source is
available at https://ffmpeg.org/download.html .

The movie cache (`src/content/movie_cache.gd`) and movie player
(`src/render/movie_player.gd`) are adapted from the Apache-2.0 licensed Cursed
Lands engine by TheWWWorm. See LICENSE.md.

## Allods ability symbols

`assets/allods/ability-symbols.png` was drawn for this engine with the image
generation built into Codex CLI, from text alone. It contains no game art. The
sheets and prompts are in `art_sources/allods-ability-icons/`.

## Lost in Astral discs

The disc and installer readers in `src/allods/disc_archive.gd`, `astral_discs.gd` and
`game_import.gd` are adapted from the Apache-2.0 licensed Cursed Lands engine by
TheWWWorm. The InstallShield cabinet layout follows
[Unshield](https://github.com/twogood/unshield):

```
InstallShield cabinet format reference: Unshield
https://github.com/twogood/unshield

Copyright (c) 2003 David Eriksson <twogood@users.sourceforge.net>

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Installer decoder

The GOG installer reader (`src/content/inno_setup.gd`, `src/content/lzma.gd`) is
adapted from the Apache-2.0 licensed Cursed Lands engine by TheWWWorm. Its LZMA
decoder, and the compiled copy in `native/el_lzma.c`, follow Igor Pavlov's
public domain reference decoder (`LzmaSpec.cpp` in the LZMA SDK,
https://www.7-zip.org/sdk.html); the LZMA2 framing follows xz's public domain
`lzma2_decoder`. `native/include/gdextension_interface.h` is part of Godot and
is distributed under Godot's MIT license.

## Logs and crash reports

The crash report (`src/content/crash_report.gd`) and its box
(`src/render/crash_report_box.gd`) are adapted from the Apache-2.0 licensed
Cursed Lands engine by TheWWWorm. See LICENSE.md.

## Optional NVIDIA DLSS and Reflex

The Windows build with graphics SDKs includes NVIDIA Streamline 2.14.16 and its
signed production components for NVIDIA DLSS (Super Resolution, DLAA, Ray
Reconstruction and Frame Generation), NGX and NVIDIA Reflex, under their
respective licenses in `licenses/NVIDIA/`. They are not covered by the
project's Apache-2.0 license. Streamline's integration code is MIT licensed.
This software contains source code provided by NVIDIA Corporation. Other
builds (the Compatibility renderer, the browser, Android, Linux, macOS and the
ordinary Windows build) contain none of these components.

NVIDIA, the NVIDIA logo, GeForce RTX and DLSS are trademarks and/or registered
trademarks of NVIDIA Corporation in the U.S. and other countries. The GeForce
RTX artwork in `game/assets/branding/vendors/` and the splash variants made
from it (`game/assets/branding/splash-graphics.png`, `splash-nvidia.png`) are
excluded from the project's Apache-2.0 license; see
`game/assets/branding/vendors/NOTICE.md`. They are shown on the splash screen
and in the credits with NVIDIA's approval.

## Optional AMD FSR

The Windows build with graphics SDKs includes the signed AMD FidelityFX SDK
2.4.0 Vulkan loader, upscaler and frame-generation libraries
(`amd_fidelityfx_*_vk.dll`) for AMD FSR 3.1 and FSR 4 upscaling and frame
generation. Their license and third-party notices are supplied under
`licenses/AMD-FidelityFX/`. These binaries retain their own terms and are not
relicensed under the project's Apache-2.0 license. The SDK API headers retain
their original MIT notices.

AMD, the AMD Arrow logo, AMD FSR and combinations thereof are trademarks of
Advanced Micro Devices, Inc. The official AMD FSR Upscaling and AMD FSR Frame
Generation lockups in `game/assets/branding/vendors/` and the splash variants
made from them (`splash-graphics.png`, `splash-fsr.png`) retain AMD's
trademark rights and are not covered by the project's Apache-2.0 license.

## Real-ESRGAN weights (sharper art)

`game/native/models/realesr-general-x4v3.bin` holds the weights of the
realesr-general-x4v3 model of Real-ESRGAN by Xintao Wang et al.
(https://github.com/xinntao/Real-ESRGAN, release v0.2.5.0), converted to
16-bit floats without other changes. They are licensed under the BSD 3-Clause
License. Its text is in `licenses/Real-ESRGAN.txt`. The CPU implementation of
SRVGGNetCompact is in `game/native/el_assets.c`.
The game uses them only on the player's own computer, to enlarge the
original games' icons, interface art, and eligible textures that the player supplies.

## Vulkan inference for sharper art

`game/native/bin/el_upscale_gpu.dll` links
[Tencent ncnn 20261020](https://github.com/Tencent/ncnn/releases/tag/20261020)
and its bundled glslang library. Their license texts are in `licenses/ncnn.txt`
and `licenses/glslang.txt`.
