# Excluded from the release payload

Files in this directory are NOT part of the public mpv configuration payload.
They are kept for reference and local use only.

## Restoration / capture workflow (moved to playback-only scope)

The VR restoration and reverse-capture/export workflow lives in the private
`taitoz/vfx` repository. This repo covers playback configuration only.

- `vr_rst.conf` — manual VR restoration chain profile
  (FSRCNNX -> nlmeans -> SSSR -> SSimDownscaler), invoked via
  `mpv --profile=vr_rst` when the file is included.
- `vr_vsr.conf` — RTX VSR profile tuned for ffmpeg capture.
- `tools/hardware_and_system_configuration_guide.md` — obsolete hardware guide.

## License-blocked components

These files lack a verified upstream license (treated as all-rights-reserved)
and must not be redistributed in the public release. See `THIRD_PARTY.md`.

- `scripts/evafast.lua` + `script-opts/evafast.conf` — no license declared upstream
- `scripts/reload.lua` — unverified upstream
- `scripts/ytsub.lua` + `script-opts/ytsub.conf` — unverified upstream
- `scripts/cycle-commands.lua` — unverified upstream
- `shaders/Film grain/` — unverified upstream

Key bindings that referenced these scripts were removed from `input.conf`
alongside the move: Ctrl+R/Ctrl+к (reload), Alt+y/Alt+Y + Alt+н/Alt+Н (ytsub),
Alt+p/Alt+з (PiP toggle via cycle-commands).

Note: removing the scripts disables the corresponding features in the live
config. Copy files back to their original locations to restore them locally.
