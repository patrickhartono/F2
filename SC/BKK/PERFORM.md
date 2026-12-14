# BKK — Catatan Panggung

File utama: `BKK_SET.scd`. **0:00 – 20:00 sudah jadi, lengkap.**

---

## Urutan jalan (Cmd+Enter per blok)

| Blok | Isi | Tunggu sampai |
|---|---|---|
| **1** | boot + SynthDef + infrastruktur | muncul `[BKK] READY` |
| **2** | cue list + timeline | `[BKK] cues siap` |
| **3** | GUI clock + tombol PANIC | window muncul |
| **4** | `~go.value` — **SET MULAI** | — |
| **5** | manual override (jangan dijalankan borongan) | — |

Blok 4 langsung mulai recording ke `BKK/rec/BKK_<tanggal>.wav` (24-bit).

**PENTING — kalau mau ubah kode lagi setelah ini**: SuperCollider IDE sempat beberapa kali menyimpan ulang buffer LAMA ke file ini dan menghapus perubahan baru (gara-gara ada tab/window lama yang masih terbuka). Kalau mengedit lagi: **tutup SC IDE total dulu**, edit filenya, baru buka lagi. Jangan edit sambil SC IDE terbuka.

---

## Checklist sebelum main

1. **Set sample rate di Audio MIDI Setup dulu**, sebelum buka SuperCollider. Jangan set `s.options.sampleRate` di kode — kalau tidak cocok dengan interface, server gagal boot.
2. Pilih output device yang benar di SC (`s.options.outDevice`) kalau bukan default.
3. Jalankan Blok 1–3, lalu **buka `s.meter`** (ada di Blok 5). Buka sebelum set mulai, bukan di tengah.
4. **Soundcheck**: jalankan `~fire.(\sec1In)` sendiri, dengarkan 30 detik, cek meter tidak menyentuh merah. Lalu `~sec1.set(\gate, 0)` untuk mematikannya.
5. Cek tombol PANIC benar-benar berfungsi sekali sebelum penonton masuk.
6. Matikan Wi-Fi, notifikasi, dan screensaver. Colok charger.
7. `~master.set(\amp, ...)` adalah master volume-mu. Mulai dari 1.0, turunkan kalau venue-nya kecil.

---

## Peta cue — 0:00 sampai 20:00

| Waktu | Cue | Yang terjadi |
|---|---|---|
| 0:00 | `\sec1In` | Drone masuk, fade-in 25 s, LPF masih tertutup (5 kHz) |
| 3:00 | `\sec1Pan` | Panning membuka, filter membuka ke 15 kHz, sweep melebar |
| 4:00 | `\sec2In` | Sub masuk **INSTAN/HANTAM** (fadeIn 3ms, tanpa envelope); Sec1 turun jadi bed |
| 5:00 | `\kickIn` | Kick mulai — **satu pulsa steady**, linear pelan → kencang, tanpa jitter |
| 6:00 | `\sec1Out` | Sec1 keluar total |
| 7:30 | `\sec2Push` | Sub naik intensitas |
| 9:00 | `\peak` | Kick sudah mentok tempo (IOI 0.15s, tercapai ~7:45). Babak 2 dimulai |
| 13:00 | `\push2` | Gear kedua: timbre kick didorong (`kickPush`=1.35), tempo mulai turun lagi menuju lantai 0.08s, Sec2 didorong lebih jauh |
| 17:00 | `\dropSlam` | Drop ~1.8 detik (Sec2 turun, kick berhenti sesaat) lalu **SLAM** balik lebih keras (`kickPush`=1.8) |
| 20:00 | `\hardCut` | **Berhenti seketika** — bukan fade. Semua synth di-`freeAll`, recording berhenti |

### Kick — cara kerja lengkap

**Satu pulsa steady** (bukan multi-lapis, bukan random di timing). Jarak antar pukulan dihitung murni dari kurva, TANPA jitter — kayak metronome yang terus dipercepat:

- **0:00–7:45 (babak 1)**: dari kickIn (5:00), IOI turun linear 1.2s → 0.15s selama 165 detik. Sekaligus timbre (freq/pitchStart/drive/clickAmp) juga naik linear mengikuti kurva yang sama.
- **7:45–13:00**: IOI mentok di lantai 0.15s (metronome-nya sudah secepat mungkin di babak 1), timbre juga sudah di titik paling agresif bawaan.
- **13:00–17:30 (`push2` → gear kedua)**: karena tempo sudah mentok, "makin agresif" didorong lewat dua mekanisme baru:
  - `~kickPush` (pengali drive/pitchStart/clickAmp) naik ke 1.35, lalu ke 1.8 di `dropSlam` — makin distorsi/tajam tanpa mengubah timing
  - lantai IOI turun LAGI secara linear dari 0.15s → 0.08s selama 4:30 (gear kedua tempo)
- **17:00 (`dropSlam`)**: kick berhenti ~1.8 detik, Sec2 turun ke amp 0.15, lalu keduanya SLAM balik dengan `kickPush`=1.8 dan Sec2 didorong maksimum.
- **20:00 (`hardCut`)**: semua berhenti seketika di titik paling intens — bukan fade out.

Semua parameter ini AMAN dari clipping — SynthDef `\bkkKick` punya `Limiter` sendiri di ujungnya, jadi kombinasi `kickPush` setinggi apapun tidak bisa bikin distorsi digital/clip, cuma makin distorsi analog-style (tanh saturation) yang disengaja.

**Progres kick kelihatan di GUI** (bar "kick X%") — tapi setelah 9:00, bar itu mentok 100% terus (karena density sudah 1.0); yang berubah selanjutnya (timbre, tempo gear-2) tidak tervisualisasi di bar itu, cuma di telinga.

### Sec2 & Sec1

**Sec2 masuk INSTAN** — tanpa fade, HANTAM penuh seketika, persis seperti kode asli yang begitu `.play` langsung bunyi penuh tanpa envelope. **Konstan sepanjang kick main** — tidak ada ducking sama sekali, tidak mengecil kecuali di gesture `dropSlam` (itu disengaja, bagian dari drop-lalu-slam).

**Tidak ada reverb, tidak ada ducker** — keduanya dihapus total dari set ini. Semua sinyal dry.

---

## Kontrol manual

**Fire lebih awal**: tekan tombol cue-nya di GUI (satu tombol per cue, termasuk `push2`/`dropSlam`/`hardCut`), atau `~fire.(\namaCue)`. Timeline tetap jalan, jadi cue itu akan kena dua kali — aman untuk `sec1In`/`sec2In`/`kickIn` (ada guard). `push2`/`dropSlam`/`hardCut` TIDAK ada guard — kalau dipencet dua kali akan jalan dua kali (misal drop-slam dua kali berturut, atau hardCut yang kedua cuma no-op karena sudah kosong).

**Kontrol kick manual** (Blok 5):
```
~kickT0 = Main.elapsedTime - (0.5 * ~kickBuildSec);   // lompat ke tengah babak 1 (density 50%)
~kickT0 = Main.elapsedTime;                            // reset ke sparse (density 0%)
~kickPush = 1.5;                                       // dorong timbre manual, di luar jadwal
~kickStop.value;                                       // kick berhenti total
~kickStart.value;                                      // kick mulai lagi dari awal
```

---

## Kalau ada masalah

| Gejala | Tindakan |
|---|---|
| Terlalu keras | `~master.set(\amp, 0.7)` atau slider MASTER di GUI |
| Perlu berhenti | Tombol **PANIC** — fade 3 detik, bukan putus mendadak |
| Tidak sengaja Cmd-. | Node tree otomatis dibangun ulang; `~fire.(\sec1In)` untuk mulai lagi |
| "address in use" saat boot | Server lama belum mati. `Server.killAll;` lalu boot ulang Blok 1 |
| Kick terlalu dominan | `~sec2.set(\amp, 1.1)` (Sec2 tidak di-duck, jadi naikkan dia sendiri) |
| Sub terlalu berat | `~sec2.set(\amp, 0.6)` atau `\lpf, 1500` |
| Kode terasa "salah"/beda dari yang didengar terakhir | Kemungkinan besar tab SC lama masih terbuka. **Tutup SC IDE total**, buka file fresh, jalankan ulang Blok 1→2→3→4 |

---

## Angka terukur (NRT, 48 kHz float) — dari versi 0:00–9:00

Diverifikasi sebelum babak 2 (9:00–20:00) ditambahkan. Arsitektur inti (SynthDef, gain staging, Limiter) tidak berubah setelahnya, jadi angka ini masih relevan sebagai baseline keamanan.

| Render | peak | RMS | crest | sample > 0 dBFS |
|---|---|---|---|---|
| Sec 1 sendiri (tanpa limiter) | −5.68 dBFS | −20.70 dBFS | 15.0 dB | 0 % |
| Sec 2 sendiri (tanpa limiter) | −4.19 dBFS | −18.18 dBFS | 14.0 dB | 0 % |
| **Rantai lengkap → limiter** | **−3.03 dBFS** | −13.55 dBFS | 10.5 dB | **0 %** |

### Bukti loop kode asli sudah hilang

Diuji pada periode aslinya, **20.0086 s** (bukan 20.000 — kalau diuji di 20.0 hasilnya menyesatkan).

| Ukuran | Kode asli | Sekarang |
|---|---|---|
| Level di kelipatan T | **−58 s/d −120 dB** vs median | −1.6 s/d −2.1 dB |
| Korelasi envelope pada lag T | dropout identik tiap siklus | **−0.056** |
| Uji palindrome di T/2 | **+0.99997** | **+0.050** |
| Korelasi stereo L/R | **+1.000000** (dual mono) | +0.640 |

### Sec 2 — sebaran energi

97.3% energi di 32–180 Hz (puncak spektral 110 Hz). Bandingkan kode asli: puncak 150 Hz, energi menyebar sampai 640 Hz.

---

## Yang diperbaiki dari kode asli

| # | Temuan | Status |
|---|---|---|
| 1 | **`Saw.ar(0)` lari ke +41.94 dBFS DC murni** — peluang 3.15 % tiap eksekusi. Bisa merusak driver PA. | Diperbaiki: lantai 32 Hz |
| 2 | Snippet 2 **clip +13 s/d +15 dBFS di 12 dari 12 seed**. | Diperbaiki: `/n` (−18 dB) + limiter |
| 3 | Loop 20 detik — periode aslinya **20.0086 s**, tiap siklus **palindrom** | Diperbaiki: rate + fase acak per voice |
| 4 | **Hening total** di t=0,T,2T dan **freeze** di T/2 | Diperbaiki: fase awal acak + lantai `minHz` |
| 5 | Dual mono — korelasi L/R **+1.000000** | Diperbaiki: `Pan2` per voice + `panDepth` |
| 6 | Snippet 2 frekuensinya acak tiap eksekusi | Diperbaiki: array nada eksplisit + `randSeed` tetap |
| 7 | Snippet 2 di 40–400 Hz (low-mid) | Diperbaiki: 36–138 Hz, ditala D/A |
| 8 | Gate keras 6–30 Hz: klik | Diperbaiki: `Lag` 4 ms |
| 9 | `LeakDC` default coef 0.995 makan fundamental | Diperbaiki: coef 0.999 |

### Revisi setelah approval (permintaan langsung, bukan bug)

| # | Permintaan | Perubahan |
|---|---|---|
| 10 | Hapus semua reverb | `\bkkVerb`, bus `~bRev`, group `~gFx` dihapus total |
| 11 | Sec2In harus HANTAM instan | `fadeIn` 30s → 0.003s |
| 12 | Kick jangan random, linear pelan→kencang | Density berbasis waktu murni (`elapsed/kickBuildSec`), bukan random-walk |
| 13 | Hapus ducker, Sec2 jangan mengecil sama sekali | `SynthDef(\bkkDuck)`, bus `~bDrone`/`~bKey`, group `~gDuck` dihapus total; semua langsung ke `~bMain` |
| 14 | Kick jadi satu pola steady (bukan 4 lapis "berantem") | Diganti ke **satu Task**, IOI dihitung linear murni, tanpa jitter |
| 15 | Perpanjang set sampai 20 menit, makin lama makin agresif | Ditambah babak 2 (9:00–20:00): `push2` (gear kedua timbre+tempo), `dropSlam` (drop+slam), `hardCut` (akhir seketika) |

### Kenapa SC membacanya begitu (kode asli snippet 1)

`b + b.rand * (a.ar(b,0,1000))` **bukan** `0.05 + (rand × sine)`. SuperCollider tidak punya operator precedence — semua binary op kiri ke kanan. Yang benar: `(0.05 + rand) * SinOsc.ar(0.05,0,1000)` — konstanta **mengalikan** sine ±1000, sweep bipolar −100…+100 Hz **tanpa offset**, wajib melewati 0 Hz. Di situlah "stuck"-nya.

---

## Set selesai — 20 menit total

Struktur 0:00–20:00 lengkap. Kalau mau diperpanjang ke 30 menit, itu pekerjaan tambahan terpisah — belum ada.
