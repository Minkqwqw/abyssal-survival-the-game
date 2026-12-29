# Abyssal Survival

**Abyssal Survival** adalah game 2D top-down roguelite / arena survival shooter bertema laut dalam yang dikembangkan menggunakan **Godot Engine 4.7** (GDScript) untuk proyek **Mata Kuliah Pemrograman Game** oleh **Tim "Sesuai Deskripsi"**.

---

## Fitur Utama

- **Cerita Lengkap & Cutscene Bergaya Komik Multi-Panel**:
  - **Prolog**, **Kilas Balik (Lantai 5)**, dan **Epilog** disajikan dalam format panel komik dengan ilustrasi latar, dialog berpotret karakter, dan efek sinematik.
  - **Map Tutorial Interaktif** pasca-prolog (QTE lepas dari reruntuhan, latihan gerak & menembak, hingga menyelamatkan **Finn**).
  - **Progresi Berbasis Cerita di Lobby**: kalahkan Boss Lantai 1–4 untuk memperoleh *Boss Lore Item*, lalu serahkan kepada **Finn** di Lobby guna membuka lantai kedalaman berikutnya, serta berbelanja di **Battle Shop** milik **Shelly**.
  - **Ending & Replay Lantai 5**: penyelesaian Lantai 5 pertama kali membuka sekuens **Kilas Balik → Ruang Epilog (kapsul Elena & pintu evakuasi) → Cutscene Komik Epilog → TAMAT → Credits → Victory Screen**; pengulangan (*replay*) Lantai 5 setelah tamat menampilkan *Win Pop-Up* normal.
- **5 Level × 3 Stage (15 Stage)** dengan tema lingkungan, BGM, dan hazard unik di tiap kedalaman:
  1. **Level 1 — Sunken Bio-Lab (-200m)**: Crab & *Armored Crab Sovereign* (Boss)
  2. **Level 2 — Crimson Reef (-450m)**: Hazard *Whirlpool*, Jellyfish Blue/Red & *Duo Jellyfish Boss*
  3. **Level 3 — Amethyst Cavern (-800m)**: Hazard *Floor Darkness*, Anglerfish & *The Light Deceiver* (Boss)
  4. **Level 4 — Biohazard Dump (-1,250m)**: Hazard *Acid Pool*, Walking Shark & *Abyssal Jaws* (Boss)
  5. **Level 5 — Breached Abyssal Core (-2,000m)**: Hazard *Thermal Flame Vent*, Final Boss *Gurita Raksasa (Octa)* & **Ruang Epilog**
- **Sistem Armory, Ekonomi & Progresi**:
  - **6 Senjata Opus Ocean-Tech** (*Abyssal Nautilus Pistol*, *Abyssal Jellyfish Shock SMG*, *Abyssal Crustacean Flak Shotgun*, *Cyber-Marlin Rail Sniper*, *Abyssal Shark-Jaw Bazooka*, *Abyssal Angler Photon Laser*), masing-masing dengan scene `.tscn`, spritesheet animasi, peluru/VFX khusus, sistem amunisi/panas laser, dan dapat di-upgrade hingga Lv 5.
  - **18 Battle Gear Pasif** (*Abyssal Ammo Belt*, *Fast Reload*, *Abyssal Damage Core*, *Reinforced Dive Suit*, *Abyssal Flashlight*, *Abyssal Flippers*, *Swift Thruster*, *Sonar Pearl Collector*, *Bubble Shield*, *Anchor Boots*, *Hazmat Coating*, *Precision Lens*, *Harpoon Tips*, *Gyro Stabilizer*, *Vampiric Barnacle*, *Shockwave Fins*, *Adrenaline Ink*, *Scavenger Pack*) dengan maksimal **2 slot aktif** yang dapat diatur di *Profile & Inventory*.
  - **6 Core Diver Upgrades** (*Reinforced Exosuit / Max HP*, *Abyssal Ink Core / Attack Damage*, *Hydro Thrusters / Dash Cooldown*, *Streamlined Tentacles / Move Speed*, *High-Pressure Nozzle / Bullet Speed*, *Treasure Sonar / Pearl Greed*) hingga Lv 5.
  - Pemisahan peran **Battle Shop** (beli senjata, pack amunisi, & Battle Gear), **Upgrade Station** (upgrade senjata & Core Diver stats), serta **Profile & Inventory** (atur slot Primary/Secondary weapon & equip 2 Battle Gear).
- **3 Save Slots & 3 Tingkat Kesulitan**:
  - Mendukung 3 save slot terpisah dengan tingkat kesulitan (`NORMAL`, `HARD`, `NIGHTMARE`) yang dipilih dan dikunci permanen per slot, serta pengaturan audio/tampilan global.
- **Boss 2-Fase & Combat Modern**:
  - Staggered wave spawning, garis pemicu (*trigger line*) di awal stage, dash menembus musuh, indikator *Boss Phase 2 Immune* & *Damage Numbers*, pemulihan HP + bonus *Pearls* tiap *Stage Clear*, *low-HP vignette*, dan *Death Screen* dengan opsi Retry / Lobby.

---

## Kontrol

| Input | Fungsi |
| :--- | :--- |
| `W` `A` `S` `D` | Bergerak |
| `Mouse` | Membidik (360°) |
| `Klik Kiri` | Menembak (tahan klik untuk Charge pada senjata Laser) / Lanjut dialog & panel komik |
| `Space` | Dash (menembus musuh + invulnerable sesaat) / QTE / Lanjut dialog & komik |
| `Q` | Ganti senjata (Primary / Secondary) |
| `R` | Reload senjata (di Stage) |
| `E` | Interaksi (Finn, Shelly / Battle Shop, Lift Lab, Upgrade Station, Exit Portal, Item/Kapsul, Eksekusi) |
| `Tab` | Buka / tutup Profile & Inventory (khusus di Lobby) |
| `ESC` | Pause Menu / Kembali / Lewati Cutscene Prolog |
| `F1` | Toggle God Mode (debug/testing) |

---

## Cara Menjalankan

1. Install **Godot Engine 4.7** (Forward Plus / D3D12 di Windows).
2. Buka Godot Project Manager, klik **Import**, lalu pilih file `project.godot` di folder ini.
3. Tekan **F5** (Play) untuk menjalankan game dari scene utama (`res://ui/main_menu/main_menu.tscn`).

---

## Struktur Folder

```text
abyssal-survival-the-game/
├── assets/          # Ilustrasi panel komik, sprite & portrait NPC, props, dan SFX
├── autoload/        # Singleton global: GameState, LoreDatabase, LobbyProgressState, SaveManager, StageManager, SfxManager, BgmManager
├── bosses/          # Scene & script Boss tiap level (Lv 1–5) + Boss FX & HUD Helper
├── data/            # Resource FloorData (floor_1..5) & WeaponCatalog (senjata, amunisi, 18 Battle Gear)
├── enemies/         # BaseEnemy, variasi musuh, proyektil, & EnemySpawner
├── hub/             # Lobby (safe zone), NPC Finn & Shelly, Lift, & Upgrade Station
├── player/          # Controller Player (Opus), animasi, 6 senjata, & peluru/VFX
├── prologue/        # Cutscene Prolog komik, PrologueManager, Tutorial Map, QTE, & DialogueBox
├── stages/          # BaseStage, ExitPortal, 15 stage (floor_1..5), hazard, Flashback, & Ruang Epilog
├── ui/              # Main Menu, Save Slot, Comic Cutscene Viewer, HUD, Shop, Upgrade, Profile, Pause, Options, Victory, Death Screen, dll.
└── project.godot    # Konfigurasi proyek Godot
```

---

## Tim Pengembang — Tim "Sesuai Deskripsi"

- **Nizar Kurnia Alfaizi** (`0110223107`) — Project Manager / Game Designer
- **Muhammad Amir Al-Aqwa** (`0110223032`) — Programmer (Gameplay & Systems)
- **Muhammad Faisal Rosyid** (`0110223311`) — Artist 2D (Pixel Art & Environment)
- **Muhammad Syahril Rizky Fauzan** (`0110223110`) — Sound Designer (BGM & SFX)
- **Indri Rachma** (`0110223101`) — Game Writer / QA-Tester
