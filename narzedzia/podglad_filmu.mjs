// Podgląd filmu (dla filmiki): prawdziwa przeglądarka otwiera link YouTube, odtwarza film bez dźwięku
// i co sekundę robi zrzut odtwarzacza. Nic nie pobiera ani nie zapisuje poza zrzutami (do 60 s filmu).
// Użycie: node narzedzia/podglad_filmu.mjs <link> <katalog_wyników>
import { mkdirSync, writeFileSync } from "node:fs";

export function adresOgladania(link) {
  const u = new URL(link.trim());
  let id = "";
  if (u.hostname === "youtu.be") id = u.pathname.slice(1);
  else if (["www.youtube.com", "youtube.com", "m.youtube.com"].includes(u.hostname))
    id = u.searchParams.get("v") || (u.pathname.match(/^\/shorts\/([\w-]+)/) || [])[1] || "";
  if (u.protocol !== "https:" || !/^[\w-]{6,20}$/.test(id)) throw new Error("Tylko linki https do filmu YouTube");
  return `https://www.youtube.com/watch?v=${id}`;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const out = process.argv[3]; mkdirSync(out, { recursive: true });
  const info = { ok: false };
  const { chromium } = await import("playwright");
  const b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required", "--mute-audio"] });
  try {
    const adres = adresOgladania(process.argv[2]);
    const p = await b.newPage({ viewport: { width: 1280, height: 900 }, locale: "pl-PL" });
    await p.goto(adres, { waitUntil: "domcontentloaded", timeout: 60_000 });
    // zgoda na ciasteczka (Europa), jeśli się pokaże
    for (const t of ["Odrzuć wszystko", "Reject all", "Zaakceptuj wszystko", "Accept all"]) {
      const btn = p.getByRole("button", { name: t }).first();
      if (await btn.isVisible().catch(() => false)) { await btn.click().catch(() => {}); break; }
    }
    await p.waitForTimeout(4000);
    info.tytul = await p.title();
    info.tekst_strony = (await p.evaluate(() => document.body?.innerText || "")).slice(0, 1500);
    const video = p.locator("video").first();
    await video.waitFor({ timeout: 20_000 });
    await p.evaluate(() => { const v = document.querySelector("video"); v.muted = true; v.play(); });
    await p.waitForTimeout(1500);
    const dl = await p.evaluate(() => document.querySelector("video")?.duration || 0);
    info.dlugosc_s = Math.round(dl * 100) / 100;
    const n = Math.min(60, Math.ceil(dl) || 20);
    for (let i = 0; i < n; i++) {
      const t = await p.evaluate(() => document.querySelector("video")?.currentTime || 0);
      await video.screenshot({ path: `${out}/klatka-${String(i).padStart(3, "0")}.png` }).catch(() => {});
      writeFileSync(`${out}/czasy.txt`, `${i} ${t.toFixed(2)}\n`, { flag: "a" });
      await p.waitForTimeout(1000);
    }
    info.ok = true; info.zrzutow = n;
  } catch (e) { info.blad = String(e?.message || e).slice(0, 1500); }
  finally {
    try { const pages = b.contexts()[0]?.pages() || []; if (pages[0]) await pages[0].screenshot({ path: `${out}/strona.png` }); } catch {}
    await b.close();
  }
  writeFileSync(`${out}/info.json`, JSON.stringify(info, null, 1));
  console.log(JSON.stringify(info).slice(0, 2000));
}
