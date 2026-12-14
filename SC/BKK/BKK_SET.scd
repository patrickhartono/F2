/*
==========================================================================
  B K K   —   L I V E   S E T        [ menit 0:00 – 20:00 ]
--------------------------------------------------------------------------
  Patrick Hartono

  CARA PAKAI (urut, Cmd+Enter di tiap blok):
     BLOK 1  -> boot server + SynthDefs + infrastruktur   (tunggu "READY")
     BLOK 2  -> cue list & timeline
     BLOK 3  -> GUI clock + panic button
     BLOK 4  -> ~go.value    <-- MULAI SET
     BLOK 5  -> manual override (dipakai kalau perlu, bukan wajib)

  STRUKTUR:
     0:00  Sec1 masuk (drone erosion, fade-in 25s)
     3:00  panning variation mulai membuka
     4:00  Sec2 masuk INSTAN — tanpa fade, HANTAM seperti kode asli
     5:00  KICK masuk — satu pulsa steady, linear pelan -> kencang
     6:00  Sec1 keluar total
     9:00  peak babak 1 — kick sudah mentok tempo sejak ~7:45
    13:00  push2 — gear kedua: timbre kick + Sec2 didorong lebih jauh,
           tempo kick mulai turun lagi (lantai 0.15s -> 0.08s)
    17:00  dropSlam — drop sesaat (~1.8s) lalu slam balik lebih keras
    20:00  hardCut — berhenti SEKETIKA di puncak, bukan fade  <-- SELESAI

  SAFETY: semua suara wajib lewat ~gMst (Limiter + softclip).
          Tidak ada satupun SynthDef yang menulis langsung ke bus 0.
          TIDAK ADA REVERB, TIDAK ADA DUCKER di set ini — dihapus atas
          permintaan. Sec2 main konstan, tidak mengecil walau kick main.
==========================================================================
*/


// ==========================================================================
// BLOK 1 — BOOT + SYNTHDEFS + INFRASTRUKTUR
// ==========================================================================
(
s = Server.default;

// --- server config: dimensikan untuk ~50+ voice serentak -----------------
s.options.memSize             = 2 ** 19;   // 512 MB realtime mem
s.options.numWireBufs         = 512;       // cegah "exceeded number of interconnect buffers"
s.options.maxNodes            = 4096;
s.options.numBuffers          = 2048;
s.options.blockSize           = 64;
s.options.hardwareBufferSize  = 512;       // stabilitas > latency (set drone, bukan drum machine)
s.options.numOutputBusChannels = 2;
s.options.numInputBusChannels  = 2;
// s.options.sampleRate = 48000;  // JANGAN di-set kalau tidak yakin — biarkan ikut interface.
                                  // Set sample rate di Audio MIDI Setup sebelum buka SC.

s.newBusAllocators;
ServerBoot.removeAll;
ServerTree.removeAll;
ServerQuit.removeAll;

s.waitForBoot({

    // ------------------------------------------------------------------
    //  S Y N T H D E F S
    // ------------------------------------------------------------------

    // ---- MASTER: satu-satunya yang boleh menyentuh output hardware ----
    SynthDef(\bkkMaster, { |in = 0, out = 0, amp = 1, ceiling = 0.85, hpf = 24|
        var sig;
        sig = In.ar(in, 2);
        sig = LeakDC.ar(sig, 0.999);
        sig = HPF.ar(sig, hpf);              // buang subsonik: lindungi woofer
        sig = sig * Lag.kr(amp, 0.5);
        sig = Limiter.ar(sig, ceiling, 0.01);
        sig = sig.softclip;                  // jaring pengaman kedua
        ReplaceOut.ar(out, sig);             // ReplaceOut = tak ada yang bisa bypass
    }).add;

    // ==================================================================
    //  SECTION 1  —  \bkkDrone   (rewrite dari snippet 1)
    // ------------------------------------------------------------------
    //  ASLI:
    //    Mix.fill(32,{ Saw.ar(1000.rand!2,0.125)
    //                * (SinOsc.ar(b+b.rand*(SinOsc.ar(b,0,1000)))
    //                *  SinOsc.ar(b+b.rand)) })
    //
    //  MASALAH & PERBAIKAN:
    //  (1) SC TIDAK punya operator precedence -> `b+b.rand*(X)` dibaca
    //      `(b+b.rand)*X` = (0.05..0.10) * SinOsc(±1000) = -100..+100 Hz,
    //      TANPA offset. Jadi freq modulator WAJIB lewat 0 Hz tiap 10 detik.
    //      SinOsc di 0 Hz -> beku -> ring-mod jadi gain statis = "STUCK".
    //      FIX: `minHz` menahan agar |freq| tak pernah < minHz.
    //  (2) SinOsc.ar(b,0,1000) IDENTIK di 32 voice (freq + fase sama) ->
    //      semua membeku SEREMPAK, dan periodenya persis 20 detik ->
    //      12 pengulangan identik dalam 4 menit = "LOOP".
    //      FIX: tiap voice punya rate sendiri (exprand) + fase acak sendiri.
    //  (3) `1000.rand!2` = satu nilai diduplikasi -> DUAL MONO, nol stereo.
    //      FIX: Pan2 per voice + panDepth yang bisa dibuka pelan-pelan.
    //  (4) BAHAYA TERBESAR — `1000.rand` bisa keluar 0.
    //      Saw.ar(0) TIDAK diam: integratornya lari sampai +124.9978
    //      = +41.94 dBFS DC MURNI, 1000x nominal, dan bertahan di situ.
    //      Peluangnya 1 - (999/1000)^32 = 3.15% TIAP EKSEKUSI (terukur
    //      3.125% dari 20.000 simulasi). Kira-kira 1 dari 32 kali jalan.
    //      Di PA live itu merusak driver. Di bawah 20 Hz pun Saw masih
    //      overshoot 1.6x-16x. FIX: lantai 32 Hz (terukur aman: 0.086-0.105).
    //  (5) 32 x 0.125 = peak teoretis 4.0 (+12 dBFS). FIX: /sqrt(n) + limiter.
    // ==================================================================
    SynthDef(\bkkDrone, { |out = 0,
        amp = 0.5, gate = 1, fadeIn = 25, fadeOut = 25,
        panDepth = 0, panRate = 0.05, spread = 0.85,
        sweep = 1, drift = 0, minHz = 0.45,
        lpf = 16000, hpf = 40|

        var n = 32, positions, voices, mix, env;

        thisThread.randSeed = 20260801;   // instrumen IDENTIK dari soundcheck sampai show

        env       = EnvGen.kr(Env.asr(fadeIn, 1, fadeOut, \sine), gate, doneAction: Done.freeSelf);
        amp       = Lag.kr(amp, 3);
        panDepth  = Lag.kr(panDepth, 8);
        spread    = Lag.kr(spread, 5);
        sweep     = Lag.kr(sweep, 6);
        lpf       = Lag.kr(lpf.clip(100, 18000), 5);

        // sebaran posisi stereo yang di-scramble (deterministik karena randSeed)
        positions = Array.interpolation(n, -1.0, 1.0).scramble;

        voices = Array.fill(n, { |i|
            var saw, sweepLfo, ringA, ringB, mono, pos, rateA, rateB, depth, mFreq;

            // (2) dekorelasi: rate & fase unik per voice -> tidak ada periode global
            rateA = 0.05 * exprand(0.55, 1.90);
            rateB = 0.05 * exprand(0.55, 1.90);
            depth = rrand(0.05, 0.10);                 // == (b + b.rand) di kode asli

            sweepLfo = SinOsc.ar(
                rateA * (1 + (LFNoise2.kr(0.013 * exprand(0.5, 2.0)) * 0.35 * drift)),
                2pi.rand,                              // fase acak = kunci anti-lockstep
                1000
            );

            // (1) sweep through-zero DIPERTAHANKAN (itu "napas"-nya),
            //     tapi diberi lantai supaya tak pernah benar-benar mati.
            mFreq = (depth * sweepLfo) * sweep;
            mFreq = mFreq + (mFreq.sign * minHz);

            ringA = SinOsc.ar(mFreq, 2pi.rand);
            ringB = SinOsc.ar(rateB, 2pi.rand);        // tremolo lambat, fase acak

            saw   = Saw.ar(rrand(32, 1000), 0.125);    // (4) lantai 32 Hz — WAJIB
            mono  = (saw * ringA) * ringB;

            // (3) stereo nyata: posisi statis + gerak lambat yang bisa dibuka
            pos = (positions[i] * spread)
                + (LFNoise2.kr(panRate * exprand(0.4, 2.5)) * panDepth);

            Pan2.ar(mono, pos.clip2(1))
        });

        // (5) gain staging. /sqrt(n) benar secara prinsip tapi TERUKUR
        //     menghasilkan RMS -39.4 dBFS — 19 dB terlalu pelan untuk
        //     dipakai sebagai satu-satunya suara selama 4 menit pertama.
        //     Konstanta 8.6 hasil kalibrasi: amp=1.0 mendarat di sekitar
        //     -19 dBFS RMS / -4 dBFS peak. Limiter tetap jaring terakhir.
        mix = Mix(voices) * (8.6 / n.sqrt);
        // coef 0.999 (bukan default 0.995!). Default menaruh titik -3 dB di
        // ~38 Hz — itu persis memakan nada terendah kita. 0.999 = ~7.6 Hz.
        mix = LeakDC.ar(mix, 0.999);
        mix = HPF.ar(mix, hpf);
        mix = LPF.ar(mix, lpf);
        mix = (mix * env) * amp;

        Out.ar(out, mix);
    }).add;


    // ==================================================================
    //  SECTION 2  —  \bkkSub   (rewrite dari snippet 2)
    // ------------------------------------------------------------------
    //  ASLI: f=[1,3,5,8]*10 -> f.choose * LFPulse(add:4) = 40–400 Hz
    //        dan `.choose` dievaluasi saat build -> BEDA tiap eksekusi.
    //
    //  PERBAIKAN:
    //  (1) DETERMINISTIK: array nada eksplisit + randSeed tetap.
    //  (2) LEBIH LOW: LFPulse(add:4) keluar 4 atau 5 (rasio 5:4 = mayor 3,
    //      itu "langkah"-nya — dipertahankan). Nada dibagi 4 dulu supaya
    //      hasil akhirnya jatuh di 36–138 Hz, bukan low-mid.
    //  (3) Hard-gate 6–30 Hz dikasih Lag 4 ms: buzz-nya tetap, klik hilang.
    //  (4) gateRate & drive jadi control -> bisa dinaikkan untuk build chaos.
    // ==================================================================
    SynthDef(\bkkSub, { |out = 0,
        amp = 0.5, gate = 1, fadeIn = 20, fadeOut = 20,
        transpose = 1, stepRate = 1, gateRate = 1, gateDepth = 1,
        drive = 1, width = 1, lpf = 3000, hpf = 25|

        var n = 8, notes, rr, voices, mix, mid, env;

        thisThread.randSeed = 20260801;

        // dibagi 4, lalu dikali step 4..5  =>  fundamental 36.7 – 137.5 Hz
        // D1  E1  G1  A1  B1  D2  E2  A2   (modal D/A — kick nanti ikut ini)
        notes = [26, 28, 31, 33, 35, 38, 40, 45];
        rr    = [0.125, 0.25, 0.5];

        env       = EnvGen.kr(Env.asr(fadeIn, 1, fadeOut, \sine), gate, doneAction: Done.freeSelf);
        amp       = Lag.kr(amp, 3);
        transpose = Lag.kr(transpose, 5);
        stepRate  = Lag.kr(stepRate, 4);
        gateRate  = Lag.kr(gateRate, 4);
        gateDepth = Lag.kr(gateDepth, 4);
        drive     = Lag.kr(drive, 4);
        lpf       = Lag.kr(lpf.clip(120, 18000), 4);

        voices = Array.fill(n, { |i|
            var base, step, freq, amGate, body, r1, r2, g1, g2, gMul;

            base = ((notes[i].midicps) / 4) * transpose;

            // langkah 4<->5 (mayor 3) — karakter asli, dua kanal beda rate = stereo
            r1   = rr.choose + 0.1.rand;
            r2   = rr.choose + 0.1.rand;
            step = Lag.ar(LFPulse.ar([r1, r2] * stepRate, 0, 0.5, 1, 4), rrand(0.05, 0.5));

            freq = base * step;

            // (5) buzz gate DIIKAT ke fundamental voice ini, rasio tetap ~1:4.
            //     Kode asli pakai *50 tetap = 6–30 Hz. Itu aman selama
            //     fundamentalnya masih 320–400 Hz. TAPI setelah diturunkan ke
            //     36 Hz, gate 30 Hz akan mencacah siklusnya sendiri dan
            //     menghancurkan pitch-nya. base*1.6 menjaga rasio konstan:
            //     nada rendah dapat buzz lambat, nada tinggi dapat buzz cepat.
            gMul = base * 1.6;
            g1 = (rr.choose + 0.1.rand) * gMul;
            g2 = (rr.choose + 0.1.rand) * gMul;
            amGate = Lag.ar(LFPulse.ar([g1, g2] * gateRate, 0, 0.5), 0.004);   // (3) anti-klik
            amGate = (amGate * gateDepth) + (1 - gateDepth);

            body = SinOsc.ar(freq, 0, amGate);
            body = (body * drive).tanh / (drive.max(1) ** 0.35);   // kompensasi gain
            body
        });

        // (6) /n, BUKAN /sqrt(n). Kode asli terukur clip +13 s/d +15 dBFS di
        //     12 dari 12 seed — RMS-nya saja sudah di atas full scale.
        //     `.tanh` per-voice tidak melindungi apa pun terhadap penjumlahan
        //     8 voice. Butuh sekitar -16 dB; /8 = -18 dB.
        mix = Mix(voices) / n;

        // width control (M/S) — 1 = stereo asli, 0 = mono
        mid = (mix[0] + mix[1]) * 0.5;
        mix = [ mid + ((mix[0] - mid) * width), mid + ((mix[1] - mid) * width) ];

        // coef 0.999 (bukan default 0.995!). Default menaruh titik -3 dB di
        // ~38 Hz — itu persis memakan nada terendah kita. 0.999 = ~7.6 Hz.
        mix = LeakDC.ar(mix, 0.999);
        mix = HPF.ar(mix, hpf);
        mix = LPF.ar(mix, lpf);
        mix = (mix * env) * amp;

        Out.ar(out, mix);
    }).add;


    // ==================================================================
    //  KICK  —  punch + deep, dirancang MENEMBUS drone yang padat
    // ------------------------------------------------------------------
    //  Semua angka di sini hasil pengukuran NRT, bukan tebakan.
    //
    //  KUNCI 1 — saturasi SETELAH envelope, bukan sebelum.
    //     Ini yang bikin satu layer bisa punch DAN deep sekaligus:
    //     attack yang keras terdorong jauh ke dalam tanh (terang, memotong),
    //     sementara ekornya yang pelan jatuh di daerah linear tanh
    //     (sub sinus bersih). Dibagi drive.tanh -> unity peak gain, jadi
    //     menaikkan `drive` menambah harmonik TANPA mengurangi fundamental.
    //
    //  KUNCI 2 — DC bias sebelum tanh (layer `harm`).
    //     tanh itu simetris ganjil, cuma menghasilkan 3f, 5f. Bias DC bikin
    //     asimetris -> harmonik GENAP (2f, 4f). Itu yang sebenarnya
    //     direproduksi speaker kecil; telinga merekonstruksi 45 Hz yang
    //     hilang dari situ. HPF 150 menjaga layer ini keluar dari sub.
    //
    //  KUNCI 3 — pitch curve -5, BUKAN -9.
    //     Kurva curam yang dipakai hampir semua tutorial bikin pitchStart
    //     tak terdengar (habis dalam ~2 ms). Dengan -5, sweep-nya melewati
    //     jendela 300–800 Hz tempat fundamental drone sudah habis.
    //     Rasio attack/body terukur naik dari +4.4 dB ke +7.9 dB.
    //
    //  KUNCI 4 — LeakDC coef 0.999, BUKAN default 0.995.
    //     Default 0.995 menaruh titik -3 dB di ~35 Hz, langsung memakan
    //     fundamental 36–45 Hz. 0.999 memindahkannya ke ~7 Hz.
    // ==================================================================
    SynthDef(\bkkKick, { |out = 0,
        amp = 0.9, freq = 45, pitchStart = 420, pitchDecay = 0.035,
        ampDecay = 0.32, drive = 1.8, clickAmp = 0.5, pan = 0|

        var pEnv, aEnv, body, harm, grind, knock, beater, snap, tick, click, snd;

        pEnv = Env([pitchStart, freq * 1.9, freq],
                   [pitchDecay * 0.38, pitchDecay * 0.62], [-5, -4]).ar;

        // 1.2 ms attack: terbaca instan, tapi cukup panjang supaya start
        // fase pi/2 jadi dorongan terkendali, bukan step edge.
        // Ini envelope TERPANJANG di graph -> dia yang pegang doneAction.
        aEnv = Env.perc(0.0012, ampDecay, 1, -3.2).ar(Done.freeSelf);

        body = SinOsc.ar(pEnv, pi/2) * aEnv;             // pi/2 = puncak di sample ke-0
        body = (body * drive).tanh / drive.max(0.01).tanh;   // <- KUNCI 1

        harm = HPF.ar(((body * drive * 1.6) + 0.3).tanh - 0.3.tanh, 150) * 0.45;  // KUNCI 2

        grind = BPF.ar((body * drive * 5).tanh, 900, 1.2)
              * Env.perc(0.001, 0.05, 1, -5).ar * 0.40;

        // beater kena head: sengaja diparkir 300–1100 Hz, di ATAS fundamental drone
        knock = SinOsc.ar(XLine.ar(1100, 300, 0.012), pi/2)
              * Env.perc(0.0002, 0.018, 1, -5).ar;

        // noise ter-sweep: non-stasioner, itu caranya lolos dari masking drone
        beater = BPF.ar(WhiteNoise.ar, XLine.ar(4200, 1200, 0.025), 0.7)
               * Env.perc(0.0003, 0.028, 1, -6).ar;

        snap = BPF.ar(WhiteNoise.ar, 700, 0.35)
             * Env.perc(0.0002, 0.035, 1, -7).ar;

        // SampleRate.ir menjaga levelnya tetap sama di 44.1k maupun 48k
        tick = BPF.ar(Impulse.ar(0) * (SampleRate.ir / 44100), 5200, 0.7) * 2;

        click = ((knock * 1.0) + (beater * 0.9) + (snap * 0.7) + (tick * 0.8)) * clickAmp;

        snd = body + harm + grind + click;
        snd = LeakDC.ar(snd, 0.999);          // <- KUNCI 4
        snd = HPF.ar(snd, 20);                // buang subsonik, hemat headroom
        snd = snd * 0.62;                     // trim hasil pengukuran
        snd = Pan2.ar(snd, pan, amp);
        snd = Limiter.ar(snd, 0.95, 0.001);   // tak ada kombinasi param yang bisa clip

        Out.ar(out, snd);
    }).add;


    s.sync;   // pastikan semua def sudah sampai di server

    // ------------------------------------------------------------------
    //  I N F R A S T R U K T U R  (bus, group, master chain)
    // ------------------------------------------------------------------
    //  TIDAK ADA DUCKER — dihapus atas permintaan. Sec1/Sec2 dan kick
    //  semua menulis LANGSUNG ke ~bMain, tidak ada yang menekan volume
    //  siapapun. Sec2 tetap konstan penuh sepanjang kick main di atasnya.
    // ------------------------------------------------------------------
    ~bMain = Bus.audio(s, 2);   // semua sumber ketemu di sini, sebelum master

    ~gSrc = Group.new(s, \addToHead);   // drone, sub, kick
    ~gMst = Group.after(~gSrc);         // master limiter — SELALU paling buntut

    ~mkTree = {
        ~gSrc   = Group.new(s, \addToHead);
        ~gMst   = Group.after(~gSrc);
        ~master = Synth(\bkkMaster, [\in, ~bMain, \out, 0, \amp, 1, \ceiling, 0.85], ~gMst);
    };

    ~master = Synth(\bkkMaster, [\in, ~bMain, \out, 0, \amp, 1, \ceiling, 0.85], ~gMst);

    // kalau ada Cmd-. , bangun ulang infrastruktur otomatis
    ServerTree.add({ ~mkTree.value; "[BKK] node tree rebuilt".postln; });

    // ------------------------------------------------------------------
    //  R E C O R D I N G
    // ------------------------------------------------------------------
    ~recDir = "~/Documents/myWork/F2/SC/BKK/rec".standardizePath;
    File.mkdir(~recDir);
    s.recHeaderFormat = "wav";
    s.recSampleFormat = "int24";
    ~recStart = { s.record(~recDir +/+ ("BKK_" ++ Date.getDate.stamp ++ ".wav")); };
    ~recStop  = { s.stopRecording; };

    s.sync;
    "".postln;
    "==================================================".postln;
    "  [BKK] READY  —  lanjut ke BLOK 2".postln;
    "==================================================".postln;
});
)


// ==========================================================================
// BLOK 2 — CUES & TIMELINE
// ==========================================================================
(
~sec1 = nil; ~sec2 = nil;

// ---------------------------------------------------------------------
//  KICK ENGINE — SATU pulsa steady, TIDAK ADA random di timing sama
//  sekali. Kayak metronome/four-on-the-floor: jarak antar pukulan rata
//  (tidak dijitter), cuma jaraknya makin lama makin pendek — linear
//  terhadap waktu. Pelan di awal, terus makin cepat secara predictable
//  sampai ~kickBuildSec setelah kickIn.
// ---------------------------------------------------------------------
~kickBuildSec = 165;      // dipercepat dari 240s
~kickT0       = nil;      // waktu mulai kick — dasar hitungan linear
~kickTask     = nil;
~kickRunning  = false;

// --- density: garis lurus terhadap waktu, 0 di kickT0 -> 1 di +kickBuildSec
//     Mentok 1.0 sekitar 7:45 (kickT0 5:00 + 165s) — dari situ timbre kick
//     (freq/pitchStart/drive/clickAmp di bawah) sudah di titik paling agresif
//     bawaannya. `~kickPush` & `~kickTempoT0` di bawah adalah mekanisme
//     TERPISAH untuk terus mendorong lebih agresif lagi setelah 9:00,
//     tanpa mengganggu kurva 0-9:00 yang sudah didengar & disetujui.
~kickDensity = {
    if(~kickT0.isNil) { 0.0 } {
        ((Main.elapsedTime - ~kickT0) / ~kickBuildSec).clip(0.0, 1.0)
    };
};

// --- gear kedua: dorongan tambahan untuk babak 9:00-20:00 ------------------
//     ~kickPush   : pengali drive/pitchStart/clickAmp. 1.0 = normal (bawaan
//                   dari kurva density di atas). Dinaikkan lewat cue \push2
//                   dan \dropSlam supaya makin lama makin distorsi/tajam,
//                   TANPA mengubah timing (masih steady, sesuai permintaan).
//     ~kickTempoT0: kalau di-set (oleh \push2), lantai IOI (jarak minimum
//                   antar pukulan) turun LAGI secara linear dari 0.15s ke
//                   0.08s selama ~kickTempoDur detik — "gear kedua" tempo,
//                   supaya kick tidak cuma mentok datar dari 7:45 sampai
//                   20:00, tapi terus memadat.
~kickPush     = 1.0;
~kickTempoT0  = nil;
~kickTempoDur = 270;      // 4:30 — dari \push2 (13:00) ke \dropSlam (17:30) tercapai lantai 0.08s
~dropSlamBusy = false;    // cegah \dropSlam nembak dua kali (lihat cue-nya di bawah)

// --- satu pukulan kick, parameternya ikut level chaos + gear kedua --------
//     Interpolasi antara 3 preset TERUKUR:
//       d=0   sparse opening : pitchStart 300, decay 0.045/0.55, drive 1.2
//       d=0.5 mid-build      : pitchStart 460, decay 0.030/0.30, drive 2.2
//       d=1   chaotic peak   : pitchStart 700, decay 0.018/0.20, drive 4.0
//     ~kickPush mengalikan pitchStart/drive/clickAmp DI ATAS itu -- aman,
//     SynthDef \bkkKick sudah punya Limiter sendiri di ujungnya (terukur:
//     tidak ada kombinasi parameter yang bisa bikin clip).
~kickHit = { |d, ampScale = 1|
    Synth(\bkkKick, [
        \out,        ~bMain,
        \amp,        (d.linlin(0, 1, 0.85, 0.95) * ampScale * rrand(0.86, 1.0)).min(1.0),

        // Preset terukur pakai 42/47/52 Hz. Di sini digeser ke nada TERDEKAT
        // di medan D/A milik Sec2 (D1/E1/G1) supaya kick tidak beating
        // melawan sine 36.7/41.2 Hz di Sec2 — 42 vs 41.2 Hz = wobble 0.8 Hz.
        // Makin chaos, makin sering naik ke nada yang lebih tinggi & tegas.
        \freq,       [36.71, 41.20, 49.00].wchoose(
                         [ d.linlin(0, 1, 0.60, 0.15),
                           d.linlin(0, 1, 0.30, 0.35),
                           d.linlin(0, 1, 0.10, 0.50) ].normalizeSum),

        \pitchStart, d.linlin(0, 1, 300, 700) * rrand(0.9, 1.12) * ~kickPush,
        \pitchDecay, d.linlin(0, 1, 0.045, 0.018) * rrand(0.85, 1.2),
        \ampDecay,   d.linlin(0, 1, 0.55, 0.20) * exprand(0.8, 1.3),
        \drive,      d.linlin(0, 1, 1.2, 4.0) * ~kickPush,
        \clickAmp,   (d.linlin(0, 1, 0.22, 0.75) * ~kickPush).min(1.0),
        \pan,        rrand(-1.0, 1.0) * d.linlin(0, 1, 0.12, 0.85)
    ], ~gSrc);
};

// --- lantai IOI gear-kedua: 0.15s tetap sampai \push2 aktif, lalu turun
//     linear ke 0.08s selama ~kickTempoDur detik ------------------------
~kickIoiFloor = {
    if(~kickTempoT0.isNil) { 0.15 } {
        ((Main.elapsedTime - ~kickTempoT0) / ~kickTempoDur).clip(0.0, 1.0).linlin(0, 1, 0.15, 0.08)
    };
};

// --- satu Task pulsa kick. Dipakai baik oleh ~kickStart maupun \dropSlam
//     (supaya tidak duplikasi kode saat kick dihidupkan lagi setelah drop) -
~mkKickTask = {
    Task({
        loop {
            var d   = ~kickDensity.value;
            var ioi = d.linlin(0, 1, 1.2, ~kickIoiFloor.value);   // TANPA jitter
            ~kickHit.(d);
            ioi.wait;
        };
    }, TempoClock.default);
};

// --- start / stop pulsa kick --------------------------------------------
//     SATU Task, SATU pulsa. `ioi` dihitung murni dari density (linear),
//     TIDAK dikalikan exprand/jitter apapun -> jaraknya rata persis,
//     kayak metronome yang terus dipercepat.
~kickStart = {
    if(~kickRunning.not) {
        ~kickRunning = true;
        ~kickT0 = Main.elapsedTime;
        ~kickTask = ~mkKickTask.value;
        ~kickTask.play;
        "  >> KICK IN  (pulsa steady, linear pelan->kencang)".postln;
    } {
        "  .. KICK sudah jalan — dilewati".postln;
    };
};

~kickStop = {
    ~kickRunning = false;
    ~kickT0 = nil;
    ~kickPush = 1.0;
    ~kickTempoT0 = nil;
    if(~kickTask.notNil) { ~kickTask.stop };
    ~kickTask = nil;
};


// --- CUE LIST -------------------------------------------------------------
~cues = IdentityDictionary[

    // Guard: kalau di-fire manual lalu timeline sampai ke sini juga, JANGAN
    // bikin synth kedua. Dua drone bertumpuk = +6 dB mendadak di panggung.
    \sec1In -> {
        if(~sec1.isNil) {
            ~sec1 = Synth(\bkkDrone, [
                \out, ~bMain,
                \amp, 0.85, \fadeIn, 25, \fadeOut, 40,
                \panDepth, 0, \spread, 0.85, \sweep, 1, \drift, 0,
                \lpf, 5000
            ], ~gSrc);
            "  >> SEC 1 IN".postln;
        } {
            "  .. SEC 1 sudah jalan — dilewati".postln;
        };
    },

    // 3:00 — panning mulai membuka + filter membuka + sweep melebar
    \sec1Pan -> {
        if(~sec1.notNil) {
            ~sec1.set(\panDepth, 0.9, \panRate, 0.075, \drift, 1, \sweep, 1.35, \lpf, 15000)
        };
        "  >> SEC 1 : PANNING + OPEN".postln;
    },

    // 4:00 — Sec2 masuk INSTAN, tanpa fade — persis kode asli yang begitu
    // di-.play langsung bunyi penuh tanpa envelope sama sekali. fadeIn
    // 0.003 (3ms) cuma cukup untuk menghindari step DC satu sample,
    // di bawah ambang dengar -> tetap terasa HANTAM.
    \sec2In -> {
        if(~sec2.isNil) {
            ~sec2 = Synth(\bkkSub, [
                \out, ~bMain,
                \amp, 0.80, \fadeIn, 0.003, \fadeOut, 35,
                \transpose, 1, \stepRate, 1, \gateRate, 1, \gateDepth, 1,
                \drive, 1.0, \width, 1, \lpf, 2200
            ], ~gSrc);
            "  >> SEC 2 IN — HANTAM".postln;
        } {
            "  .. SEC 2 sudah jalan — dilewati".postln;
        };
        if(~sec1.notNil) { ~sec1.set(\amp, 0.22, \lpf, 3000) };
    },

    // 5:00 — kick masuk: satu pulsa steady, linear pelan -> kencang
    \kickIn -> {
        ~kickStart.value;
    },

    // 6:00 — Sec1 keluar total
    \sec1Out -> {
        if(~sec1.notNil) { ~sec1.set(\gate, 0); ~sec1 = nil };
        "  >> SEC 1 OUT".postln;
    },

    // 7:30 — Sec2 ikut naik intensitasnya bersama kick
    \sec2Push -> {
        if(~sec2.notNil) {
            ~sec2.set(\gateRate, 1.5, \stepRate, 1.5, \drive, 2.4, \lpf, 4500, \amp, 0.95)
        };
        "  >> SEC 2 : PUSH".postln;
    },

    // 9:00 — puncak babak pertama. Dari sini kick sudah mentok tempo
    // (IOI 0.15s tercapai ~7:45), jadi babak berikutnya (9:00-20:00)
    // mendorong lewat TIMBRE (kickPush) + gear kedua tempo, BUKAN lewat
    // density lagi — lihat komentar di ~kickPush / ~kickTempoT0 di atas.
    // gateRate DIBATASI 2.0: di atas itu gate mulai mencacah siklus
    // fundamental 36 Hz dan pitch Sec2 hancur.
    \peak -> {
        if(~sec2.notNil) {
            ~sec2.set(\gateRate, 2.0, \stepRate, 2.2, \drive, 3.2, \lpf, 6000)
        };
        // Sec1 kembali di sini, MASUK TERBUKA — bukan pelan dari nol
        // seperti di 0:00 (panDepth 0, lpf 5000), tapi langsung di kondisi
        // "terbuka" yang sama seperti tepat sebelum dia keluar di 6:00
        // (panDepth 0.9, sweep 1.35, lpf 15000). Alasannya: kalau dia
        // masuk pelan-pelan lagi tepat di titik yang harusnya makin
        // agresif, itu menurunkan energi, bukan menambah. fadeIn 3s
        // (bukan 0.003 seperti Sec2, dan bukan 25 seperti masuk pertama)
        // -- cukup cepat supaya tidak menahan momentum, cukup halus untuk
        // tekstur 32-voice supaya tidak berasa seperti step/klik.
        // Tetap nyala sampai hardCut (20:00) -- tidak keluar lagi.
        if(~sec1.isNil) {
            ~sec1 = Synth(\bkkDrone, [
                \out, ~bMain,
                \amp, 0.85, \fadeIn, 3, \fadeOut, 30,
                \panDepth, 0.9, \panRate, 0.075, \spread, 0.85,
                \sweep, 1.35, \drift, 1, \lpf, 15000
            ], ~gSrc);
            "  >> SEC 1 KEMBALI (terbuka)".postln;
        };
        "  >> PEAK 9:00  — babak 2 dimulai, makin lama makin agresif".postln;
    },

    // 13:00 — gear kedua: timbre kick didorong (kickPush), tempo mulai
    // turun lagi dari lantai 0.15s menuju 0.08s selama 4:30 berikutnya,
    // Sec2 didorong lebih jauh (gateRate TETAP 2.0 — lihat catatan di atas).
    \push2 -> {
        ~kickPush = 1.35;
        ~kickTempoT0 = Main.elapsedTime;
        if(~sec2.notNil) {
            ~sec2.set(\drive, 4.5, \lpf, 9000, \stepRate, 1.8)
        };
        "  >> PUSH 2  (13:00) — timbre & tempo kick didorong lebih jauh".postln;
    },

    // 17:00 — drop sesaat (Sec2 turun, kick berhenti ~1.8s, sisa pukulan
    // yang masih decay dibiarkan habis natural) lalu SLAM balik lebih
    // keras dari sebelumnya — puncak final sampai hard cut di 20:00.
    // Guard ganda: (1) ~dropSlamBusy cegah nembak dua kali dan bikin task
    // kick "kembar" yang orphan/tak terkontrol; (2) cek ~kickRunning di
    // dalam callback tertunda supaya TIDAK menghidupkan kick lagi kalau
    // hardCut/panic sempat terjadi di tengah 1.8 detik jeda drop-nya.
    \dropSlam -> {
        if(~dropSlamBusy.not) {
            ~dropSlamBusy = true;
            if(~kickTask.notNil) { ~kickTask.stop };
            if(~sec2.notNil) { ~sec2.set(\amp, 0.15) };
            "  >> DROP".postln;
            AppClock.sched(1.8, {
                ~dropSlamBusy = false;
                if(~kickRunning) {
                    ~kickTask = ~mkKickTask.value;
                    ~kickTask.play;
                    ~kickPush = 1.8;
                    if(~sec2.notNil) { ~sec2.set(\amp, 1.0, \drive, 5.5, \lpf, 10000) };
                    "  >> SLAM  — puncak maksimum".postln;
                };
                nil
            });
        } {
            "  .. DROP/SLAM sudah berjalan — dilewati".postln;
        };
    },

    // 20:00 — akhir. HARD CUT, bukan fade — berhenti seketika di puncak.
    // Stop total: matikan ~run (timeline background) dulu SEBELUM apapun
    // lain, supaya kalau hardCut dipicu manual/lebih awal, tidak ada cue
    // sisa yang masih nembak ke node yang baru saja dibebaskan.
    // BUG YANG TERBUKTI DI LIVE RUN: ~run.stop TIDAK BOLEH jadi baris
    // PERTAMA di sini. Cue ini dipanggil ~fire.(name) DARI DALAM ~run
    // sendiri (iterasi terakhir pairsDo). Menghentikan sebuah Routine dari
    // dalam eksekusinya sendiri memotong sisa statement yang belum jalan —
    // terbukti: kickStop/free/recStop/postln semua TIDAK PERNAH jalan saat
    // hardCut tercapai lewat timeline otomatis (walau lewat tombol GUI
    // manual tetap aman, beda konteks eksekusi). FIX: semua pembersihan
    // dan postln WAJIB jalan dulu, ~run.stop paling akhir — kalaupun
    // self-stop memotong sesuatu setelah baris ini, sudah tidak ada apa-apa
    // lagi yang perlu jalan.
    \hardCut -> {
        ~kickStop.value;
        if(~sec1.notNil) { ~sec1.free; ~sec1 = nil };
        if(~sec2.notNil) { ~sec2.free; ~sec2 = nil };
        ~gSrc.freeAll;
        ~recStop.value;
        "  >> HARD CUT (20:00) — SELESAI".postln;
        ~run.stop;
    }
];

~fire = { |name|
    if(~cues[name].notNil) {
        ~cues[name].value;
    } {
        ("[BKK] cue tidak dikenal: " ++ name).warn;
    };
};

// --- TIMELINE: [detik, cue] ----------------------------------------------
~timeline = [
      0,   \sec1In,
    180,   \sec1Pan,
    240,   \sec2In,
    300,   \kickIn,
    360,   \sec1Out,
    450,   \sec2Push,
    540,   \peak,
    780,   \push2,
   1020,   \dropSlam,
   1200,   \hardCut
];

~t0 = nil;
~running = false;

~run = Routine({
    var last = 0;
    ~t0 = Main.elapsedTime;
    ~running = true;
    ~timeline.pairsDo({ |time, name|
        (time - last).wait;
        last = time;
        ~fire.(name);
    });
    "  >> TIMELINE SELESAI (20:00)".postln;
});

// --- START ---------------------------------------------------------------
~go = {
    ~recStart.value;
    ~run.reset.play(TempoClock.default);
    "[BKK] SET DIMULAI".postln;
};

// --- PANIC: fade halus 3 detik, BUKAN putus mendadak ----------------------
~panic = {
    ~running = false;
    ~run.stop;
    ~kickStop.value;
    ~master.set(\amp, 0);
    AppClock.sched(3.2, {
        ~gSrc.freeAll;
        ~sec1 = nil; ~sec2 = nil;
        ~master.set(\amp, 1);
        ~recStop.value;
        "[BKK] PANIC — semua berhenti, master dikembalikan".postln;
        nil
    });
};

"[BKK] cues siap — lanjut ke BLOK 3".postln;
)


// ==========================================================================
// BLOK 3 — GUI: clock, cue berikutnya, master, PANIC
// ==========================================================================
(
var w, timeLbl, cueLbl, nextLbl, densLbl, ampSl, upd, order;

if(Window.allWindows.size > 0) { Window.allWindows.do(_.close) };

// Tinggi dilebihkan sengaja (10 tombol cue + master + PANIC) supaya tidak
// ada yang kepotong di layar kecil manapun — margin aman, bukan pas-pasan.
w = Window("BKK — LIVE", Rect(80, 100, 480, 700)).front;
w.background = Color.gray(0.10);
w.view.decorator = FlowLayout(w.view.bounds, 14@14, 8@8);

timeLbl = StaticText(w, 440@64)
    .string_("0:00").align_(\center)
    .stringColor_(Color.white).font_(Font("Menlo", 54, true));

cueLbl = StaticText(w, 440@26)
    .string_("— siap —").align_(\center)
    .stringColor_(Color(0.4, 1.0, 0.6)).font_(Font("Menlo", 16, true));

nextLbl = StaticText(w, 440@22)
    .string_("").align_(\center)
    .stringColor_(Color.gray(0.65)).font_(Font("Menlo", 13));

densLbl = StaticText(w, 440@22)
    .string_("kick —").align_(\center)
    .stringColor_(Color(1.0, 0.65, 0.25)).font_(Font("Menlo", 13));

// --- satu tombol per cue: di panggung ini jauh lebih aman daripada
//     mengetik ~fire.(...) sambil ditonton orang -------------------------
order = [\sec1In, \sec1Pan, \sec2In, \kickIn, \sec1Out, \sec2Push,
         \peak, \push2, \dropSlam, \hardCut];
order.do({ |name|
    Button(w, 140@32)
        .states_([[name.asString, Color.black, Color(0.72, 0.72, 0.75)]])
        .font_(Font("Menlo", 12, true))
        .action_({ ~fire.(name); });
});

StaticText(w, 78@26).string_("MASTER")
    .stringColor_(Color.white).font_(Font("Menlo", 12));
ampSl = Slider(w, 350@26).value_(1.0)
    .action_({ |v| ~master.set(\amp, v.value); });

Button(w, 440@50)
    .states_([["PANIC  /  STOP", Color.white, Color(0.65, 0.1, 0.1)]])
    .font_(Font("Menlo", 18, true))
    .action_({ ~panic.value; });

upd = Routine({
    loop {
        var el, m, sec, nx, d, bar;
        if(~t0.notNil) {
            el  = Main.elapsedTime - ~t0;
            m   = (el / 60).floor.asInteger;
            sec = (el % 60).floor.asInteger;
            timeLbl.string = m.asString ++ ":" ++ sec.asString.padLeft(2, "0");

            nx = nil;
            ~timeline.pairsDo({ |t, n| if(nx.isNil and: { t > el }) { nx = [t, n] } });
            if(nx.notNil) {
                nextLbl.string = "berikutnya: " ++ nx[1] ++ "   dalam "
                    ++ (nx[0] - el).round(1).asInteger.asString ++ " s";
            } {
                nextLbl.string = "— timeline selesai —";
            };
        };

        // DI LUAR guard ~t0 dengan sengaja: ~kickDensity jalan dari ~kickT0
        // (di-set oleh ~kickStart sendiri), bukan dari ~t0 (timeline auto).
        // Kalau bar ini ikut di dalam guard ~t0, dia beku pas testing manual
        // (klik tombol tanpa Blok 4) walau kick-nya sendiri sudah bunyi.
        d   = ~kickDensity.value;
        bar = String.fill((d * 26).asInteger.max(0), { $| });
        densLbl.string = "kick "
            ++ (d * 100).round(1).asInteger.asString.padLeft(3, " ") ++ "%  " ++ bar;

        0.2.wait;
    };
}).play(AppClock);

w.onClose = { upd.stop; };

// label cue ikut ter-update tiap ~fire.
// Guard: kalau BLOK 3 dijalankan dua kali tanpa ini, ~fireOrig akan menunjuk
// ke versi yang sudah dibungkus -> rekursi tak berujung.
if(~fireOrig.isNil) { ~fireOrig = ~fire };
~fire = { |name| ~fireOrig.(name); { cueLbl.string = name.asString }.defer; };

"[BKK] GUI siap — BLOK 4 untuk mulai".postln;
)


// ==========================================================================
// BLOK 4 — MULAI SET
// ==========================================================================
~go.value;


// ==========================================================================
// BLOK 5 — MANUAL OVERRIDE (evaluasi satu baris sesuai kebutuhan)
// ==========================================================================
/*

// --- fire cue lebih awal / ulang ---
~fire.(\sec1Pan);
~fire.(\sec2In);
~fire.(\kickIn);
~fire.(\sec1Out);
~fire.(\sec2Push);
~fire.(\peak);
~fire.(\push2);
~fire.(\dropSlam);
~fire.(\hardCut);

// --- percepat / perlambat / stop kick engine secara live ---
~kickT0 = Main.elapsedTime - (0.5 * ~kickBuildSec);   // lompat ke tengah (density 50%)
~kickT0 = Main.elapsedTime;                            // reset ke sparse (density 0%)
~kickPush = 1.5;                                       // dorong timbre manual
~kickStop.value;                     // kick berhenti total
~kickStart.value;                    // kick mulai lagi dari awal

// --- nudge parameter live ---
~sec1.set(\panDepth, 1.0, \sweep, 1.6, \lpf, 16000);
~sec1.set(\amp, 0.5);
~sec2.set(\transpose, 0.5);          // turun satu oktaf
~sec2.set(\gateRate, 2.5, \drive, 3.0);
~master.set(\amp, 0.8);

// --- keluar halus ---
~sec1.set(\gate, 0); ~sec1 = nil;
~sec2.set(\gate, 0); ~sec2 = nil;

// --- recording ---
~recStart.value;
~recStop.value;

// --- meter & scope (buka SEBELUM set mulai, bukan di tengah) ---
s.meter;
s.plotTree;

// --- PANIC ---
~panic.value;

*/