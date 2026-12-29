# Game Design Document (GDD) — Abyssal Survival

| Informasi Dokumen | Keterangan |
| :--- | :--- |
| **Mata Kuliah** | Pemrograman Game |
| **Judul Game** | **Abyssal Survival** |
| **Penyusun** | Tim **"Sesuai Deskripsi"** |
| **Versi Dokumen** | **1.0 — Final Build Documentation** |
| **Tanggal Pembaruan** | 29 Desember 2026 |
| **Engine Target** | Godot Engine 4.7 (GDScript, 2D Forward Plus / D3D12) |

---

## Daftar Isi

1. [Vision, Scope, and Goal of Project](#1-vision-scope-and-goal-of-project)
2. [Team Roles, Participations, and Contributions](#2-team-roles-participations-and-contributions)
3. [Key Requirements Summary](#3-key-requirements-summary)
4. [Concept Summary](#4-concept-summary)
5. [Target Audience & Market Analysis](#5-target-audience--market-analysis)
6. [Game Setting & Story](#6-game-setting--story)
7. [Gameplay System](#7-gameplay-system)
8. [Art Design (Visual & Audio)](#8-art-design-visual--audio)
9. [User Interface & Control Design](#9-user-interface--control-design)
10. [Level Progression & Re-design Notes](#10-level-progression--re-design-notes)
11. [Detail of the Technical Design](#11-detail-of-the-technical-design)
12. [Appendices (Checklists & Economy Reference)](#12-appendices-checklists--economy-reference)

---

## 1. Vision, Scope, and Goal of Project

### 1.1 Vision
**Abyssal Survival** mengajak pemain menyelami palung laut dalam yang gelap sebagai **Opus**, seekor gurita yang berjuang menyelamatkan adiknya, **Octa**, dari laboratorium eksperimen bawah laut milik **Dr. Nereus**. Game ini menggabungkan aksi *2D top-down roguelite arena shooter* dengan mekanik lingkungan unik di setiap kedalaman, sistem *Armory & Battle Gear* modular, serta penyajian cerita sinematik bergaya **komik multi-panel** untuk menciptakan pengalaman aksi yang intens, strategis, dan emosional.

### 1.2 Scope
- **Kontrol Pergerakan 360° & Dash**: Pemain bergerak bebas di arena 2D top-down menggunakan `WASD` dan melakukan *Dash* (`Space`) dengan *invulnerability frames* (i-frames) yang dapat menembus musuh dan proyektil.
- **Sistem Bidik Manual & Armory 6 Senjata**: Pemain membidik 360° secara manual dengan mouse, membawa hingga 2 senjata (*Primary* & *Secondary*, berganti dengan `Q`), serta mengelola amunisi (*reload* & beli *ammo pack*) maupun mekanik *charge & overheat* pada senjata Laser.
- **Sistem Progresi & Ekonomi Berbasis Abyssal Pearls**: Mengalahkan musuh, menyelesaikan Stage 1–2, dan menumbangkan Boss menghasilkan **Abyssal Pearls** untuk membeli 6 Senjata, 18 Battle Gear pasif (2 slot aktif), amunisi, serta melakukan upgrade 6 Senjata (Lv 1–5) dan 6 Core Diver Stats (Lv 1–5) di Lobby.
- **5 Lantai Kedalaman (15 Stage Total) + Tutorial + Ruang Epilog**: Setiap lantai terdiri atas 2 stage gelombang musuh (*staggered wave spawning*) dan 1 stage pertarungan Boss 2-fase, masing-masing dilengkapi **hazard lingkungan unik** (*Whirlpool*, *Floor Darkness*, *Acid Pool*, *Thermal Flame Vent*).
- **Narasi Lengkap dengan Cutscene Komik Multi-Panel**: Mencakup **Prolog Komik (5 panel)**, **Map Tutorial Interaktif**, **Dialog & Penyerahan Boss Lore Item ke Finn di Lobby** untuk membuka lantai 2–5, **Kilas Balik Komik Lantai 5**, **Ruang Epilog (Kapsul Medis Elena & Pintu Evakuasi)**, hingga **Epilog Komik (6 panel) → TAMAT → Credits → Victory Screen**.
- **3 Save Slots & 3 Tingkat Kesulitan**: Penyimpanan lokal 3 slot terpisah dengan tingkat kesulitan (`NORMAL`, `HARD`, `NIGHTMARE`) yang dipilih dan dikunci permanen per slot.

### 1.3 Goal of Project
- Menyajikan pengalaman *top-down roguelite survival* yang responsif, ringkas per sesi (±5–10 menit per lantai), menantang, dan *replayable*.
- Menghadirkan tema eksplorasi laboratorium laut dalam beserta narasi emosional sebagai diferensiasi kuat dibanding game *roguelite* sejenis (*Soul Knight*, *Enter the Gungeon*, *Cult of the Lamb*).
- Menghasilkan *playable full build* lengkap dari Main Menu, Prolog, Tutorial, Lobby, 5 Lantai (15 Stage + 5 Encounter Boss), hingga Ending dan Credits dalam durasi mata kuliah berjalan.
- Menjadi portofolio pengembangan game 2D *end-to-end* bagi seluruh anggota tim.

---

## 2. Team Roles, Participations, and Contributions

| Nama Anggota | NIM | Peran Utama | Kontribusi Utama |
| :--- | :---: | :--- | :--- |
| **Nizar Kurnia Alfaizi** | `0110223107` | Project Manager / Game Designer | Perancangan core loop, mekanik hazard tiap lantai, balancing ekonomi & senjata, penyusunan GDD, serta manajemen timeline tim. |
| **Muhammad Amir Al-Aqwa** | `0110223032` | Programmer (Gameplay & Systems) | Implementasi kontrol player, 6 senjata, AI musuh & 5 boss 2-fase, sistem hazard, multi-slot save, UI/HUD, cutscene viewer, dan optimasi performa. |
| **Muhammad Faisal Rosyid** | `0110223311` | Artist 2D (Pixel Art & Environment) | Pembuatan spritesheet Opus, musuh, 5 Boss, NPC (Finn, Shelly, Dr. Nereus, Elena), 6 senjata, peta 15 arena, dan ilustrasi panel komik. |
| **Muhammad Syahril Rizky Fauzan** | `0110223110` | Sound Designer (BGM & SFX) | Komposisi dan integrasi BGM tiap lantai/boss/menu/lobby, efek suara combat, UI, hazard, serta ambience laut dalam. |
| **Indri Rachma** | `0110223101` | Game Writer / QA-Tester | Penulisan cerita (Prolog, Lore Database, dialog NPC/Boss, Kilas Balik, Epilog), skenario playtesting, pencatatan bug, dan validasi balancing. |

---

## 3. Key Requirements Summary

### 3.1 Design Requirements
- **Visual Readability**: Latar laut dalam bernuansa gelap-dingin dipadukan dengan siluet musuh, proyektil, *telegraph* serangan, dan *Damage Numbers* berkontras tinggi agar aksi tetap terbaca jelas.
- **Progresi Terstruktur & Risk-Reward**: Setiap lantai menambah HP musuh (+35%/lantai) sekaligus menaikkan perolehan Pearls (+35%/lantai + bonus clear), dipadu hazard lingkungan yang semakin kompleks.
- **UI Minimalis namun Informatif**: HUD menampilkan nama stage, HP, sisa musuh, Pearls, kedalaman & timer, indikator senjata/amunisi/heat laser, serta objektif aktif tanpa menghalangi arena tengah.
- **Hub Persiapan yang Jelas**: Safe Area (Lobby) memisahkan peran **Shelly** (*Battle Shop*), **Upgrade Station**, **Profile & Inventory (`Tab`)**, **Finn** (progresi cerita/lore), dan **Lift Lab** (pemilihan lantai).
- **Juicy Audio-Visual Feedback**: *Screen-shake*, *squash & stretch*, *afterimage*, *hit flash*, *low-HP vignette*, *floating damage/immune text*, dan SFX responsif untuk setiap aksi.

### 3.2 Technology Requirements
- **Game Engine**: **Godot Engine 4.7** (GDScript) dengan renderer *Forward Plus* (D3D12 di Windows).
- **Modular Scene & Data Architecture**: Pemisahan scene visual (`.tscn`), data konfigurasi lantai (`FloorData` `.tres`), katalog terpusat (`WeaponCatalog`, `LoreDatabase`), dan 7 Autoload Singleton (`GameState`, `LoreDatabase`, `LobbyProgressState`, `SaveManager`, `StageManager`, `SfxManager`, `BgmManager`).
- **2D Physics Engine (Built-in Godot)**: Digunakan untuk kolisi karakter, dinding poligon oktagon arena, *knockback*, raycast peluru cepat/laser, serta area deteksi hazard dan interaksi.
- **Optimasi Rendering 2D**: *Static caching* pada elemen berat (badan batu gunung api *Thermal Flame Vent* & halftone backdrop komik), throttling `queue_redraw()`, dan penonaktifan *multi-pass* `PointLight2D` berlebih pada arena terang.
- **Version Control**: Git dengan alur kolaborasi terstruktur antar anggota tim.

### 3.3 People
Tim **"Sesuai Deskripsi"** terdiri atas 5 mahasiswa dengan pembagian peran khusus (Game Design/PM, Programming, 2D Art, Sound Design, Narrative/QA) sehingga produksi fitur, aset, audio, dan pengujian berjalan paralel.

### 3.4 Timeframe

| Periode | Fokus Utama & Deliverable |
| :--- | :--- |
| **Minggu 1–2** | Finalisasi konsep & GDD awal, riset referensi, setup repository Godot 4.7, prototipe movement 360°, bidik mouse, dan tembakan dasar. |
| **Minggu 3–5** | Implementasi core loop: 4 tipe musuh dasar, `EnemySpawner` (*staggered waves*), sistem Pearls, Lobby, Battle Shop, dan Upgrade Station. |
| **Minggu 6–8** | Implementasi 5 Lantai (15 Stage), hazard unik tiap lantai (*Whirlpool*, *Floor Darkness*, *Acid Pool*, *Thermal Flame Vent*), serta 6 senjata & 18 Battle Gear. |
| **Minggu 9–10** | Implementasi 5 Boss 2-fase (*Armored Crab Sovereign*, *Duo Jellyfish*, *The Light Deceiver*, *Abyssal Jaws*, *Octa*), multi-slot Save System, dan 3 Difficulty Modes. |
| **Minggu 11–12** | Integrasi narasi lengkap: Prolog Komik, Map Tutorial interaktif, Lore Delivery Finn, Kilas Balik Komik, Ruang Epilog, Epilog Komik, TAMAT, dan Credits. |
| **Minggu 13–14** | Playtesting menyeluruh, balancing ekonomi & combat, perbaikan bug Level 3/5 & UI, optimasi FPS, build final, dan finalisasi dokumentasi GDD. |

---

## 4. Concept Summary

### 4.1 Title
**Abyssal Survival**

### 4.2 Gameplay Hook
Pemain mengendalikan **Opus** secara bebas di arena laut dalam, membidik manual dengan mouse, bermanuver menembus bahaya dengan *Dash*, dan memilih kombinasi 2 senjata + 2 Battle Gear yang tepat untuk menaklukkan 5 lantai kedalaman ber-hazard unik. Setiap lantai yang ditaklukkan mengungkap petunjuk eksperimen rahasia **Dr. Nereus** dan membawa Opus semakin dekat kepada kebenaran tragis di balik hilangnya **Octa**.

### 4.3 Genre
2D Top-Down Action Roguelite / Arena Survival Shooter.

### 4.4 Theme
Eksplorasi dan survival laboratorium bawah laut gelap (*Deep-Sea Bio-Sci-Fi*): makhluk laut bermutasi, radiasi bioluminesen, ancaman lingkungan ekstrem, serta konflik emosional antara ikatan keluarga dan obsesi ilmuwan.

### 4.5 Platform
**PC (Windows)** — Resolusi native `1920 × 1080` dengan kontrol utama **Keyboard (`WASD` + shortcut) & Mouse**.

---

## 5. Target Audience & Market Analysis

- **Penggemar Action Roguelite (Usia 15–30 tahun)**: Pemain yang menyukai *Soul Knight*, *Enter the Gungeon*, *Cult of the Lamb*, atau *Nuclear Throne* dan mencari variasi tema bawah laut dengan narasi utuh.
- **Pemain Sesi Ringkas & Replayable**: Pemain yang menginginkan sesi permainan padat (±5–10 menit per lantai) dengan progresi permanen antar-run, pilihan build senjata/gear beragam, serta tantangan mode `HARD` dan `NIGHTMARE`.
- **Evaluator Akademik**: Dosen/asisten mata kuliah Pemrograman Game yang menilai kelengkapan arsitektur teknis, kualitas *game feel*, keseimbangan ekonomi, kelengkapan narasi, dan kerapian eksekusi.

---

## 6. Game Setting & Story

### 6.1 Premis
> *Perjalanan seorang kakak gurita menembus lima kedalaman laboratorium bawah laut demi menyelamatkan adiknya dari eksperimen terlarang.*

### 6.2 Alur Cerita Lengkap
1. **Prolog (Cutscene Komik 5 Panel — 2 Halaman)**:
   - Di perairan dangkal yang hangat dan cerah, **Opus** dan adiknya **Octa** hidup damai di antara terumbu karang.
   - Sebuah kapal selam penelitian misterius tiba-tiba menurunkan kerangkeng besi, menculik keduanya, dan membawa mereka ke fasilitas laboratorium rahasia bawah laut.
   - Eksperimen berbahaya memicu ledakan reaktor yang menghancurkan laboratorium. Opus tertimbun reruntuhan, sementara Octa diseret sosok misterius turun ke kedalaman terdalam.
2. **Tutorial Escape & Penyelamatan Finn**:
   - Opus tersadar di reruntuhan laboratorium (*-200m*), membebaskan diri dari puing (*QTE Space*), menemukan **Abyssal Nautilus Pistol**, menumbangkan Kepiting mutan pertama, lalu menolong **Finn** (peneliti/penyelam yang terjebak reruntuhan). Bersama **Shelly**, mereka menjadikan reruntuhan lab sebagai markas aman (**Lobby**).
3. **Penyelaman Lantai 1–4 (Investigasi Lore)**:
   - Di setiap lantai, Opus menghadapi makhluk laut hasil eksperimen yang bermutasi serta Boss penjaga sektor.
   - Setiap Boss Lantai 1–4 menjatuhkan **Boss Lore Item** (catatan & barang bukti eksperimen) yang harus diserahkan kepada **Finn** di Lobby untuk membuka akses lantai berikutnya dan merangkai kebenaran di balik fasilitas **Dr. Nereus**.
4. **Klimaks Lantai 5 & Kilas Balik (Cutscene Komik 3 Panel)**:
   - Di *Breached Abyssal Core (-2,000m)*, Opus berhadapan dengan **Gurita Raksasa (???)**. Setelah melumpuhkannya dan mendekat untuk eksekusi (`[E]`), kilas balik masa kecil mereka terputar—terungkap kenyataan pahit bahwa monster raksasa tersebut adalah **Octa** yang dimutasi secara ekstrem oleh **Dr. Nereus** demi menciptakan formula penyembuh penyakit fatal putrinya, **Elena**.
   - **Dr. Nereus** muncul singkat lalu kabur ke ruang terdalam melalui pintu utara.
5. **Ruang Epilog & Cutscene Penutup (Komik 6 Panel — 2 Halaman)**:
   - Di **Ruang Kapsul Medis**, laboratorium mulai runtuh. Opus menemukan **Elena** terbaring lemah di dalam kapsul medis serta pengorbanan terakhir Dr. Nereus.
   - Memenuhi pesan terakhir Octa, Opus melepaskan kapsul medis Elena (`[E]`), membawanya menuju **Pintu Keluar Evakuasi** di utara ruangan, lalu melesat naik menuju terumbu karang yang tenang.
   - Di perairan dangkal yang damai, formula bekerja dan Elena siuman. Opus meletakkan *Research Tag* milik Octa sebagai pengingat—kehilangan adiknya tidak membuatnya memilih balas dendam, melainkan menjaga kasih sayang yang selalu dimiliki Octa.
   - Ditutup dengan layar **TAMAT**, **Credits**, dan **Victory Screen**.

---

## 7. Gameplay System

### 7.1 Core Gameplay Loop
```text
[Lobby / Safe Zone]
  ├─ Bicara dengan Finn (serahkan Boss Lore Item -> buka Lantai 2–5)
  ├─ Belanja di Battle Shop Shelly (Senjata, Amunisi, 18 Battle Gear)
  ├─ Upgrade di Upgrade Station (Senjata Lv 1–5 & 6 Core Diver Upgrades Lv 1–5)
  ├─ Atur Loadout di Profile & Inventory [Tab] (Primary/Secondary + 2 Gear Aktif)
  └─ Masuk Lift Lab [E] -> Pilih Lantai (1–5)
         │
         ▼
[Stage 1 & Stage 2: Arena Wave Combat]
  ├─ Lewati Trigger Line -> Staggered Enemy Waves + Hazard Lantai aktif
  ├─ Kalahkan semua musuh -> Pemulihan +2 HP (atau +3 dgn Scavenger Pack) + Bonus Stage Clear Pearls
  └─ Masuk Exit Portal [E] menuju Stage berikutnya
         │
         ▼
[Stage 3: Boss Arena (2-Fase)]
  ├─ Dialog Intro Boss -> Pertarungan Fase 1 -> Cutscene Fase 2 (HP <= 50%, Immune)
  ├─ Kalahkan Boss -> Bonus Boss Pearls + Drop Boss Lore Item (Lv 1–4) / Eksekusi & Epilog (Lv 5)
  └─ Keluar lewat Exit Portal -> Level Win Pop-Up -> Kembali ke Lobby
```

#### 7.1.1 Rules and Mechanics
- **Movement, Dash & Trigger Line**: Pemain bergerak bebas 360°; combat di setiap stage baru dimulai setelah pemain melewati *Trigger Line* di pintu masuk arena. *Dash* (`Space`) memberi *i-frames* untuk menembus serangan dan musuh.
- **Sistem Senjata, Amunisi & Laser**:
  - Pistol starter memiliki amunisi tak terbatas (`∞`).
  - SMG, Shotgun, Sniper, dan Bazooka memiliki kapasitas magasin & cadangan peluru (tidak otomatis penuh antar-stage; pemain mengisi ulang melalui *Ammo Pack* di Battle Shop).
  - **Abyssal Angler Photon Laser** tidak memakai peluru, melainkan sistem **Charge hingga 2 detik** (damage hingga `3.6×`, lebar sinar dan pierce meningkat) dengan bar **Heat & Overheat Cooldown (5.5 detik)**.
- **Hazard Lingkungan Unik per Lantai**:
  - **Level 1**: Arena latihan Bio-Lab bersih tanpa hazard lingkungan.
  - **Level 2 (*Whirlpool*)**: Pusaran air periodik yang menarik pemain ke pusat (dapat dikurangi dengan *Anchor Boots*).
  - **Level 3 (*Floor Darkness*)**: Kegelapan pekat; pemain hanya melihat dalam radius lentera (`250 px`, menyempit menjadi `215 px` pada Fase 2 Boss; dapat diperluas dengan *Abyssal Flashlight*). **Anglerfish & Boss Anglerfish kebal serangan saat berada di tempat gelap** dan hanya bisa dilukai ketika masuk sorotan cahaya pemain.
  - **Level 4 (*Acid Pool*)**: Kolam asam beracun yang melukai dan memperlambat gerakan (jeda damage dapat diperpanjang dengan *Hazmat Coating*).
  - **Level 5 (*Thermal Flame Vent*)**: 4 kawah hidrotermal di sudut arena yang menyemburkan api panas secara bergantian acak 1 per 1 dengan fase *Warning* yang jelas sebelum *Erupting*.
- **Sistem Ekonomi Abyssal Pearls**:
  - Drop Pearls kroco naik **+35% per lantai** (`1.0×` di Lv 1 hingga `2.4×` di Lv 5).
  - Bonus *Stage Clear*: `+25 × lantai` Pearls (Stage 1) dan `+35 × lantai` Pearls (Stage 2).
  - Bonus *Boss Clear*: `20 × 3 × lantai` Pearls (`60 / 120 / 180 / 240 / 300 P`) ditambah reward kill Boss (`25–80 P`).
  - Dapat diperbesar lebih lanjut lewat upgrade **Treasure Sonar** (`+20%/Lv`) dan gear **Sonar Pearl Collector** (`+12%`).

#### 7.1.2 Gameplay Modes & Tingkat Kesulitan
- **Campaign / Survival Mode (5 Lantai × 3 Stage)**: Mode utama beralur cerita dari Prolog & Tutorial hingga Final Boss Lantai 5 dan Ruang Epilog, dilengkapi fitur *replay* lantai untuk mengumpulkan Pearls dan melengkapi seluruh Armory.
- **3 Tingkat Kesulitan (Dikunci Permanen per Save Slot)**:

| Tingkat Kesulitan | HP Musuh & Boss | Damage Musuh & Boss | Kecepatan Gerak | Karakteristik |
| :--- | :---: | :---: | :---: | :--- |
| **NORMAL** | `1.0×` | `1.0×` | `1.0×` | Seimbang, ideal untuk eksplorasi cerita & pemain baru. |
| **HARD** | `1.5×` | `1.5×` | `1.15×` | Menantang, menuntut manajemen posisi & build gear. |
| **NIGHTMARE** | `2.0×` | `2.0×` | `1.30×` | Ekstrem, musuh & boss sangat agresif di kedalaman hadal. |

#### 7.1.3 Sistem Armory, Battle Gear & Upgrade
**A. 6 Senjata Opus Ocean-Tech (Upgrade Lv 1–5):**

| Senjata | Kategori | Harga Beli | Base Upgrade | Harga Amunisi | Karakteristik Utama |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Abyssal Nautilus Pistol** | Pistol | Gratis (Starter) | 44 P × Lv | ∞ | Mag 7, Water-Ink Plasma serbaguna |
| **Abyssal Jellyfish Shock SMG** | SMG | 140 P | 60 P × Lv | 8 P (+30) | Fire rate sangat cepat, Mag 30–45 |
| **Abyssal Crustacean Flak Shotgun** | Shotgun | 190 P | 68 P × Lv | 11 P (+8) | 6× peluru sebar, bonus *close-range* |
| **Cyber-Marlin Rail Sniper** | Sniper | 255 P | 80 P × Lv | 10 P (+5) | Damage tinggi (105+), *pierce* 3 musuh |
| **Abyssal Shark-Jaw Bazooka** | Bazooka | 340 P | 92 P × Lv | 9 P (+2) | Ledakan AoE besar (*splash radius* 190 px) |
| **Abyssal Angler Photon Laser** | Laser | 440 P | 108 P × Lv | Heat System | Charge 2s (`3.6×` DMG & lebar), *pierce* tinggi |

**B. 18 Battle Gear Pasif (Beli 1×, Maksimal 2 Slot Aktif):**

| Battle Gear | Harga | Efek Pasif |
| :--- | :---: | :--- |
| **Abyssal Flashlight** | 75 P | +45 px radius cahaya (sangat efektif di Level 3) |
| **Anchor Boots** | 85 P | -25% tarikan *Whirlpool* (Lv 2) & +8% kecepatan mundur |
| **Gyro Stabilizer** | 90 P | -15% sebaran peluru & +6% gerak saat *charge* Laser |
| **Scavenger Pack** | 90 P | Pemulihan *Stage Clear* +1 HP ekstra |
| **Abyssal Ammo Belt** | 95 P | +12% kapasitas magasin & total peluru |
| **Abyssal Flippers** | 95 P | +15 Move Speed |
| **Hazmat Coating** | 95 P | +25% jeda damage *Acid Pool* (Lv 4) & *Flame Vent* (Lv 5) |
| **Fast Reload** | 100 P | +10% kecepatan reload & -10% durasi overheat Laser |
| **Shockwave Fins** | 100 P | *Dash* memicu gelombang air ber-damage & *knockback* (CD 3.5s) |
| **Swift Thruster** | 105 P | -8% cooldown *Dash* & +12% pendinginan Laser |
| **Adrenaline Ink** | 105 P | Saat HP kritis (≤30%): +8% Damage & +15 Move Speed |
| **Harpoon Tips** | 110 P | +1 *Pierce* peluru & +40 kecepatan peluru |
| **Sonar Pearl Collector** | 115 P | +12% bonus perolehan *Abyssal Pearls* |
| **Abyssal Damage Core** | 120 P | +6% bonus damage seluruh senjata |
| **Precision Lens** | 120 P | 18% peluang *Critical Hit* (`1.45×` damage) |
| **Vampiric Barnacle** | 120 P | Pulihkan +1 HP setiap mengalahkan 25 musuh |
| **Reinforced Dive Suit** | 125 P | +1 Max HP & +0.12s durasi kebal setelah terkena hit |
| **Bubble Shield** | 130 P | Menyerap 1 serangan penuh secara gratis (pulih tiap 60 detik) |

**C. 6 Core Diver Upgrades (Lv 1–5, Biaya `base_cost × (lv + 1)`):**

| Upgrade | Base Cost | Efek per Level |
| :--- | :---: | :--- |
| **Reinforced Exosuit** | 35 P | +1 Max HP / Lv |
| **Streamlined Tentacles** | 35 P | +20 Move Speed / Lv |
| **High-Pressure Nozzle** | 35 P | +120 Bullet Speed / Lv |
| **Hydro Thrusters** | 40 P | -12% Dash Cooldown / Lv |
| **Treasure Sonar** | 45 P | +20% Bonus Pearls / Lv |
| **Abyssal Ink Core** | 50 P | +12% Bonus Damage / Lv |

### 7.2 Summary of Game Options
Menu **Options** (dapat diakses dari Main Menu maupun Pause Menu) menyediakan:
1. **Pengaturan Audio**: Slider **Master Volume**, **Music (BGM) Volume**, dan **SFX Volume** terpisah (tersimpan global di `user://settings.cfg`).
2. **Pengaturan Tampilan**: Toggle **Fullscreen / Windowed** dan **VSync**.
3. **Kustomisasi Main Menu**: Pemilihan **Background Theme** (2 tema latar laut dalam) dan **Main Menu BGM Track** (3 pilihan musik: *Pressure at Zero*, *Beneath the Heavy Tide*, *Glass Bells in the Brine*).
4. **Penyimpanan Otomatis**: Progres lantai, Lore Item, status ending, Pearls, senjata, amunisi, upgrade, dan loadout tersimpan otomatis pada **3 Save Slot** independen (`user://save_slot_1..3.cfg`).

---

## 8. Art Design (Visual & Audio)

### 8.1 Visual Direction
- **Gaya Grafis**: 2D pixel art / ilustrasi top-down dengan palet laut dalam gelap-dingin (biru tua, teal, merah karang, ungu abisal, hijau toksik, magma merah-magenta) dipadukan dengan efek bioluminesen berkontras tinggi agar siluet karakter, proyektil, dan telegraph mudah dibaca.
- **Cutscene Bergaya Komik Multi-Panel**: Menggunakan tata letak panel asimetris (terinspirasi gaya komik *Zenless Zone Zero*) dengan latar atmosferik, strip diagonal, *halftone* pinggir, animasi *pop-in* per panel, *screen-shake*, *flash*, serta kotak dialog dengan potret ekspresi karakter.
- **Animasi & Efek Prosedural**: *Spritesheet* animasi untuk karakter/musuh/boss dipadukan dengan *squash & stretch*, *hover bobbing*, bayangan lantai, *afterimage dash*, percikan partikel, serta efek *hit-flash* dan *damage number*.

### 8.2 Reference Art
- **Gameplay & Readability**: *Soul Knight*, *Enter the Gungeon*, *Nuclear Throne*.
- **Cutscene Presentation**: Gaya panel komik dinamis ala *Zenless Zone Zero*.
- **Tema & Karakter**: Biota laut nyata (gurita, kepiting, ubur-ubur, anglerfish, hiu berjalan) dengan sentuhan mutasi bio-eksperimental.

### 8.3 Environment Description

| Area / Lantai | Kedalaman | Nuansa Visual & Hazard |
| :--- | :---: | :--- |
| **Prologue Tutorial Corridor** | `-200m` | Lorong reruntuhan laboratorium linear berdebu dengan lampu alarm merah, puing baja, dan gerbang laser. |
| **Abyssal Ruined Lab (Lobby)** | Safe Zone | Markas aman dengan NPC **Finn**, **Shelly** (Battle Shop), **Upgrade Station**, dan **Lift Lab** menuju kedalaman. |
| **Abyssal Lab Lift (Loading)** | Transisi | Layar transisi kabin lift kaca dengan indikator *Depthmeter* animasi saat turun ke lantai tujuan. |
| **Level 1 — Sunken Bio-Lab** | `-200m` | Fasilitas laboratorium terendam bernuansa biru-hijau terang; arena pembuka tanpa hazard lingkungan. |
| **Level 2 — Crimson Reef** | `-450m` | Terumbu karang merah pekat dengan hazard **Whirlpool** (pusaran air penarik pemain). |
| **Level 3 — Amethyst Cavern** | `-800m` | Gua kristal ungu gelap dengan hazard **Floor Darkness** (jarak pandang terbatas lentera pemain). |
| **Level 4 — Biohazard Dump** | `-1,250m` | Zona pembuangan limbah hijau toksik dengan hazard **Acid Pool** (damage berkala & efek slow). |
| **Level 5 — Breached Abyssal Core** | `-2,000m` | Inti fasilitas hadal bernuansa merah-magenta dengan 4 hazard **Thermal Flame Vent** (semburan api hidrotermal bergantian). |
| **Ruang Epilog (Medical Chamber)** | `-2,000m` | Ruangan kapsul medis yang perlahan runtuh dengan puing berjatuhan, kapsul **Elena**, **Dr. Nereus**, dan **Pintu Keluar Evakuasi**. |

### 8.4 Game Characters

#### Karakter Utama & NPC
- **Opus (Protagonis)**: Gurita lincah dengan perlengkapan penyelam dan 8 tentakel; menguasai 6 senjata *Ocean-Tech* dan manuver *Dash*.
- **Octa**: Adik Opus yang diculik dan dijadikan subjek eksperimen terakhir hingga bermutasi menjadi Final Boss Lantai 5.
- **Finn (NPC Lobby)**: Rekan yang diselamatkan Opus di tutorial; menganalisis *Boss Lore Item* untuk membuka lantai 2–5.
- **Shelly (NPC Lobby)**: Pengelola **Battle Shop** yang menyediakan senjata, amunisi, dan 18 Battle Gear.
- **Dr. Nereus & Elena**: Ilmuwan pemimpin fasilitas abisal yang melakukan eksperimen terlarang demi menyembuhkan putrinya, Elena.

#### Musuh Reguler (Kroco)
- **Kepiting Mutan (*Crab*)**: Petarung jarak dekat bertipe *bruiser* dengan tebasan capit beracun.
- **Ubur-ubur Biru (*Jellyfish Blue*)**: Penyerang jarak jauh yang menembakkan bola plasma listrik (*Electric Projectile*).
- **Ubur-ubur Merah (*Jellyfish Red*)**: Penyerang jarak menengah-dekat dengan ledakan pulsa listrik AoE 360° disertai telegraph jelas.
- **Anglerfish Keroco**: Predator kegelapan di Level 3; bergerak lebih cepat dan **kebal serangan saat di luar cahaya pemain**, menyerang dengan *lunge* cepat.
- **Hiu Berjalan (*Walking Shark*)**: Predator agresif di Level 4–5 dengan telegraph garis lurus sebelum melakukan *dash* berkecepatan tinggi.

#### Daftar Boss (Stage 3 Setiap Lantai — Semua 2 Fase)
1. **Level 1 — Armored Crab Sovereign**: Serangan capit berat, proyektil gelembung, dan *Fase 2: Amukan*.
2. **Level 2 — Duo Jellyfish Boss (*Abyssal Storm* & *Crimson Volt*)**: Pertarungan ganda dengan pilar petir, rantai listrik, nova listrik, dan *Fase 2: Amukan Kembar*.
3. **Level 3 — The Light Deceiver (*Abyssal Emperor*)**: Gigitan rahang, *lunge*, tembakan *Lure Orbs*, serta *Fase 2: Kegelapan Abisal* (mempersempit jarak pandang pemain, teleportasi ke seberang arena, memadamkan lenteranya, dan kebal di luar sorotan cahaya pemain).
4. **Level 4 — Abyssal Jaws (*Walking Shark Boss*)**: *Predator Dash*, tebasan brutal, dan *Fase 2: Predator*.
5. **Level 5 — Gurita Raksasa (???) / Octa**: *Tentacle Lash*, *Abyssal Leap Slam & Tidal Shockwave Ring*, *Ink Storm Overdrive* (awan tinta berbahaya), *Fase 2: Overdrive*, serta mekanik **Terkulai & Eksekusi `[E]`** pada penyelesaian pertama.

### 8.5 Audio Direction
- **BGM Dinamis (`BgmManager`)**: Musik latar berbeda untuk Main Menu (3 track pilihan), Lobby, setiap Lantai (Lv 1–5), dan setiap pertarungan Boss (Boss 1–5), lengkap dengan transisi *fade* halus.
- **SFX Responsif (`SfxManager`)**: Efek suara lengkap untuk tiap kategori tembakan senjata (pistol, SMG, shotgun, sniper, bazooka, laser normal/charge/charged), reload per kategori, *hit/immune/death*, *dash*, *pickup/heal*, alarm/hazard, *terminal beep*, dan *UI click/dialog* (dengan fallback prosedural `AudioStreamWAV`).
- **Ambience Bawah Laut**: Lapisan suara kedalaman laut yang memperkuat atmosfer khususnya di Lobby dan Ruang Epilog yang hening.

---

## 9. User Interface & Control Design

### 9.1 In-Game UI Design
- **Top HUD**: Nama lantai & stage aktif, penghitung sisa musuh (`MUSUH X/Y`), jumlah *Abyssal Pearls*, indikator kedalaman & timer run, serta tombol akses cepat **Menu** (`ESC`).
- **HP & Status**: Bar/ikon HP pemain, efek *Low-HP Red Vignette* saat kritis, serta *floating health bar* di atas musuh terluka dan *Boss Health Bar* di bagian atas layar.
- **Weapon & Ammo HUD**: Menampilkan senjata *Primary/Secondary* aktif, sisa peluru magasin/cadangan, progres *reload*, atau bar **Laser Charge & Heat/Overheat**.
- **Objective & Prompt Interaksi**: Panduan objektif kontekstual serta label interaksi `[E]` mengambang di dekat NPC, pintu, kapsul, dan *Boss Lore Item*.
- **Comic Cutscene Viewer**: Tata letak panel komik responsif dengan kotak dialog di bagian bawah, potret ekspresi speaker, indikator progres panel, tombol **LANJUT**, dan **LEWATI `[ESC]`** (khusus Prolog).

### 9.2 Out-of-Game & Hub UI Design
- **Main Menu**: Latar laut dalam berkustomisasi tema & BGM, tombol *Mulai / Lanjutkan*, *Options*, *Credits*, dan *Keluar*.
- **Save Slot Menu**: Pemilihan 3 slot penyimpanan dengan ringkasan progres, pilihan tingkat kesulitan terkunci per slot, dan opsi hapus slot.
- **Hub Menus**: **Battle Shop** (tab Senjata, Amunisi, Battle Gear), **Upgrade Station** (tab Senjata & Diver Upgrades), **Profile & Inventory** (loadout 2 senjata + 2 gear aktif), dan **Stage/Floor Selector** (Lift Lab).
- **Result & Overlay Screens**: **Pause Menu**, **Options Menu**, **Stage Clear Banner**, **Level Win Pop-Up** (statistik run + pengingat setor Lore Item ke Finn), **Death Screen** (Retry / Kembali ke Lobby), **Credits**, dan **Victory Screen**.

### 9.3 Control Design

| Input | Fungsi |
| :--- | :--- |
| `W` `A` `S` `D` | Bergerak 360° |
| `Mouse` | Membidik arah serangan |
| `Klik Kiri` | Menembak (tahan untuk *Charge* pada Laser) / Lanjut dialog & panel komik |
| `Space` | *Dash* (i-frames) / QTE Tutorial / Lanjut dialog & komik |
| `Q` | Ganti senjata (*Primary* ↔ *Secondary*) |
| `R` | *Reload* senjata |
| `E` | Interaksi (Finn, Shelly, Upgrade Station, Lift Lab, Exit Portal, Lore Item, Kapsul Elena, Eksekusi Boss) |
| `Tab` | Buka / tutup *Profile & Inventory* (di Lobby) |
| `ESC` | Pause Menu / Kembali / Lewati Prolog |
| `F1` | Toggle God Mode (khusus debug/testing) |

---

## 10. Level Progression & Re-design Notes

Selama pengembangan dari Draft v0.1 menuju Final Build v1.0, beberapa perubahan desain penting diterapkan berdasarkan hasil *playtesting*:
1. **Pergantian "Arus Laut Tunggal" menjadi Hazard Unik per Lantai**: Untuk menghindari repetisi, setiap lantai diberi identitas mekanik tersendiri (*Whirlpool* Lv 2, *Floor Darkness* Lv 3, *Acid Pool* Lv 4, *Thermal Flame Vent* Lv 5).
2. **Transisi dari "Random Level-Up Cards" ke Sistem Armory + Battle Gear di Lobby**: Memberi pemain kendali penuh membangun *loadout* (2 senjata + 2 gear pasif) dan memperjelas fungsi markas Lobby bersama Finn & Shelly.
3. **Progresi Berbasis Cerita (Finn Gate)**: Pembukaan lantai 2–5 diikat pada penyerahan *Boss Lore Item* kepada Finn agar alur narasi selalu tersampaikan secara alami.
4. **Rebalancing Ekonomi (v1.0)**: Penambahan scaling drop Pearls (+35%/lantai), bonus Stage Clear Stage 1–2, penyesuaian bonus Boss Clear (+33%), serta pemangkasan harga senjata (-15%), upgrade senjata (-20%), Diver Upgrades (-25%), Battle Gear (-18%), dan amunisi (-35%) agar progresi 1 playthrough terasa adil tanpa *grinding* berlebihan.
5. **Optimasi Performa & Cutscene Komik**: Mengganti cutscene statis awal dengan *ZZZ-style Comic Cutscene Viewer* ber-caching statis, serta mengoptimasi *Thermal Flame Vent* dan redraw musuh agar FPS stabil di seluruh lantai termasuk Lantai 5.

---

## 11. Detail of the Technical Design

### 11.1 Arsitektur Engine & Autoload Singletons
Proyek dibangun menggunakan **Godot Engine 4.7 (GDScript)** dengan struktur modular berbasis scene (`.tscn`), resource (`.tres`), dan **7 Autoload Global**:
- `GameState`: Menyimpan status run, HP, ekonomi Pearls, difficulty multiplier, kepemilikan & level senjata/upgrade/gear, amunisi, serta state *heat* laser.
- `LoreDatabase`: Basis data seluruh dialog cerita, interkom, item lore boss, kilas balik, dan epilog.
- `LobbyProgressState`: Mengelola progres lantai terbuka, koleksi & penyerahan *Boss Lore Item*, status event cerita, dan flag `ending_completed`.
- `SaveManager`: Menangani penyimpanan lokal `ConfigFile` untuk 3 save slot (`user://save_slot_1..3.cfg`) dan pengaturan global (`user://settings.cfg`).
- `StageManager`: Mengatur perpindahan antar-stage, Lobby, Ruang Epilog, dan Victory Screen via transisi Lift Lab.
- `SfxManager` & `BgmManager`: Pengelolaan audio pooling SFX, rate-limiting, serta pemutaran & *fading* BGM.

### 11.2 Requirements Analysis
- **Hardware Minimum**: CPU Dual-Core 2.0 GHz, RAM 4 GB, GPU mendukung Vulkan/D3D12 (terintegrasi modern), resolusi layar 1280×720 (direkomendasikan 1920×1080), penyimpanan < 500 MB.
- **Software**: Godot Engine 4.7, Git, alat pixel art & pengolah audio (`.ogg` / `.wav`).
- **System Intelligence (AI)**:
  - Kroco menggunakan *state machine* berbasis jarak & kondisi (Idle → Chase → Windup/Telegraph → Attack/Dash/Lunge → Recover) dengan pemrosesan khusus kegelapan untuk Anglerfish.
  - Seluruh 5 Boss menggunakan *2-Phase Finite State Machine* dengan transisi Fase 2 *one-way latch* pada HP ≤ 50%, cutscene transisi *invulnerable*, serta *cooldown* skill yang terkoordinasi.
- **Data Management**: Penyimpanan lokal berbasis `ConfigFile` Godot (`user://`) yang ringan, mudah dibaca, dan aman terhadap *migrasi save* lama.

### 11.3 Struktur Direktori Proyek
```text
abyssal-survival-the-game/
├── assets/          # Ilustrasi panel komik, sprite & portrait NPC, props, dan SFX
├── autoload/        # 7 Singleton global (GameState, LoreDatabase, LobbyProgressState, SaveManager, StageManager, SfxManager, BgmManager)
├── bosses/          # 5 Boss 2-fase + BossFxHelper & BossHudHelper
├── data/            # FloorData resources (floor_1..5.tres) & WeaponCatalog
├── enemies/         # BaseEnemy, 5 variasi kroco, proyektil, & EnemySpawner
├── hub/             # Lobby (safe zone), NPC Finn & Shelly, Lift, & Upgrade Station
├── player/          # Controller Opus, 6 scene senjata, peluru, & VFX ledakan/laser
├── prologue/        # PrologueManager, PrologueCutscene (komik), TutorialMap, QTE, DialogueBox
├── stages/          # BaseStage, ExitPortal, 15 stage (floor_1..5), 4 hazard, Flashback, EpilogRoom & EpilogCapsule
├── ui/              # Main Menu, Save Slot, ComicCutsceneViewer, HUD, Shop, Upgrade, Profile, Pause, Options, Win/Death/Victory Screens
└── project.godot    # Konfigurasi proyek Godot 4.7
```

---

## 12. Appendices (Checklists & Economy Reference)

### 12.1 Internal Economy & Design Checklist

| Aspek | Deskripsi Verifikasi | Status |
| :--- | :--- | :---: |
| **Konsep & Narasi** | Alur cerita Prolog → Tutorial → Lv 1–4 (Finn Lore Gate) → Lv 5 (Flashback → Ruang Epilog → Epilog Komik → TAMAT) utuh dan konsisten. | `[✓]` |
| **Sistem Serangan Manual** | Bidik 360° mouse, 6 senjata berbeda rasa (*feel*), sistem amunisi, dan *charge/overheat* Laser responsif. | `[✓]` |
| **Keseimbangan Ekonomi** | Drop scaling +35%/lantai, bonus Stage Clear 1–2, bonus Boss Clear, dan harga shop/upgrade seimbang (±2.160 P pada Lv 1–4). | `[✓]` |
| **Variasi Build** | 6 Senjata + 18 Battle Gear (2 slot aktif) + 6 Core Diver Upgrades mendorong variasi taktik tiap lantai. | `[✓]` |
| **Visual Readability** | Kontras arena, telegraph serangan, dan aturan kegelapan Level 3 (termasuk Anglerfish & Blue Jellyfish) jelas dan adil. | `[✓]` |
| **Performa & Stabilitas** | Optimasi *Thermal Flame Vent* Level 5, redraw musuh/HP bar, dan *ComicCutsceneViewer* menjaga FPS stabil tanpa warning Godot. | `[✓]` |

### 12.2 Balance & Fairness Checklist

| Aspek | Deskripsi Verifikasi | Status |
| :--- | :--- | :---: |
| **Kurva Kesulitan** | Scaling HP +35%/lantai dan 3 mode kesulitan (`NORMAL`, `HARD`, `NIGHTMARE`) teruji dan terkunci per save slot. | `[✓]` |
| **Fairness Hazard** | *Whirlpool*, *Floor Darkness*, *Acid Pool*, dan *Thermal Flame Vent* memiliki indikator/telegraph jelas dan *counter gear* khusus. | `[✓]` |
| **Fairness Boss** | Seluruh 5 Boss 2-fase memiliki telegraph serangan, i-frame transisi Fase 2 yang jelas, serta *Boss Anglerfish* konsisten dengan aturan cahaya. | `[✓]` |
| **Alur Replay & Save** | 3 Save Slot menyimpan seluruh progres & flag `ending_completed`; replay Level 5 menampilkan *Win Pop-Up* normal tanpa mengulang ending paksa. | `[✓]` |

### 12.3 Feedback Mechanisms

| Saluran | Mekanisme yang Diimplementasikan |
| :--- | :--- |
| **Visual** | *Floating Damage/Immune Numbers*, *hit-flash*, *squash & stretch*, *dash afterimage*, *screen-shake*, *low-HP vignette*, *telegraph* serangan/hazard, dan *Stage Clear Banner*. |
| **Audio** | SFX spesifik tiap kategori senjata, reload, hit, immune, dash, hazard warning/eruption, stage clear, boss phase, serta BGM terpisah tiap lantai & boss. |
| **Progress** | HUD sisa musuh, Pearls, kedalaman & timer, indikator amunisi/heat, penanda *Boss Lore Item* untuk Finn, dan *Level Win Pop-Up* statistik run. |
| **Narasi** | Cutscene komik multi-panel (*Prolog*, *Kilas Balik*, *Epilog*), dialog interaktif berpotret karakter, *boss barks*, serta *TAMAT* & *Credits*. |
