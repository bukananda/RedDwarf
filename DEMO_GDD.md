# DEMO GDD — Ekspedisi Katai Merah (Working Title)

Dokumen acuan untuk membangun **Versi Demo Playable (Target 8 Minggu / ~150 Jam)** menggunakan **Godot 4.7 (GDScript)** dan **Blender 5.2 (Low-Poly)** untuk rilis awal di **itch.io**.

---

## 1. Konsep Inti
- **Genre:** Co-op Sci-Fi Ecological Horror / Search & Rescue (1–4 Pemain, First-Person).
- **Premis:** Kalian adalah Tim SAR luar angkasa yang mendarat di sebuah planet pengorbit **Bintang Katai Merah (*Red Dwarf*)** untuk menyelamatkan kru ekspedisi ilmiah yang hilang kontak sebelum **badai *Stellar Flare*** menghantam dan memaksa *Dropship* lepas landas.
- **Pembeda Utama:**
  - Bukan memungut rongsokan demi kuota korporasi, melainkan **menyelamatkan manusia hidup** (butuh penanganan oksigen & gerak lambat saat mengangkut) serta mengambil *Black Box* riset.
  - Horor dibangun dari **atmosfer senja abadi** (*twilight* merah-ungu gelap) dan **ekosistem asing** di alam terbuka.

---

## 2. Ruang Lingkup Versi Demo (1 Sektor)

### Sektor 01: *Lembah Senja Flora Hitam* (~250 × 250 m)
- **Atmosfer Visual:**
  - Bola **Bintang Katai Merah** raksasa menggantung rendah di cakrawala.
  - Cahaya redup kemerahan/oranye tua + kabut tipis (*volumetric/depth fog*).
  - Kontras utama: senter putih-hangat pemain, lampu hazard oranye *Dropship*, dan pendar *biofluoresen* cyan/amber.
- **4 Landmark Utama:**
  1. **Zona Pendaratan *Dropship*** (titik aman awal & titik evakuasi).
  2. **Hutan Flora Hitam** (pohon/tumbuhan kipas gelap miring ke arah bintang).
  3. **Cekungan Gelap / Kawah** (area berisiko tinggi dengan jalur sempit).
  4. **Pos Riset Terbengkalai** (lokasi *Black Box* & catatan log kru).

### Core Gameplay Loop (10–12 Menit per Misi)
1. **Persiapan singkat** di sekitar *Dropship* (cek *SOS Tracker*).
2. **Penjelajahan & Pelacakan:** Ikuti sinyal *bip* dari *SOS Tracker*, hindari bahaya ekosistem, dan gunakan **Ping** untuk berkomunikasi cepat (atau Discord voice call selama masa Demo awal).
3. **Evakuasi Target:**
   - **2 Astronot Pingsan** (posisi diacak tiap sesi): memiliki bar oksigen yang perlahan berkurang; menggendongnya membuat pemain berjalan lebih lambat & tidak bisa sprint.
   - **1 *Black Box*** di Pos Riset: ringan dibawa, berisi log singkat tentang perilaku predator.
4. **Tekanan Waktu — Siklus *Dusk-to-Dark* & *Stellar Flare*:**
   - **Fase 1 — Sore Senja Terang (0–4 menit):** Cahaya bintang katai merah masih cukup terang dan hangat (siluet tebing & flora terbaca jelas, senter belum wajib). Ideal untuk bergerak cepat ke landmark jauh.
   - **Fase 2 — Senja Memudar & Badai Magnetik (4–8 menit):** Cahaya bintang meredup drastis ke ungu-gelap, kabut menebal, aurora muncul, senter & tracker sesekali berkedip, peringatan evakuasi berbunyi.
   - **Fase 3 — Gelap Kritis & *Superflare* (8–11 menit):** Lingkungan gelap pekat kecuali pendar *biofluoresen*, senter, lampu *Dropship*, dan kilatan merah *flare*; predator lebih agresif, hitung mundur *auto-launch* berjalan.
5. **Lepas Landas & Evaluasi:** Pemain bisa menekan tombol lepas landas lebih awal atau bertahan hingga detik akhir. Layar akhir menampilkan jumlah penyintas, *Black Box*, dan kru yang selamat.

---

## 3. Ekosistem Alien Versi Demo (Low-Poly)

### 3 Jenis Flora
1. **Flora Kipas Hitam *(Lingkungan)*:** Tumbuhan tinggi hitam/marun gelap yang seluruh daunnya miring menghadap bintang katai. Dibuat beberapa variasi skala/rotasi lewat Blender.
2. **Flora Fluoresen *(Indikator Alam)*:** Redup saat tenang, lalu berpendar terang (cyan/biru pucat) ketika radiasi *Stellar Flare* meningkat.
3. **Flora Spora Getar *(Bahaya Lingkungan)*:** Bergetar dan meletus dengan suara keras jika pemain berlari (*sprint*) terlalu dekat—memancing predator ke lokasi tersebut.

### 1 Predator Utama
- **Pengintai Melayang (*Drift Stalker*):** Makhluk alien tanpa mata yang melayang rendah dengan tentakel/segmen prosedural (dianimasikan lewat kode Godot tanpa rigging kaki rumit).
- **Perilaku Adil:**
  - *Patrol* antar titik landmark.
  - *Investigate* jika mendengar suara langkah *sprint*, letusan *Flora Spora*, atau melihat sorotan senter dari jarak dekat.
  - *Hunt* jika target terdeteksi; pemain dapat lolos dengan **mematikan senter (`F`) + jongkok (`Ctrl`/`C`) diam di balik batu**.

---

## 4. Arsitektur Teknis & Multiplayer (Godot 4 → itch.io)

- **Engine:** Godot 4.7.2 (GDScript, Renderer Forward+).
- **Pola Jaringan:** Host-Client Authoritative lewat `NetworkManager` (`res://scripts/network_manager.gd`).
  - **Minggu 1–6 (Development):** `ENetMultiplayerPeer` (tes lokal `127.0.0.1` + opsi *Solo Play*).
  - **Minggu 7–8 (Rilis itch.io):** Integrasi **Room Code Online** (via Epic Online Services / Relay) di dalam `NetworkManager` tanpa mengubah kode gameplay, tetap mempertahankan *Direct IP* sebagai cadangan.
- **Target Export:** Downloadable PC Build untuk **Windows (`.exe`)** dan **Linux (`.x86_64`)** di itch.io.

---

## 5. Workflow Aset Low-Poly Unik (Blender → Godot)

1. Gunakan skala konsisten: **1 meter di Blender = 1 unit di Godot**.
2. Gunakan **Color Palette Texture** (1 gambar palet kecil, misalnya 64×64 px) agar semua flora, batu, dan bangunan memiliki harmoni warna khas planet katai merah.
3. Variasi bentuk flora & batu dibuat cepat dengan Python script / Geometry Nodes di Blender, lalu diekspor sebagai **`.glb`**.
4. Identitas visual utama disatukan oleh **lighting, fog, dan shader Godot**, bukan tekstur detail tinggi.

---

## 6. Fitur yang Sengaja Ditunda ke Pasca-Demo
- *Proximity Voice Chat* in-game (gunakan ping + Discord dulu saat Demo).
- Tandu *hover-sled* 2 pemain, penyintas *Panik*, & penyintas *Terjebak*.
- *Bio-Scanner*, dekontaminasi parasit, dan *SOS Mimic*.
- Sistem upgrade/toko peralatan & Sektor 02–03.
