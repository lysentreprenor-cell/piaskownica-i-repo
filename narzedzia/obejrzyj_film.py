# Obejrzyj film: link z env LINK -> w $RUNNER_TEMP/wynik: kontaktowka.jpg, dzwiek.mp3, info.json (długość,
# tytuł, miejsca dużych zmian obrazu = cięcia i możliwe przeskoki). Samo wideo nie trafia do wyników.
import json, os, re, subprocess, sys
from urllib.parse import urlparse

def link_youtube(link):
    u = urlparse(link.strip())
    if u.scheme != "https" or u.hostname not in {"youtu.be", "www.youtube.com", "youtube.com", "m.youtube.com"}:
        raise ValueError("Tylko linki https do YouTube")
    return u.geturl()

def roznice(plik, fps=10):
    import numpy as np
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", plik, "-vf", f"fps={fps},scale=90:160,format=gray",
                          "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.uint8).reshape(-1, 160, 90).astype(float)
    d = np.abs(np.diff(a, axis=0)).mean((1, 2))
    m = float(np.median(d)) if len(d) else 0.0
    duze = [{"s": round((i + 1) / fps, 2), "roznica": round(float(d[i]), 1)} for i in range(len(d)) if d[i] > max(4 * m, 4)]
    return m, duze

def main():
    tmp = os.environ.get("RUNNER_TEMP", "/tmp")
    out = os.path.join(tmp, "wynik"); os.makedirs(out, exist_ok=True)
    info = {"ok": False}
    try:
        link = link_youtube(os.environ["LINK"])
        film = os.path.join(tmp, "film.mp4")
        bledy = []
        for klient in ["tv_simply", "web_safari", "android_vr", "mweb"]:   # różne „klienty” YouTube; pierwszy, który zadziała
            p = subprocess.run(["yt-dlp", "--no-playlist", "--no-progress", "--js-runtimes", "node",
                                "--extractor-args", f"youtube:player_client={klient}", "-f", "bv*[height<=1080]+ba/b",
                                "--merge-output-format", "mp4", "-o", film, link], capture_output=True, text=True, timeout=600)
            if p.returncode == 0 and os.path.exists(film):
                break
            bledy.append(f"[{klient}] " + (p.stderr or p.stdout)[-400:])
        else:
            raise RuntimeError("yt-dlp: " + "\n".join(bledy)[-1800:])
        meta = json.loads(subprocess.run(["yt-dlp", "-j", "--no-playlist", "--js-runtimes", "node", "--extractor-args", f"youtube:player_client={klient}", link], capture_output=True, text=True, timeout=120).stdout or "{}")
        dl = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", film],
                                  capture_output=True, text=True).stdout)
        n = 40; fps = n / max(dl, 1)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", film, "-vf", f"fps={fps:.4f},scale=216:-1,tile=8x5",
                        "-frames:v", "1", os.path.join(out, "kontaktowka.jpg")], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", film, "-vn", "-ac", "1", "-b:a", "64k",
                        os.path.join(out, "dzwiek.mp3")], check=True)
        m, duze = roznice(film)
        info = {"ok": True, "tytul": meta.get("title"), "kanal": meta.get("channel"), "dlugosc_s": round(dl, 2),
                "kontaktowka": f"40 klatek co {dl / n:.2f} s, od lewej do prawej, wiersz po wierszu",
                "mediana_roznicy": round(m, 2), "duze_zmiany_obrazu": duze}
    except Exception as e:
        info = {"ok": False, "blad": str(e)[-1500:]}
    json.dump(info, open(os.path.join(out, "info.json"), "w"), ensure_ascii=False, indent=1)
    print(json.dumps(info, ensure_ascii=False)[:3000])

if __name__ == "__main__":
    main()
