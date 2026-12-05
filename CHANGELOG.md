# Changelog

## 2.1.1 - 2026-12-05

- README screenshot of renctop from a real 4-file run, with host, times, file names, paths and interfaces blurred
- docs/renctop.md: how renctop is built, the status file contract, and how to fork it for other jobs

## 2.1.0 - 2026-12-05

- **renctop**: live terminal dashboard (htop / bpytop style) for renc runs. Files with state, progress, fps,
  speed and ETA, overall ETA, live log; GPU busy / media engines / VRAM / clock / watts / fan without root
  (RC6, DRM fdinfo, hwmon); CPU per thread, RAM, scratch, disk IO per disk and for renc itself, network.
  Read-only: open and quit any time. Works from logs for older runs; `--once` and `--ascii` modes
- renc writes a live status file (`~/.local/state/voidecoder/run-<pid>.json`) every second for renctop,
  with encoder fps / speed / bytes from ffmpeg's progress output
- `--bg` points to `renctop`; install.sh links it into `~/.local/bin`

## 2.0.1 - 2026-12-05

- Error messages show ffmpeg's real error lines instead of libva driver chatter (`libva info: ...`)
- A failed quality-probe encode is retried once on the GPU before falling back to CPU decode
- ETA is computed from the encode rate over the last minute and hidden for the first 15 s,
  so it no longer jumps from hours to minutes at the start

## 2.0.0 - 2026-12-05

Course change: the main job is now making recordings editable in Adobe Premiere (which cannot import AV1).

- **Default output is HEVC Main10 in .mp4** (`hvc1` tag, 1 s keyframe interval for smooth scrubbing)
- `-c/--codec`: `hevc` (default), `h264` (8-bit SDR, HDR is tonemapped), `av1` (compact .mkv),
  `prores` (ProRes 422 HQ .mov), `dnxhr` (DNxHR HQX .mov)
- An AV1 source is never copied into HEVC/H.264 output; the video stream is only copied when the source already
  is in the output codec. If the floor is unreachable, the best tested quality is used instead of copying
- CPU lane uses x265 / x264 / SVT-AV1 to match the codec
- `-f mov`; mp4 audio that mp4 cannot hold is converted to AAC 320k
- New `-h` help: grouped options, codec table, presets and examples; `--list-presets` also lists codecs
- README: output codec table, Premiere FAQ, updated cookbook

## 1.2.0 - 2026-12-05

- Phone video: rotation / portrait tags are kept and pixels are never turned (`-noautorotate` everywhere,
  including the quality probe), VFR timestamps kept, HLG/HDR10 kept
- Odd frame sizes are cropped by one pixel (4:2:0 needs even sizes) instead of failing
- More input types: `.mts .3gp .mpg .mpeg .wmv .mxf .ogv`
- `--info` shows portrait, rotation, VFR and odd-size flags
- `-t/--target DB` sets your own SSIM floor; `--cpu-only` encodes everything with SVT-AV1
- Safety: an implausible SSIM ceiling (< 15 dB) is treated as a broken measurement and the original is kept;
  the grain ceiling can lower a preset's floor by at most 4 dB
- mp4 output keeps custom metadata tags (location, camera) via `use_metadata_tags`
- README: command cookbook, source support table, FAQ

## 1.1.0 - 2026-12-05

- Grainy / noisy sources (film grain, lens effects, high frame rate captures) cap SSIM even at
  near-lossless settings. renc now measures that ceiling and holds the file to the ceiling minus
  the preset's allowance (hög 0.6 dB, medel 1.5 dB, snabb 3 dB) instead of giving up and copying
- Frame timing is passed through explicitly (`-fps_mode passthrough`): frame rate and VFR timestamps are never changed
- Quality search reuses earlier sample measurements instead of encoding the same q twice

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
