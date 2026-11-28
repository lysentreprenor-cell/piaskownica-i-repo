#!/data/data/com.termux/files/usr/bin/bash
# Instalacja Oglądacza w Termux (jednym poleceniem). Bez sekretów — token wpisujesz na telefonie.
set -e
pkg update -y && pkg install -y python ffmpeg git nodejs-lts curl
pip install -U yt-dlp
curl -fsSL https://raw.githubusercontent.com/lysentreprenor-cell/piaskownica-i-repo/ccr-f65cef0f-sp9pt7/ogladacz/ogladacz.sh -o "$HOME/ogladacz.sh"
chmod +x "$HOME/ogladacz.sh"
echo "Gotowe. Uruchamiam Oglądacza (następnym razem wpisz: bash ~/ogladacz.sh)"
bash "$HOME/ogladacz.sh"
