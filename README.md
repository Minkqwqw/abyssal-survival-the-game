# Abyssal Survival

**Abyssal Survival** adalah game 2D top-down roguelite / arena survival shooter bertema laut dalam yang dikembangkan menggunakan **Godot Engine 4.7** (GDScript) untuk proyek **Mata Kuliah Pemrograman Game** oleh **Tim "Sesuai Deskripsi"**.

---

## Fitur Utama

- **5 Level × 3 Stage (15 Stage)** dengan tema lingkungan, BGM, dan hazard unik di tiap kedalaman:
  1. **Level 1 — Sunken Bio-Lab (-200m)**: Crab & *Armored Crab Sovereign* (Boss)
  2. **Level 2 — Crimson Reef (-450m)**: Hazard *Whirlpool*, Jellyfish Blue/Red & *Duo Jellyfish Boss*
  3. **Level 3 — Amethyst Cavern (-800m)**: Hazard *Floor Darkness*, Anglerfish & *The Light Deceiver* (Boss)
  4. **Level 4 — Biohazard Dump (-1,250m)**: Hazard *Acid Pool*, Walking Shark & *Abyssal Jaws* (Boss)
  5. **Level 5 — Breached Abyssal Core (-2,000m)**: Hazard *Thermal Flame Vent* & arena puncak kedalaman hadal
- **Sistem Armory & Progresi**:
  - **6 Senjata Opus Ocean-Tech** (*Abyssal Nautilus Pistol*, *Abyssal Jellyfish Shock SMG*, *Abyssal Crustacean Flak Shotgun*, *Cyber-Marlin Rail Sniper*, *Abyssal Shark-Jaw Bazooka*, *Abyssal Angler Photon Laser*), masing-masing dengan scene `.tscn`, spritesheet animasi, peluru/VFX khusus, dan dapat di-upgrade hingga Lv 5.
  - **8 Battle Gear** pasif (*Abyssal Ammo Belt*, *Hydro Quick-Loader*, *Abyssal Damage Core*, *Reinforced Dive Suit*, *Abyssal Headlight*, *Abyssal Flippers*, *Cryo-Coolant Module*, *Sonar Pearl Collector*) hingga Lv 5.
  - **6 Core Diver Upgrades** (*Max HP*, *Dash Cooldown*, *Attack Damage*, *Move Speed*, *Bullet Speed*, *Pearl Greed*).
  - Pemisahan peran **Battle Shop** (beli senjata & gear), **Upgrade Station** (upgrade stats/senjata/gear), dan **Profile & Inventory** (atur slot Primary/Secondary & equip gear).
- **3 Save Slots & 3 Tingkat Kesulitan**:
  - Mendukung 3 save slot terpisah dengan tingkat kesulitan (`NORMAL`, `HARD`, `NIGHTMARE`) yang dipilih dan dikunci permanen per slot.
- **Boss 2-Fase & Combat Modern**:
  - Staggered wave spawning, garis pemicu (*trigger line*) di awal stage, dash menembus musuh, indikator *Boss Phase 2 Immune*, low-HP vignette, dan Death Screen dengan opsi Retry / Lobby.

---

## Kontrol

| Input | Fungsi |
| :--- | :--- |
| `W` `A` `S` `D` | Bergerak |
| `Mouse` | Membidik (360°) |
| `Klik Kiri` | Menembak (tahan klik untuk Charge pada senjata Laser) |
| `Space` | Dash (menembus musuh + invulnerable sesaat) |
| `Q` | Ganti senjata (Primary / Secondary) |
| `R` | Reload senjata (di Stage) |
| `E` | Interaksi (Lift Lab, Battle Shop, Upgrade Station, Exit Portal) |
| `Tab` | Buka / tutup Profile & Inventory (khusus di Lobby) |
| `ESC` | Pause Menu / Kembali |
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
├── autoload/        # Singleton global: GameState, SaveManager, StageManager
├── bosses/          # Scene & script boss tiap level + Boss HUD Helper
├── data/            # Resource FloorData (floor_1..5) & WeaponCatalog
├── enemies/         # BaseEnemy, variasi musuh, proyektil, & EnemySpawner
├── hub/             # Lobby (safe zone) & Upgrade Station
├── player/          # Controller Player, animasi, senjata, & peluru
├── stages/          # BaseStage, ExitPortal, 15 stage (floor_1..5), & hazard
├── ui/              # Main Menu, Save Slot, HUD, Shop, Upgrade, Profile, Death Screen, dll.
└── project.godot    # Konfigurasi proyek Godot
```

---

## Tim Pengembang — Tim "Sesuai Deskripsi"

- **Nizar Kurnia Alfaizi** (`0110223107`) — Project Manager / Game Designer
- **Muhammad Amir Al-Aqwa** (`0110223032`) — Programmer (Gameplay & Systems)
- **Muhammad Faisal Rosyid** (`0110223311`) — Artist 2D (Pixel Art & Environment)
- **Muhammad Syahril Rizky Fauzan** (`0110223110`) — Sound Designer (BGM & SFX)
- **Indri Rachma** (`0110223101`) — Game Writer / QA-Tester
