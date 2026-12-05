<p align="center">
  <img src="assets/banner.svg" alt="voidecoder - edit-ready HEVC and AV1 re-encoder for game, screen and phone recordings" width="100%">
</p>

<p align="center">
  <a href="https://github.com/SGJohansson/voidecoder/releases"><img alt="release" src="https://img.shields.io/github/v/release/SGJohansson/voidecoder?style=flat-square&color=00ff41&labelColor=050505"></a>
  <img alt="codec" src="https://img.shields.io/badge/out-HEVC%20%7C%20H.264%20%7C%20AV1%20%7C%20ProRes-d70a53?style=flat-square&labelColor=050505">
  <img alt="premiere" src="https://img.shields.io/badge/edit--ready-Premiere%20%7C%20Resolve-ff2bd6?style=flat-square&labelColor=050505">
  <img alt="gpu" src="https://img.shields.io/badge/GPU-Intel%20Arc%20QSV-20e7ff?style=flat-square&labelColor=050505">
  <img alt="python" src="https://img.shields.io/badge/python-3.10%2B-a9b2bb?style=flat-square&labelColor=050505">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-7d8894?style=flat-square&labelColor=050505">
</p>

**voidecoder** (`renc`) turns game, screen and phone recordings (AMD ReLive / Adrenalin, OBS, ShadowPlay, Pixel,
iPhone) into **edit-ready HEVC** that Adobe Premiere and DaVinci Resolve open and cut smoothly, or into compact
**AV1** for archive and upload. It runs on a Linux box with an **Intel Arc GPU (Quick Sync)**, keeps the **CPU**
busy in parallel when that speeds up the batch, and **measures quality against the source**, so a file never
drops below the quality floor you pick.

```text
user@arcbox:~# renc ~/rec/*-videos.mkv ~/encoded        # AV1 recordings -> HEVC .mp4 for Premiere
```

---

## Why

AMD ReLive records 1440p60 AV1 at around 40 Mbit/s, and Adobe Premiere still cannot import AV1. Converting on
the gaming PC costs time and blocks the GPU you play on. voidecoder does it on a second machine, in batches,
in the background, at 2-6x realtime, without guessing at quality.

- **Edit-ready by default.** HEVC 10-bit (Main10, `hvc1`) in `.mp4` with a keyframe every second, so the
  timeline scrubs and cuts without lag. H.264, AV1, ProRes and DNxHR are one flag away (`-c`).
- **Quality floor, not guesswork.** Every preset is an SSIM target relative to the source. Before each encode,
  voidecoder encodes sample clips and bisects to the most efficient setting that still meets the target.
- **Never worse than it has to be.** Grainy sources can cap SSIM even at near-lossless settings; then the target
  becomes that ceiling minus the preset's allowance, so you only lose what the encode forces. When the source is
  already in the target codec and a re-encode gains nothing, its video is remuxed untouched.
- **Frame rate is sacred.** Timestamps pass straight through: 60 stays 60, 90 stays 90, VFR stays VFR.
- **GPU + CPU.** Two parallel Quick Sync sessions saturate an Arc A770. A CPU lane (x265 / x264 / SVT-AV1) takes
  a file only if it can finish before the GPU runs out of work, so it never becomes the slow tail.
- **HDR aware.** HDR10 / HLG stays HDR with 10-bit, BT.2020, PQ/HLG and mastering metadata.
  Add `-sdr` to tonemap to SDR on the GPU.
- **Phone friendly.** Portrait and rotation tags, variable frame rate, HLG and GPS tags are kept.
- **Kind to spinning disks.** Sources on HDD or network shares are prefetched one at a time to NVMe scratch,
  and finished files are written back one at a time, so parallel encoders never make the disk thrash.
- **Safe.** It never overwrites or deletes anything. Output is written as `.part` and checked
  (duration and audio tracks) before it gets its final name.

## Output codecs

| `-c` | Output | Container | Use it for |
|---|---|---|---|
| `hevc` (default) | HEVC Main10 4:2:0, 1 s GOP, `hvc1` | `.mp4` | Premiere, Resolve, phones, TVs. Edit straight from it |
| `h264` | H.264 High 8-bit, 1 s GOP | `.mp4` | old editors and players; SDR only (HDR gets tonemapped) |
| `av1` | AV1 10-bit, 5 s GOP | `.mkv` | smallest files: archive, YouTube upload. Not for Premiere |
| `prores` | ProRes 422 HQ 10-bit | `.mov` | intermediate for heavy grading; ~1 Gbit/s at 1440p60 |
| `dnxhr` | DNxHR HQX 10-bit | `.mov` | same as ProRes, Avid flavour |

Sizes from one grainy ReLive AV1 clip (1440p60, 39.5 Mbit/s): `hevc` hög 153%, `h264` medel 148%,
`av1` snabb 49%, `prores` ~1800%. HEVC needs more bits than AV1 for the same picture, which is the price
of a file Premiere can open.

## Quick start

```bash
git clone https://github.com/SGJohansson/voidecoder.git
cd voidecoder && ./install.sh          # ffmpeg + Intel media driver, links renc into ~/.local/bin
renc --info recording.mkv              # what would happen, nothing is written
renc ~/rec/*.mkv ~/encoded             # HEVC .mp4 for Premiere, auto preset
renc --bg ~/rec ~/encoded && renctop   # run in the background, watch it live
```

The **last argument is always the output directory**. Inputs can be files, globs or folders (searched recursively).
Upgrade later with `git pull` in the checkout.

## renctop: live dashboard

<p align="center"><img src="assets/renctop.png" alt="renctop: live dashboard for voidecoder with files, progress, ETA, GPU, CPU, VRAM, RAM, disk and network meters" width="100%"></p>

`renctop` is a terminal dashboard in the spirit of htop / bpytop, made for renc runs. Open it, look, press `q`,
open it again later: it only reads, so background jobs never notice.

| Panel | Shows | Source |
|---|---|---|
| **renc** | every file: state, lane, length, size, preset, q, progress bar, fps, speed, ETA; totals, overall ETA, output size vs input, live log | renc status file (1 s), older runs from the log |
| **gpu** | whole-GPU busy, media engines (encode/decode), video-enhance (scaling/tonemap), VRAM, clock, watts, fan | i915 RC6 + DRM fdinfo + hwmon, no root |
| **cpu** | total and per-thread load with history, clock, temperature, load average | `/proc`, hwmon |
| **mem** | RAM, swap, scratch disk and `/tmp` fill | `/proc/meminfo`, statfs |
| **disk** | read/write and utilisation per disk (HDD/SSD marked), plus renc's own IO | `/proc/diskstats`, `/proc/PID/io` |
| **net** | per-interface down/up with history | `/proc/net/dev` |

Where a counter is missing, the GPU load is estimated from renc's own encode rate and marked `≈`.

```bash
renctop                 # live, 1 s refresh. q quit, l full log, arrows scroll, +/- refresh, ? help
renctop --once          # print one frame (handy over plain ssh or in scripts)
renctop --ascii         # plain ASCII frames for terminals without Unicode
```

renctop is a single standard-library Python file with reusable meters, graphs and `/proc` / Intel GPU readers.
[docs/renctop.md](docs/renctop.md) explains its parts and the status file, and how to fork it for other batch jobs.

## Commands, by example

```bash
# 1. look before you leap
renc --info ~/rec/clip.mp4                       # codec, fps, HDR, rotation, VFR + what auto picks
renc -n ~/rec/*.mp4 ~/encoded                    # dry run: full plan and output names, encodes nothing
renc --list-presets                              # the preset table

# 2. everyday use: edit-ready HEVC .mp4
renc ~/rec/*-videos.mkv ~/encoded                # auto preset, GPU x2 + CPU lane
renc -p medel ~/rec ~/encoded                    # whole folder, balanced preset
renc -p snabb ~/rec/clip.mp4 ~/encoded           # quick and smaller

# 3. other codecs
renc -c av1 ~/rec ~/archive                      # compact AV1 .mkv (archive / upload)
renc -c av1 -f mp4 clip.mkv ~/upload             # AV1 in .mp4
renc -c h264 clip.mp4 ~/encoded                  # H.264 for old software
renc -c prores clip.mp4 ~/edit                   # ProRes 422 HQ .mov intermediate

# 4. long batches in the background
renc --bg -p medel /data/rec /data/encoded
tail -f ~/.local/state/voidecoder/renc-*.log     # follow progress (ETA per file every minute)
pkill -f bin/renc                                # stop: encoders end, .part files are cleaned up

# 5. HDR
renc ~/rec/hdr-clip.mkv ~/encoded                # HDR10 / HLG stays HDR
renc -p medel-sdr ~/rec/hdr-clip.mkv ~/encoded   # tonemap to SDR (BT.709) on the GPU

# 6. phone video
renc ~/DCIM/*.mp4 ~/encoded                      # portrait + rotation tags kept, VFR kept, HLG kept
renc -f mp4 ~/DCIM/*.mp4 ~/encoded               # mp4 keeps location / camera tags for gallery apps

# 7. tuning
renc -t 20 ~/rec/grainy.mp4 ~/encoded            # own SSIM floor in dB (20 = SSIM 0.990)
renc --cpu-only ~/rec/clip.mp4 ~/encoded         # CPU encoder only (x265 / x264 / SVT-AV1): slow
renc -j 1 --no-cpu-lane ~/rec ~/encoded          # leave the machine mostly free
renc --no-probe -p snabb ~/rec ~/encoded         # skip the quality search, preset q as is
renc --stage /mnt/nvme/tmp ~/rec ~/encoded       # other scratch disk (or VOIDECODER_STAGE=...)
```

### All options

| Option | Meaning |
|---|---|
| `-c, --codec C` | `hevc` (default), `h264`, `av1`, `prores`, `dnxhr` |
| `-p, --preset P` | `auto` (default), `snabb`, `medel`, `hog`; add `-hdr` / `-sdr` |
| `-t, --target DB` | own SSIM floor in dB instead of the preset's |
| `-j, --gpu-jobs N` | parallel GPU encodes, default 2 (an Arc A770 is full at 2) |
| `--no-cpu-lane` | GPU only |
| `--cpu-only` | everything on the CPU encoder (x265, x264 or SVT-AV1) |
| `--no-probe` | skip the SSIM search |
| `-f, --format F` | `mp4`, `mkv` or `mov` (default follows the codec) |
| `--stage DIR` | scratch directory on fast storage |
| `--no-stage` | read sources in place |
| `--bg` | detach, log to `~/.local/state/voidecoder/` |
| `-n, --dry-run` | show the plan only |
| `--info` | analyse inputs, no output directory needed |
| `--list-presets` | show presets |
| `--force` | also process files already named `*-encoded-*` |
| `-V, --version` | version |

| Environment | Meaning |
|---|---|
| `VOIDECODER_STAGE` | default scratch directory |
| `VOIDECODER_DEBUG=1` | print every ffmpeg command |

Audio, subtitles (mp4 text subs become SRT in mkv), chapters and metadata are copied as they are.
Only one renc uses the GPU at a time: a second one waits in line.

## Sources it understands

| Source | What renc does |
|---|---|
| AMD ReLive / Adrenalin, OBS, ShadowPlay (AV1, HEVC, H.264) | auto preset from bits per pixel, SSIM search |
| High frame rate (90, 120, 144, 240 fps) | frame rate and timestamps passed through untouched |
| Variable frame rate (phones, ReLive's 59.99x fps) | VFR timestamps kept, no duplicated or dropped frames |
| Phone portrait / rotated video | pixels are not turned; the rotation tag is copied, players show it upright |
| HDR10 (PQ) / HLG (Pixel, iPhone) | stays HDR with 10-bit, BT.2020 and mastering metadata; Dolby Vision keeps its HLG/HDR10 base layer |
| 8-bit sources | encoded as 10-bit (HEVC, AV1), which costs nothing and avoids banding |
| Odd sizes (e.g. 1919x1079) | one pixel row/column cropped, 4:2:0 needs even sizes |
| `.mkv .mp4 .mov .webm .avi .ts .m2ts .mts .flv .m4v .3gp .mpg .mpeg .wmv .mxf .ogv` | picked up from folders |
| Broken files (e.g. phone video without `moov` atom) | reported and skipped |

## Presets

| Preset | Aliases | SSIM floor vs source | GPU (QSV) | CPU lane (x265 / x264 / SVT-AV1) |
|---|---|---|---|---|
| `hog` (hög) | `high`, `stor` | 23.0 dB (0.995) | `veryslow`, ~2.5x realtime | medium / medium / 7 |
| `medel` | `medium`, `sparsam` | 21.0 dB (0.992) | `slow`, ~4.5x realtime | fast / fast / 8 |
| `snabb` | `fast`, `low`, `låg` | 18.5 dB (0.986) | `veryfast`, ~6.5x realtime | veryfast / veryfast / 10 |
| `auto` | default | picks one of the above | | |

Speeds are 1440p60 on an Arc A770. Grainy ReLive AV1 at 40 Mbit/s is already dense: as HEVC, `hog` comes out
around 150% of the source, `medel` smaller, and `-c av1 -p snabb` about half. ProRes/DNxHR ignore presets (fixed quality).

Each preset has an HDR and an SDR form, chosen from the source. Force it with a suffix:

| Spec | Effect |
|---|---|
| `-p hog` | HDR source stays HDR10/HLG, SDR stays SDR |
| `-p medel-sdr` | HDR source is tonemapped to SDR (BT.709) on the GPU |
| `-p snabb-hdr` | same as `snabb`: an SDR source cannot gain HDR, so it stays SDR |

HEVC and AV1 output is always 10-bit, even from 8-bit sources, because that costs nothing and removes banding.
H.264 is 8-bit SDR (what every editor decodes), so HDR sources are tonemapped for `-c h264`.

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
  hevc_qsv        hevc_qsv                   x265 (nice 10)    finishes before the GPU runs dry
  (or h264/av1)                              (or x264/SVT-AV1)
     │               │                          │
     └──► probe: 3 x 4 s keyframe-aligned cuts, encode, SSIM vs source, bisect q
     └──► encode → .part → verify duration + audio → move to OUTDIR (one HDD write at a time)
```

**Scratch storage.** `/tmp` on many systems is RAM (tmpfs). A single 20 minute 1440p recording is 6-10 GB,
so voidecoder uses a fast disk instead: `$VOIDECODER_STAGE`, else `/srv/tmp` or `/var/tmp` if it is on an SSD,
else `/tmp`. Files that already sit on an SSD are read in place.

**Parallelism.** The Arc A770 has two media engines. One QSV session at `veryslow` does about 160 fps at 1440p,
two do about 280 fps together, and a third adds nothing. So `-j 2` is the default.

## Output names

The name is the source name made shell-safe, `detox` style, but with whitespace turned into `.`,
followed by `-encoded-<YYYY.MM.DD>-<4 random digits>`:

```text
Spel inspelning 2026-11-21 åäö (test).mp4  →  Spel.inspelning.2026-11-21.aao.test-encoded-2026.12.05-2239.mp4
```

Files whose name already ends like that are skipped, so running renc twice over a folder is harmless (`--force` overrides).

## FAQ

**Why is my HEVC file bigger than the AV1 original?**
HEVC needs roughly 30-50% more bits than AV1 for the same picture, and grainy 40 Mbit/s recordings are already dense.
renc never trades away quality to win size; for a smaller edit file use `-p medel`, for storage use `-c av1`.
If the source already is in the output codec (e.g. HEVC → HEVC) and re-encoding would not be smaller, the video is copied.

**Does Premiere handle the output?** Yes: HEVC Main10 in .mp4 with `hvc1` tag, 1 s keyframe interval for smooth scrubbing,
AAC audio. Variable frame rate phone clips stay VFR; if Premiere drifts, conform the clip or use `-c prores`.

**What does "source caps SSIM" mean?**
Even a near-lossless re-encode of a noisy source loses some grain, so SSIM tops out around 21-23 dB.
renc measures that ceiling per file and holds the file to the ceiling minus the preset's allowance
(hög 0.6, medel 1.5, snabb 3 dB), never more than 4 dB under the preset.

**My recording looks HDR but renc says SDR.**
renc reads what the file says: 8-bit BT.709 is SDR, HDR needs 10-bit and PQ or HLG. A bright, punchy look usually
comes from the game itself or from playing it with Windows HDR turned on. The output keeps the same tags,
so it looks the same as the original in the same player.

**Will it change the frame rate?** Never. 60 stays 60, 90 stays 90, variable stays variable.

**Is the original touched?** Never. Nothing is overwritten or deleted.

## Requirements

- Linux with an Intel Arc (Alchemist/Battlemage) or Xe2+ GPU (HEVC/H.264/AV1 encode)
- ffmpeg 6.1+ built with `--enable-libvpl` (Debian 13 `ffmpeg` is), plus `libx265`, `libx264`, `libsvtav1` for the CPU lane
- `intel-media-va-driver-non-free`, `libvpl2`, `libmfx-gen1.2`
- Python 3.10+ (standard library only)
- user in the `render` group

## Svenska, kort

`renc INPUT... UTKATALOG` kodar om inspelningar till HEVC 10-bit .mp4 som Premiere öppnar (standard), på Intel Arc-kortet
med x265 på CPU:n vid sidan av när det gör batchen snabbare. `-c av1` ger liten AV1, `-c h264` maximal kompatibilitet,
`-c prores`/`-c dnxhr` mellanformat för tung redigering. Presets: `snabb`, `medel`, `hog` (eller `auto`, standard),
med `-sdr` för att tonemappa HDR. Kvaliteten mäts mot originalet (SSIM) på provklipp före varje kodning och sjunker
aldrig under presetens golv. AV1-video kopieras aldrig rakt in i HEVC-utdata. Filer på mekanisk disk mellanlagras på NVMe.
Kör `renc --bg ...` för bakgrundskörning och `renctop` för att se filer, ETA och GPU/CPU-last live.

## Roadmap

- Chunked encoding of a single long file across both GPU engines
- Perceptual metric (VMAF) as an alternative to SSIM, which is harsh on film grain
- `--delete-source` after a verified encode

## License

MIT, see [LICENSE](LICENSE). Part of the [VoidFlow](https://voidflow.tech) toolset.
