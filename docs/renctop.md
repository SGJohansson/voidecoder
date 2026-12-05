# renctop: how it works, and how to fork it

`renctop` is one file, Python 3.10+ standard library only, no curses. It draws with ANSI escape codes
(truecolour, or 256 colours with `--256`, or plain ASCII with `--ascii`) into an off-screen cell buffer and
writes the whole frame once per refresh. Nothing in it is specific to video except the `renc` panel and
two loaders, so it makes a good base for a dashboard of any long-running batch job.

## Layout of the file

| Part | What it is | Reuse as is? |
|---|---|---|
| `Screen` | cell buffer (`put(y, x, text, colour, bold)`), `render()` to ANSI | yes |
| `box`, `meter`, `pbar`, `graph`, `spark` | rounded frames, bpytop-style `■` meters, smooth 1/8-block progress bars, column history graphs, sparklines | yes |
| `grad`, `G_*` stops, `C` palette | colour gradients and the VoidFlow palette (black, magenta, cyan) | change the hex values to retheme |
| `Cpu`, `Mem`, `Disks`, `Net` | `/proc` collectors, each with `sample()` and a `hist` deque | yes, Linux only |
| `Gpu` | Intel i915/xe without root: RC6 residency = busy, DRM fdinfo = per-engine busy + VRAM, hwmon = watts/fan | yes on Intel; AMD/NVIDIA need another reader |
| `ProcIO`, `tree` | read/write rate of a process and all its children | yes |
| `renc_procs`, `parse_log`, `load_runs` | find renc processes, read status files, rebuild state from a log | replace for your job |
| `App.draw_*` | one method per panel, `App.draw` places them | rearrange freely |
| `interactive`, `handle_keys`, `once` | raw-mode key loop, alternate screen, resize, one-shot mode | yes |

## The status file contract

A job that wants a live panel writes `~/.local/state/voidecoder/run-<pid>.json` atomically
(write a temp file, then `os.replace`) about once a second. renctop only ever reads it.

```json
{
  "version": "2.1.0", "pid": 12345, "phase": "running",
  "started": 1764950000.0, "updated": 1764950060.0, "ended": null,
  "log": "/home/me/.local/state/voidecoder/renc-20261205-120000.log",
  "codec": "hevc", "format": "mp4", "gpu_jobs": 2, "cpu_lane": true, "stage": "/srv/tmp/scratch",
  "lane_last": {"gpu1": [1764950058, "probe q=13: 23.05 dB ..."]},
  "jobs": [
    {"name": "clip.mkv", "state": "encoding", "lane": "gpu1", "preset": "hög", "q": 13,
     "duration": 133.0, "in_size": 665000000, "width": 2560, "height": 1440,
     "progress": 0.42, "eta": 31, "fps": 131.0, "speed": 2.2, "out_bytes": 280000000,
     "out_size": 0, "result": ""}
  ]
}
```

`phase` is `waiting`, `running`, `finished` or `interrupted`. Job `state` is `queued`, `staging`, `probing`,
`encoding`, `finalizing`, `done`, `failed` or `cancelled`. A file whose `pid` no longer exists is shown as the
last run. Unknown keys are ignored, so a fork can add its own.

## Forking for another job

1. Copy `renctop` and rename it.
2. Point `STATE` at your job's state folder and make the job write the status file above
   (only `pid`, `phase` and `jobs[].name/state/progress` are really needed).
3. Replace `renc_procs` / `parse_log` if your job has no status file, or delete them.
4. Edit `App.draw_jobs` and `App.job_row` for your columns; keep or drop the machine panels in `App.draw`.
5. Test without a terminal: `./yourtop --once --size 140x45 --warmup 5`.
