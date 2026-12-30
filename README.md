# Ekspedisi Katai Merah

Game **Co-op Sci-Fi Search & Rescue / Ecological Horror** (1–4 pemain, First-Person) yang dibangun menggunakan **Godot Engine 4.7 (Forward+)** dan aset 3D low-poly prosedural dari **Blender**.

Pemain berperan sebagai Tim SAR luar angkasa di planet pengorbit **Bintang Katai Merah (*Red Dwarf*)** (*Sektor 01: Lembah Senja Flora Hitam*) untuk menyelamatkan astronot yang hilang kontak dan mengamankan *Black Box* sebelum badai *Stellar Flare* memuncak.

---

## Fitur Utama (Prototype / Demo)

- **Multiplayer Co-op & Solo:** Menggunakan arsitektur Host-Client Authoritative lewat `NetworkManager` (`ENetMultiplayerPeer` untuk LAN/Direct IP pada port default `7777`, serta `OfflineMultiplayerPeer` untuk Solo).
- **Siklus Dusk-to-Dark & Stellar Flare:** Perubahan pencahayaan, kabut, radiasi, dan agresivitas lingkungan seiring waktu misi.
- **Misi Pencarian & Evakuasi:** Pencarian penyintas, penyelamatan *Black Box*, serta *Dropship* sebagai titik pendaratan dan evakuasi.
- **Kendaraan & Perlengkapan Survival:** Rover (dengan sistem aki, bahan bakar, dan kerusakan), radar, minimap, senter, oksigen, warmer, medkit, antidote, flare gun, serta puzzle perbaikan BTS relay.
- **Ekosistem & Ancaman Alien:** Flora interaktif (flora fluoresen, spora getar, flora bomb) dan predator (*Drift Stalker* & *Sandworm*).
- **Cutscene Intro & Ending/Credits:** Sekuens pendaratan orbital dan adegan penutup.

---

## Teknologi

- **Game Engine:** Godot Engine 4.7 (Forward+, GDScript)
- **3D & Pipeline Aset:** Blender (`.blend` + script generator Python `blender/generate_*.py` → `.glb`)
- **Dokumen Desain:** Lihat [`DEMO_GDD.md`](DEMO_GDD.md)

---

## Struktur Direktori

```text
.
├── assets/
│   ├── audio/          # Placeholder audio (audio game saat ini banyak digenerate secara prosedural)
│   ├── models/         # Model 3D hasil export (.glb) dan tekstur terkait
│   ├── shaders/        # Shader custom Godot (.gdshader)
│   └── textures/       # Tekstur PBR / palet (.png)
├── blender/            # File sumber .blend dan script Python generator (generate_*.py)
├── scenes/             # Scene Godot (.tscn), termasuk main.tscn & world_sector_01.tscn
├── scripts/            # Script GDScript (.gd) untuk gameplay, AI, UI, kendaraan, & jaringan
├── export_presets.cfg  # Konfigurasi export Godot
├── project.godot       # Konfigurasi utama proyek Godot
└── DEMO_GDD.md         # Game Design Document versi Demo
```

---

## Cara Menjalankan

1. Install dan buka **Godot Engine 4.7** (versi yang mendukung fitur `4.7` / `Forward Plus`).
2. Pilih **Import** dan arahkan ke file `project.godot` di root direktori ini.
3. Tunggu Godot menyelesaikan proses import aset awal (folder `.godot/` akan dibuat otomatis secara lokal).
4. Tekan **F5** (atau tombol *Play*) untuk menjalankan scene utama (`res://scenes/main.tscn`).
5. Pilih **Solo** untuk bermain sendiri, atau gunakan **Host / Join** untuk co-op lokal/LAN (maksimal 4 pemain, default port `7777`).

### Catatan Script Blender (`blender/generate_*.py`)

Model `.glb` sudah tersedia langsung di `assets/models/` sehingga kamu **tidak perlu** menjalankan Blender untuk memainkan atau mengembangkan gamenya di Godot.

Jika ingin menjalankan ulang script generator di `blender/`, jalankan dari root direktori proyek:

```bash
blender --background --python blender/<nama_script>.py
```

---

## Kontrol Dasar

| Tombol | Aksi |
| --- | --- |
| `W` `A` `S` `D` | Bergerak |
| `Space` | Lompat |
| `Shift` | Lari (*Sprint*) |
| `C` / `Ctrl` | Jongkok (*Crouch*) |
| `F` | Nyalakan / Matikan Senter |
| `E` | Interaksi |
| `Q` | Ganti Item |
| `G` | Jatuhkan Item |
| `V` | Ganti Kamera |

---

## Lisensi

Copyright © 2026 — **All Rights Reserved**. Lihat [`LICENSE`](LICENSE) untuk detail lengkap. Repository ini dipublikasikan untuk keperluan portofolio dan referensi; kode maupun aset di dalamnya tidak diizinkan untuk disalin, dimodifikasi, atau didistribusikan ulang tanpa izin tertulis.
