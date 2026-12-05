#!/usr/bin/env bash
# voidecoder installer - Debian/Ubuntu with an Intel Arc / Xe GPU.
# Installs ffmpeg + the Intel media stack and links `renc` and `renctop` into ~/.local/bin.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

pkgs=(ffmpeg intel-media-va-driver-non-free libvpl2 libmfx-gen1.2 vainfo python3)
missing=()
for p in "${pkgs[@]}"; do
  dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p")
done
if ((${#missing[@]})); then
  echo ">> installing: ${missing[*]}"
  echo "   (intel-media-va-driver-non-free needs the 'non-free' component in your apt sources)"
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"
fi

if ! id -nG | grep -qw render; then
  echo ">> adding $USER to the 'render' group (log out and in afterwards)"
  sudo usermod -aG render "$USER"
fi

mkdir -p "$HOME/.local/bin"
chmod +x "$here/renc" "$here/renctop"
ln -sf "$here/renc" "$HOME/.local/bin/renc"
ln -sf "$here/renc" "$HOME/.local/bin/voidecoder"
ln -sf "$here/renctop" "$HOME/.local/bin/renctop"

echo ">> checking GPU encoders"
ffmpeg -hide_banner -encoders 2>/dev/null | grep -E "hevc_qsv|h264_qsv|av1_qsv|libx265|libsvtav1" || {
  echo "!! no QSV encoders (hevc_qsv) in this ffmpeg build"; exit 1; }
LIBVA_DRIVER_NAME=iHD vainfo 2>/dev/null | grep -q "VAProfileAV1Profile0.*EncSlice" \
  && echo ">> GPU AV1 encode: ok" || echo "!! vainfo shows no AV1 encode entrypoint (Arc / Xe2+ needed)"

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo ">> add ~/.local/bin to your PATH";; esac
echo ">> done. try: renc --info some-recording.mkv   (watch runs with: renctop)"
