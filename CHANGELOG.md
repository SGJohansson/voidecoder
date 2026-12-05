# Changelog

## 1.0.0 - 2026-12-05

First release.

- `renc INPUT... OUTDIR` batch AV1 re-encoder, Intel Arc QSV (`av1_qsv`) with 2 parallel GPU sessions
- CPU lane with SVT-AV1 that only takes work it can finish before the GPU lanes run dry
- Presets `snabb`, `medel`, `hog` defined as SSIM floors relative to the source, plus `auto`
- Per-file quality search: keyframe-aligned sample cuts, SSIM vs source, bisection to the highest passing q
- Keeps the original video stream when re-encoding cannot meet the floor or would not be smaller
- HDR10/HLG passthrough with mastering metadata; `-sdr` tonemaps to BT.709 on the GPU
- NVMe staging for sources on spinning disks / network shares, serialized HDD reads and writes
- detox-style output names with `.` for whitespace: `name-encoded-YYYY.MM.DD-NNNN.mkv`
- `--bg` background mode with logs in `~/.local/state/voidecoder/`, GPU lock so runs queue up
