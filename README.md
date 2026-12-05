<p align="center">
  <img src="assets/banner.svg" alt="voidecoder - AV1 re-encoder for game and screen recordings" width="100%">
</p>

<p align="center">
  <a href="https://github.com/SGJohansson/voidecoder/releases"><img alt="release" src="https://img.shields.io/github/v/release/SGJohansson/voidecoder?style=flat-square&color=00ff41&labelColor=050505"></a>
  <img alt="codec" src="https://img.shields.io/badge/codec-AV1-d70a53?style=flat-square&labelColor=050505">
  <img alt="gpu" src="https://img.shields.io/badge/GPU-Intel%20Arc%20QSV-20e7ff?style=flat-square&labelColor=050505">
  <img alt="python" src="https://img.shields.io/badge/python-3.10%2B-a9b2bb?style=flat-square&labelColor=050505">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-7d8894?style=flat-square&labelColor=050505">
</p>

**voidecoder** (`renc`) batch re-encodes game and screen recordings, such as AMD ReLive / Adrenalin,
OBS, ShadowPlay or phone video, into compact **AV1**. It runs on a Linux box with an **Intel Arc GPU (Quick Sync)**,
keeps the **CPU** busy with **SVT-AV1** when that speeds up the batch, and **measures quality against the source**,
so a file never drops below the quality floor you pick.

```text
user@arcbox:~# renc ~/rec/*-videos.mkv ~/encoded
```

---

## Why

Recording software spends bits freely. AMD ReLive writes 1440p60 AV1 at around 44 Mbit/s and gives you little control
over quality. A slower, smarter encoder can keep what you see at a fraction of the size. voidecoder does that on a
second machine, so your gaming PC stays free.

- **Quality floor, not guesswork.** Every preset is an SSIM target relative to the source. Before each encode,
  voidecoder encodes sample clips and bisects to the most compressed setting that still meets the target.
- **Never worse than it has to be.** Grainy sources can cap SSIM even at near-lossless settings; then the target
  becomes that ceiling minus the preset's allowance, so you only lose what compression forces. If the result
  would still not be smaller, the original video stream is kept untouched (lossless remux).
- **Frame rate is sacred.** Timestamps pass straight through: 60 stays 60, 90 stays 90, VFR stays VFR.
- **GPU + CPU.** Two parallel `av1_qsv` sessions saturate an Arc A770. A third lane runs SVT-AV1 on the CPU,
  but only takes a file it can finish before the GPU runs out of work, so it never becomes the slow tail.
- **HDR aware.** HDR10 / HLG sources stay HDR, with 10-bit, BT.2020, PQ/HLG and mastering metadata kept.
  Add `-sdr` to tonemap to SDR on the GPU.
- **Kind to spinning disks.** Sources on HDD or network shares are prefetched one at a time to NVMe scratch,
  and finished files are written back one at a time, so parallel encoders never make the disk thrash.
- **Safe.** It never overwrites or deletes anything. Output is written as `.part` and checked
  (duration and audio tracks) before it gets its final name.

## Quick start

```bash
git clone https://github.com/SGJohansson/voidecoder.git
cd voidecoder && ./install.sh          # ffmpeg + Intel media driver, links renc into ~/.local/bin

renc --info recording.mkv              # what auto would do
renc ~/rec/*.mkv ~/encoded             # encode, auto preset
renc -p medel --bg ~/rec ~/encoded     # whole folder, in the background
tail -f ~/.local/state/voidecoder/renc-*.log
```

The last argument is always the output directory. Inputs can be files, globs or folders (searched recursively).

## Presets

| Preset | Aliases | SSIM floor vs source | GPU (av1_qsv) | CPU (SVT-AV1) | Typical result* |
|---|---|---|---|---|---|
| `hog` (hög) | `high`, `stor` | 23.0 dB (0.995) | `veryslow`, ~2.5x realtime | preset 7 | transparent, largest |
| `medel` | `medium`, `sparsam` | 21.0 dB (0.992) | `slow`, ~4.5x realtime | preset 8 | ~55-60% of source |
| `snabb` | `fast`, `low`, `låg` | 18.5 dB (0.986) | `veryfast`, ~6.5x realtime | preset 10 | ~25-30% of source |
| `auto` | default | picks one of the above | | | |

\* 1440p60 ReLive gameplay at 25 Mbit/s HEVC on an Arc A770. Menus and slow scenes shrink far more (down to 5%).

Each preset has an HDR and an SDR form, chosen from the source. Force it with a suffix:

| Spec | Effect |
|---|---|
| `-p hog` | HDR source stays HDR10/HLG, SDR stays SDR |
| `-p medel-sdr` | HDR source is tonemapped to SDR (BT.709) on the GPU |
| `-p snabb-hdr` | same as `snabb`: an SDR source cannot gain HDR, so it stays SDR |

All output is 10-bit AV1, even from 8-bit sources, because that costs nothing and removes banding.

### Auto mode

Auto picks the **cheapest preset whose quality class is at least the source's**, never below it.
It measures how many bits the source spends per pixel per frame, normalised to AV1 efficiency
(H.264 counts 0.55, HEVC 0.8, VP9 0.85, AV1 1.0):

| Source bits/pixel (AV1 equivalent) | Preset | Example |
|---|---|---|
| ≥ 0.08 | `hog` | ReLive 1440p60 AV1 at 44 Mbit/s → 0.20 |
| 0.04 to 0.08 | `medel` | 1080p60 AV1 at 6 Mbit/s |
| < 0.04 | `snabb` | already lean sources |

Resolution, frame rate and bit depth are never reduced. The SSIM search then fixes the actual setting per file.

## How it works

```text
             ┌──────────── prefetch (one HDD read at a time) ────────────┐
inputs ──►   │ HDD / SMB  ──►  NVMe scratch (/srv/tmp/voidecoder-UID)    │
             └───────────────────────────────────────────────────────────┘
                     │
     ┌───────────────┼──────────────────────────┐
     ▼               ▼                          ▼
  [gpu1]          [gpu2]                     [cpu1]            largest files → GPU
  QSV decode      QSV decode                 dav1d/ffmpeg      smallest file → CPU, only if it
  av1_qsv         av1_qsv                    SVT-AV1 (nice 10) finishes before the GPU runs dry
     │               │                          │
     └──► probe: 3 x 4 s keyframe-aligned cuts, encode, SSIM vs source, bisect q
     └──► encode → .part → verify duration + audio → move to OUTDIR (one HDD write at a time)
```

**Scratch storage.** `/tmp` on many systems is RAM (tmpfs). A single 20 minute 1440p recording is 6-10 GB,
so voidecoder uses a fast disk instead: `$VOIDECODER_STAGE`, else `/srv/tmp` or `/var/tmp` if it is on an SSD,
else `/tmp`. Files that already sit on an SSD are read in place.

**Parallelism.** The Arc A770 has two media engines. One `av1_qsv` session at `veryslow` does about 160 fps at 1440p,
two do about 280 fps together, and a third adds nothing. So `-j 2` is the default.

## Output names

The name is the source name made shell-safe, `detox` style, but with whitespace turned into `.`,
followed by `-encoded-<YYYY.MM.DD>-<4 random digits>`:

```text
Spel inspelning 2026-11-21 åäö (test).mp4  →  Spel.inspelning.2026-11-21.aao.test-encoded-2026.12.05-2239.mkv
```

Files whose name already ends like that are skipped, so running renc twice over a folder is harmless (`--force` overrides).

## Options

```text
renc [options] INPUT... OUTDIR
  -p, --preset P     auto (default), snabb, medel, hog; suffix -hdr / -sdr
  -j, --gpu-jobs N   parallel GPU encodes (default 2)
  --no-cpu-lane      GPU only
  --no-probe         skip the SSIM search, use the preset's starting q
  -f, --format F     mkv (default) or mp4
  --stage DIR        scratch directory on fast storage
  --no-stage         read sources in place
  --bg               detach, log to ~/.local/state/voidecoder/
  -n, --dry-run      show the plan only
  --info             analyse inputs and show the auto choice
  --list-presets     show presets
  --force            also process files already named *-encoded-*
```

Audio, subtitles, chapters and metadata are copied as they are. Only one renc uses the GPU at a time:
a second one waits in line.

## Requirements

- Linux with an Intel Arc (Alchemist/Battlemage) or Xe2+ GPU that can encode AV1
- ffmpeg 6.1+ built with `--enable-libvpl` (Debian 13 `ffmpeg` is), plus `libsvtav1` for the CPU lane
- `intel-media-va-driver-non-free`, `libvpl2`, `libmfx-gen1.2`
- Python 3.10+ (standard library only)
- user in the `render` group

## Svenska, kort

`renc INPUT... UTKATALOG` kodar om inspelningar till AV1 på Intel Arc-kortet, med SVT-AV1 på CPU:n vid sidan av
när det gör batchen snabbare. Presets: `snabb`, `medel`, `hog` (eller `auto`, standard), med `-sdr` för att tonemappa HDR.
Kvaliteten mäts mot originalet (SSIM) på provklipp före varje kodning, och blir resultatet inte bättre eller mindre
behålls originalströmmen orörd. Filer på mekanisk disk mellanlagras på NVMe. Kör `renc --bg ...` för bakgrundskörning.

## Roadmap

- Chunked encoding of a single long file across both GPU engines
- Optional VMAF/XPSNR metric when ffmpeg is built with it
- `--delete-source` after a verified encode

## License

MIT, see [LICENSE](LICENSE). Part of the [VoidFlow](https://voidflow.tech) toolset.
