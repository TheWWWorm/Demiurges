# Godot 4.7 engine patches (Windows Vulkan template)

Patches for the Windows x86_64 export templates that add NVIDIA Streamline
(DLSS, DLAA, Ray Reconstruction, DLSS Frame Generation, Reflex) and AMD
FidelityFX (FSR 3.1 / FSR 4 upscaling and frame generation) to the Forward+
renderer on Vulkan. Other platforms use the stock templates.

- Base: Godot `4.7-stable`, commit `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`.
- Apply in file-name order (`git apply` or `git am`):
  1. `0001` graphics SDK seam header (`drivers/vulkan/graphics_sdk_vulkan.h`)
  2. `0002` seam wiring in the Vulkan context and device drivers
  3. `0003` Streamline owner (`drivers/streamline`, `use_streamline`, startup owner reader)
  4. `0004` `SCALING_3D_MODE_DLSS`, `Viewport.frame_generation`, ray reconstruction inputs
  5. `0005` background temporal scene shader preparation
  6. `0006` DLSS effect
  7. `0007` `SCALING_3D_MODE_FSR_SDK` availability hook
  8. `0008` requested owner in the seam
  9. `0009` shared owner value, provider feature chain
  10. `0010` FidelityFX (`drivers/fsr_sdk`, FSR effect, `use_fsr_sdk`)
  11. `0011` worker tasks nobody waited for release their callables before
      the script languages exit (stock 4.7 crashes at exit otherwise)
  12. `0012` Streamline's `slInit` (seconds of NVIDIA NGX startup) runs on a
      worker thread beside the rest of engine setup; the first
      presentation-owner query waits for it
  13. `0013` `--graphics-sdk-features=` (`rr`, `fg`) loads only the optional
      DLSS features a launcher start uses; `get_status()` reports
      `rr_loaded` / `fg_loaded`
  14. `0014` snapshots mutable images before asynchronous texture uploads,
      preserving their pixel data until the render worker consumes it
  15. `0015` returns the main rendering device to the main thread after the
      render worker exits, before the display server destroys the device
  16. `0016` a freed material leaves the material update queue under the
      queue's lock. With the separate render thread, the main thread creates
      materials (and queues them) while the render thread frees others; the
      unlocked unlink in the element's destructor could leave a freed
      material at the head of the queue, and the next update looped on it
      forever (a flood of `self_list.h` add/remove errors, then a hang)
- SDK headers are not part of the series. `tools/engine/prepare_streamline_sdk.py`
  and `tools/engine/prepare_fsr_sdk.py` install them (and stage the signed
  runtime DLLs and licences) from the pinned, hash-checked SDK releases.

Build flags (MinGW cross-build):

```
platform=windows arch=x86_64 target=template_release production=yes
optimize=speed lto=none debug_symbols=no use_mingw=yes use_static_cpp=yes
d3d12=no vulkan=yes use_streamline=yes use_fsr_sdk=yes
module_mono_enabled=no module_openxr_enabled=no accesskit=no
```

`tools/engine/build_windows_template.sh WORK_DIR OUTPUT_DIR` does all of the
above for `template_release` and `template_debug`.

Patches `0014` and `0015` retain the fixes exercised by the isolated Godot
4.7.2 threaded-rendering development build. Their source changes were checked
against this exact 4.7 base after all thirteen SDK patches; the numeric patch
loop already applies them in order. The development editor does not contain
the SDK stack and must not replace an SDK export template. Rebuild and validate
both templates with the SDKs, native lifecycle checks and matched performance
measurements before explicitly enabling separate rendering in an export.
The series does not change the project's default thread model.

The graphics SDK that owns presentation is read at startup from
`user://graphics_sdk.cfg` (`[startup] owner = "nvidia"`, `"amd"` or `""`);
`--graphics-sdk=<owner>` overrides it. With the NVIDIA owner,
`--graphics-sdk-features=dlss[,rr][,fg]` limits which optional DLSS features
load (NGX sets up each loaded feature before the window appears); without it,
or with `all`, every feature loads. Streamline starts only for `nvidia`,
FidelityFX frame generation only for `amd`; FSR upscaling works with any owner.
