# mpv portable config

A portable mpv configuration for Windows: high-quality playback of regular
and stereoscopic VR video, using NVIDIA/AMD hardware decoding and GPU
processing wherever the hardware, codec and driver allow it.

## Goals

- Support the widest practical range of formats, codecs, resolutions and
  video types.
- Use the GPU for maximum practical image quality with acceptable
  smoothness and minimal needless CPU load.
- Stay portable: mpv.exe and the whole config live side by side, with no
  mandatory global installation.
- For VR, provide a clean one-eye flat preview of the source — no automatic
  restoration, upscaling, denoising or sharpening beyond the necessary
  reprojection itself.

These are goals, not a guarantee of hardware support for every codec on
every GPU. Available modes depend on the GPU model, driver, bit depth,
chroma subsampling and the mpv/FFmpeg build. Sources the hardware decoder
does not support fall back to software decoding.

## Structure

```text
mpv/
├── mpv.exe
├── mpv-forward.exe             Single-instance launcher shim
└── portable_config/
    ├── mpv.conf                Main settings
    ├── input.conf              Keyboard and mouse bindings
    ├── profiles.conf           Quality and audio profiles
    ├── vr_profiles.conf        GPU VR -> flat reprojection profiles
    ├── scripts/
    │   ├── vr-detect.lua        VR profile selection (filename + Ctrl+V)
    │   ├── vr-look.lua          Look-direction control while previewing
    │   ├── ffprobe-info.lua     Copy file metadata to clipboard (Ctrl+I)
    │   ├── color-temp.lua       Color temperature control
    │   ├── custom-scripts.lua   Small helpers (show-shaders, smart paste, PiP)
    │   └── uosc/                uosc UI (upstream, LGPL-2.1)
    ├── shaders/
    │   ├── vr-flat.glsl         VR reprojection shader
    │   └── ...                  Upscale/restore/denoise/sharpen shaders
    ├── script-opts/
    ├── fonts/
    └── tools/
        ├── bootstrap.ps1        Dev dependency installer (PS 5.1)
        └── mpv-forward/         Shim source + file-association scripts
```

Only the main files are shown. `~~/` in mpv settings refers to the
configuration directory. The `_excluded/` directory holds files that are
not part of the release payload (see `_excluded/README.md`).

## Requirements and usage

- An mpv build for Windows with `gpu-next` and the hardware decoder you need.
- A current NVIDIA or AMD driver.
- `ffprobe` on `PATH` for the `Ctrl+I` metadata copy feature.

From the mpv directory:

```cmd
mpv "X:\Path\To\Video.mp4"
```

In PowerShell, invoke the program path with `&` and prefer single-quoted
paths containing `$`.

For single-instance behavior (files open in the already-running player via
its IPC pipe) and Windows file associations, use `mpv-forward.exe` — see
`tools/mpv-forward/README.md` and `Register-MpvForward.ps1`.

## Hardware playback

- Regular video: `vo=gpu-next`, `gpu-api=vulkan`, `hwdec=vulkan`.
- Auto quality profiles pick scaling and extra shaders for regular video.
- VR preview: `vo=gpu-next`, `gpu-api=d3d11`, `hwdec=d3d11va` plus GPU
  reprojection — no CPU `v360` filter and no `hwdownload`.
- Verified with hardware decoding on an NVIDIA GeForce RTX 3070; AMD
  compatibility and optimal backend selection per GPU still need testing.

## VR: clean flat preview

Baseline VR mode shows the source without extra restoration, denoise,
sharpen or neural-upscale shaders. The only transformation is VR -> flat
reprojection via `shaders/vr-flat.glsl`, so the output is convenient to
evaluate on a regular monitor. "Without shaders" means without extra
enhancement shaders — the reprojection itself and the renderer's normal
color conversion/scaling still apply; the result is not a bit-exact copy.

### Automatic detection

VR auto-detection runs **only for `.mp4` filenames** (case-insensitive);
other extensions never enable VR automatically. Filename markers are
parsed on load — no ffprobe probing, so playback starts immediately.
When a file cannot be recognized, it plays as regular video.

Manual control: `Ctrl+V` toggles the preview. Enabling it detects the
mode from the filename (any extension) and falls back to the last used
mode (default `vr180`). `Ctrl+Shift+V` cycles all preview modes manually
(`vr180` → `360-sbs` → `180-tb` → `tb` → `360-mono` → `180-mono` →
`fisheye190` → `fisheye200` → `none`). Manual selection lasts until the
file ends. Mono modes are only reachable via manual cycling.

| Filename marker | Interpretation |
| --- | --- |
| `180_3dv`, `180_TB`, `180_OU` | VR180, top/bottom eyes |
| `360_OU`, `360_TB`, `360_3dv` | VR360, top/bottom eyes |
| `180_3dh`, `180_SBS`, `VR180_SBS_LR` | VR180, side-by-side eyes |
| `360_3dh`, `360_SBS` | VR360, side-by-side eyes |
| `fisheye200`, `mkx200` | Fisheye 200°, SBS |
| `fisheye`, `mkx` | Fallback fisheye 190°, SBS |

The first eye in the layout is shown (left for SBS LR, top for TB).
The console reports the detection basis: `VR detection: vr180 (filename)`.

### Controls

| Action | Binding |
| --- | --- |
| Toggle flat preview | `Ctrl+V` |
| Cycle VR modes manually | `Ctrl+Shift+V` |
| Copy file metadata (ffprobe JSON) | `Ctrl+I` |
| Rotate VR camera | Hold `Alt` + left button and drag |
| Recenter view | `Ctrl+Backspace` |
| Fullscreen | Double-click left button |
| Screenshot with GPU reprojection | `Ctrl+S` (`screenshot window`) |
| Ordinary screenshot (pre-shader) | `s` / `Shift+S` |
| Toggle PiP window | `Alt+P` |
| Paste path/URL from clipboard | `Ctrl+B` (replace) / `Ctrl+Shift+B` (append) |
| Show active shaders | `Ctrl+Alt+S` |

VR bindings are active only while the reprojection shader is loaded.
Screenshots are saved as PNG; `screenshot window` captures the GPU result
(current view and output size), not the full source VR frame.

All letter bindings are duplicated for the Russian keyboard layout —
mpv binds Unicode characters, not physical keys, so `Ctrl+м` mirrors
`Ctrl+V`, `Ctrl+ш` mirrors `Ctrl+I`, and so on.

## Development tooling

`tools/bootstrap.ps1` is a developer-side downloader (Windows x64,
PowerShell 5.1+) that provisions a player directory with the latest stable
mpv MSVC build, a static FFmpeg build and this config, with SHA-256 and
Git blob verification, backups and rollback. It is a test/provisioning
tool, not the final product installer:

```powershell
.\tools\bootstrap.ps1 -Destination 'D:\Players\mpv' -PlanOnly
.\tools\bootstrap-tests.ps1   # offline tests
```

`tools/mpv-forward/` builds the single-instance shim (`cargo build
--release`), registers video file associations in HKCU
(`Register-MpvForward.ps1`, using SetUserFTA for protected UserChoice
defaults), copies mpv's icon resources (`Copy-MpvIcon.ps1`) and can remove
stock Windows players (`RemoveStockPlayers.ps1`).

## Release plan

The intended first public release is a compiled installer (Inno Setup or
equivalent) built by GitHub Actions and published in GitHub Releases:
our config plus a dependency-detection wizard, **without** bundling or
auto-downloading third-party binaries. mpv is required; missing ffprobe
or ffmpeg allow a playback-only install with explicit limitations.
Components without a verified upstream license are kept under `_excluded/`
and are not part of the payload.

This is a plan, not implemented behavior — the installer project and CI
workflows do not exist yet.

## Verifying changes

Quick playback smoke test:

```cmd
mpv "X:\Path\To\Video.mp4" --frames=5 --no-audio --keep-open=no --autocreate-playlist=no --save-position-on-quit=no
```

Check the VR detection message, profile selection, the hardware-decoding
line and the absence of shader/filter errors. For auto-profile changes,
also verify VR -> different-VR -> regular video transitions. A short run
does not replace visual evaluation and longer performance testing.

Goals and technical context for future sessions live in `AGENTS.md`.

## License

Own files (configs, `scripts/vr-detect.lua`, `scripts/vr-look.lua`,
`scripts/ffprobe-info.lua`, `scripts/color-temp.lua`,
`scripts/custom-scripts.lua`, `shaders/vr-flat.glsl`, documentation) are
released under **GPL-3.0-or-later** — see `LICENSE`.

Bundled third-party components (shaders, Lua scripts, uosc fonts and code)
remain under **their own licenses** — MIT, LGPL-2.1/3.0+, GPL-2.0/3.0,
MPL-2.0, BSD-2-Clause; copyright headers are preserved as the required
attribution. Full inventory: `THIRD_PARTY.md`; license texts: `licenses/`.

The mpv binary itself (GPL-2.0+/LGPL-2.1+) is not distributed by this
repository; install it from the official source.
