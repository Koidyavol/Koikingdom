# Koi Kingdom

Koi Kingdom adalah game simulasi kehidupan dan kerajaan original untuk Android native, dibuat dengan Godot 4 dan GDScript. Arah desainnya adalah dunia otonom dengan empat kerajaan, penduduk yang memiliki jadwal dan kebutuhan sendiri, relasi lintas generasi, pemerintahan, ekonomi, petualangan, crafting, dan event.

## Fondasi yang tersedia

- Empat kerajaan data-driven: Asteria, Mizuhara, Verdantia, dan Drakemont.
- Waktu dunia disimpan sebagai total menit integer: 2 menit game per 1 detik nyata.
- Simulasi ekonomi harian awal: pangan, pajak, kas kerajaan, stabilitas, dan pertumbuhan populasi.
- Roster 12 warga contoh, tiga per kerajaan, dengan ID unik, nama, usia, pekerjaan, gender, ras, kepribadian, kebutuhan, dan koordinat peta.
- Jadwal otonom berbasis pekerjaan: petani, pedagang, penjaga, tabib, dan pelajar.
- Kebutuhan hunger, energy, dan social berubah mengikuti aktivitas warga.
- Peta isometrik prototipe dengan empat pemukiman, bangunan placeholder, dan aktor warga yang bergerak ke lokasi sesuai aktivitas.
- Ketuk/sentuh warga untuk melihat profil ringkas.
- Save JSON berversi dengan file sementara dan backup.
- Offline progress maksimal 2 jam waktu nyata (14.400 menit game / 10 hari game).

## Struktur

~~~text
project.godot
scenes/main.tscn
scripts/
  main.gd
  autoload/
    save_manager.gd
    simulation_clock.gd
    world_manager.gd
    citizen_manager.gd
  world/
    isometric_world.gd
    citizen_actor.gd
tests/
  smoke_test.gd
.github/workflows/
  validate-project.yml
~~~

## Keputusan teknis

1. **Simulasi dipisah dari visual.** WorldManager mengurus ekonomi kerajaan; CitizenManager mengurus identitas, kebutuhan, dan aktivitas; IsometricWorld hanya mengatur visual peta serta rute; CitizenActor hanya mengurus gerakan dan gambar satu warga.
2. **Koordinat NPC disimpan sebagai angka.** `map_x` dan `map_y` disimpan bersama data warga agar posisi terakhir dapat dipulihkan dari JSON.
3. **Navigasi warga memakai grid A*.** Pathfinder membangun graf kecil sekali saat dibuat, menghindari sel bangunan, mencegah diagonal memotong sudut, dan mengembalikan jalur kosong jika titik awal/tujuan di luar peta atau tidak ada rute. Aktor tidak boleh memakai gerakan lurus sebagai fallback ketika pencarian gagal.
4. **Visual placeholder dibuat dari bentuk 2D.** Tidak ada aset eksternal yang diperlukan untuk menguji skala peta dan alur gerak. Sprite final akan menggantikan bentuk ini.
5. **Batas offline dibatasi.** Maksimal dua jam nyata diproses saat game dibuka kembali. Catch-up warga mengikuti batas yang sama, yaitu 10 hari game.

## Menjalankan dan menguji

Dengan Godot 4.3 atau versi Godot 4 yang kompatibel:

~~~bash
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/smoke_test.gd
godot --path .
~~~

Smoke test memeriksa empat kerajaan, pergantian hari, konversi dan batas offline, 12 warga, ID unik, kingdom_id, koordinat peta, jadwal kerja pukul 09.00, catch-up warga, pemuatan skrip visual, jalur yang menghindari bangunan, serta penolakan tujuan di luar peta.

## Status

Tahap ini adalah vertical slice visual: peta dan aktor placeholder sudah disiapkan dalam kode, tetapi belum diuji di perangkat Android dan belum merupakan visual final. Belum ada APK yang dibangun. Tahap berikutnya adalah navigasi berbasis tile, collision/anti-tumpuk, lokasi rumah dan tempat kerja yang lebih rinci, serta UI profil NPC yang lebih lengkap.
