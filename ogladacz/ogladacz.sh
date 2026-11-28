#!/data/data/com.termux/files/usr/bin/bash
# Oglądacz filmów dla Claude (aplikacja filmiki) — działa w Termux na telefonie, z domowego internetu.
# Co robi: co 15 s sprawdza, czy Claude zlecił film (gałąź `ogladacz-zlecenia` w prywatnym repo filmiki).
# Gdy jest nowe zlecenie: pobiera film NA CHWILĘ, robi kontaktówki klatek, listę cięć i sam dźwięk,
# wysyła je na gałąź `ogladacz-wyniki` (nadpisuje poprzednie wyniki) i KASUJE film z telefonu.
# Token GitHub (tylko repo filmiki, uprawnienie Contents: Read and write) leży tylko na telefonie: ~/.ogladacz/token
set -u
REPO="lysentreprenor-cell/filmiki"
KAT="$HOME/.ogladacz"; mkdir -p "$KAT"; chmod 700 "$KAT"
MAX_MIN="${OGLADACZ_MAX_MIN:-30}"      # najwyżej tyle minut filmu (oszczędza dane w telefonie)

if [ ! -s "$KAT/token" ]; then
  echo "Wklej token GitHub (zaczyna się od github_pat_) i naciśnij Enter:"
  read -r T < /dev/tty; printf '%s' "$T" > "$KAT/token"; chmod 600 "$KAT/token"
fi
TOKEN="$(cat "$KAT/token")"
API="https://api.github.com/repos/$REPO"
H=(-H "Authorization: Bearer $TOKEN" -H "X-GitHub-Api-Version: 2022-11-28")

sprawdz_token() {
  kod=$(curl -s -o /dev/null -w "%{http_code}" "${H[@]}" "$API")
  if [ "$kod" != "200" ]; then
    echo "Token nie działa (GitHub odpowiedział $kod). Usuwam go — uruchom skrypt jeszcze raz i wklej poprawny token."
    rm -f "$KAT/token"; exit 1
  fi
}

przetworz() {  # $1 = id, $2 = link
  local ID="$1" LINK="$2" W="$KAT/praca" OUT="$KAT/wynik"
  rm -rf "$W" "$OUT"; mkdir -p "$W" "$OUT"
  echo "$(date +%H:%M:%S) Zlecenie $ID: $LINK"
  yt-dlp -U >/dev/null 2>&1 || pip install -q -U yt-dlp >/dev/null 2>&1
  if ! yt-dlp --no-playlist --js-runtimes node -f "bv*[height<=480]+ba/b[height<=480]/b" \
       --merge-output-format mp4 --download-sections "*0-$((MAX_MIN*60))" \
       --print-to-file "%(title)s | %(channel)s | %(duration)s s" "$OUT/info.txt" \
       -o "$W/film.%(ext)s" "$LINK" > "$W/log.txt" 2>&1; then
    { echo "BLAD pobierania:"; tail -c 1500 "$W/log.txt"; } > "$OUT/info.txt"
  else
    F=$(ls "$W"/film.* | head -1)
    D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$F" | cut -d. -f1); D=${D:-1}
    N=40; [ "$D" -gt 120 ] && N=160; [ "$D" -gt 900 ] && N=320
    ffmpeg -v error -y -i "$F" -vf "fps=$N/$D,scale=240:-1,tile=8x5" "$OUT/kontaktowka-%02d.jpg"
    ffmpeg -v error -y -i "$F" -vn -ac 1 -c:a aac -b:a 48k "$OUT/dzwiek.m4a"
    ffmpeg -hide_banner -i "$F" -vf "select='gt(scene,0.2)',showinfo" -f null - 2>&1 \
      | grep -o "pts_time:[0-9.]*" | cut -d: -f2 > "$OUT/ciecia.txt"
    echo "dlugosc_obejrzana_s: $D | klatek: $N (po 40 na kontaktówkę, wiersz po wierszu)" >> "$OUT/info.txt"
  fi
  echo "$ID" > "$OUT/zlecenie.txt"
  rm -rf "$W"                                   # film znika z telefonu
  ( cd "$OUT" && rm -rf .git && git init -q -b ogladacz-wyniki && git add -A \
    && git -c user.name=ogladacz -c user.email=ogladacz@users.noreply.github.com commit -q -m "Wyniki $ID" \
    && git push -q -f "https://x-access-token:$TOKEN@github.com/$REPO.git" HEAD:refs/heads/ogladacz-wyniki ) \
    && echo "$(date +%H:%M:%S) Wysłano wyniki $ID" || echo "Nie udało się wysłać wyników (brak sieci?) — spróbuję przy następnym zleceniu."
  rm -rf "$OUT"
  echo "$ID" > "$KAT/ostatnie"
}

sprawdz_token
command -v termux-wake-lock >/dev/null && termux-wake-lock
echo "Oglądacz działa. Zostaw Termux włączony w tle (Ctrl+C kończy)."
while true; do
  Z=$(curl -s "${H[@]}" -H "Accept: application/vnd.github.raw" "$API/contents/zlecenie.txt?ref=ogladacz-zlecenia")
  ID=$(printf '%s' "$Z" | head -1 | cut -d' ' -f1); LINK=$(printf '%s' "$Z" | head -1 | cut -d' ' -f2)
  if [ -n "$ID" ] && [ "${LINK#https://}" != "$LINK" ] && [ "$ID" != "$(cat "$KAT/ostatnie" 2>/dev/null)" ]; then
    przetworz "$ID" "$LINK"
  fi
  sleep 15
done
