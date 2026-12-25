# Metronusa

Game strategi Android tentang mengatur angkot, bus, dan kereta. Dimainkan dengan layar horizontal, tanpa internet.

**Tujuan:** 60% warga naik angkutan umum, dirata-rata selama 30 hari, sebelum 10 tahun permainan berakhir.

## Cara bermain

1. Pilih **Angkot**, **Bus**, atau **Kereta** di kiri, lalu ketuk halte satu per satu di peta. Halte angkot dan bus harus di jalan.
2. Tekan **Buka trayek**. Trayek baru punya satu kendaraan.
3. Ketuk trayek untuk mengatur armada dan tarif, mengubah halte, atau menghapusnya.
4. Tekan **1x**, **2x**, atau **4x** untuk menjalankan waktu.

Geser peta dengan satu jari dan perbesar dengan dua jari. Ketuk sebuah zona untuk melihat alasan warganya memilih motor atau angkutan umum.

| Moda | Kelebihan | Kekurangan |
|---|---|---|
| Angkot | Murah, terbeli sejak hari pertama | Muatan kecil, ikut macet |
| Bus | Muatan sedang, tidak pernah macet di jalur khusus | Paling lambat, dan ikut macet tanpa jalur khusus |
| Kereta | Muatan besar, cepat, bebas macet | Rel dan perawatannya mahal |

Tips:

- Beri bus **Jalur** khusus di ruas yang berwarna pada lapisan kemacetan, mulai dari yang paling gelap. Jalur ini mempersempit jalan untuk kendaraan lain.
- Satu trayek paling banyak punya 10 kendaraan. Jika sudah 10 dan masih penuh, naikkan tarifnya atau buka trayek lain di dekatnya.
- Tarif awal terlalu rendah untuk membiayai jaringan yang tumbuh. Naikkan tarif sedikit demi sedikit dan lihat untungnya: terlalu mahal membuat warga kembali naik motor.
- Satu moda saja tidak cukup. Bangun jaringan bus dulu, lalu kereta di koridor teramai.
- Sopir angkot berdemo 3 hari jika trayek angkot dihapus, atau jika bus atau kereta baru melayani separuh haltenya.

Permainan berakhir kalah jika kas negatif 30 hari berturut-turut, laju jalan di bawah 15% kecepatan normal 30 hari berturut-turut, atau waktu 10 tahun habis.

## Menjalankan dari kode

Butuh Godot 4.8. Buka folder ini di Godot lalu tekan F5, atau:

```sh
godot --path .
```

## Tes

Dari Git Bash:

```sh
bash tests/run.sh                                  # semua, sekitar 2,5 menit
bash tests/run.sh test_lines.gd                    # satu berkas
bash tests/run.sh test_balance.gd:test_campuran_1  # satu tes
```

Jika Godot tidak ditemukan, isi `GODOT` dengan letak berkas programnya.

`tests/test_balance.gd` memainkan permainan utuh dengan pemain otomatis dari `tests/players.gd`. Jalankan setelah mengubah angka di `sim/balance.gd`.

## Membuat APK

Butuh templat ekspor Godot 4.8, Android SDK, dan JDK 17 yang sudah diatur di Editor Settings > Export > Android.

```sh
mkdir -p build
godot --headless --path . --export-debug "Android" build/Metronusa.apk
```

APK ini memakai kunci debug, jadi cukup untuk dicoba di HP sendiri tetapi tidak untuk Play Store. Untuk memasangnya:

```sh
adb install -r build/Metronusa.apk
```

## Susunan kode

- `sim/`: aturan permainan, tanpa tampilan. Semua angka keseimbangan ada di `sim/balance.gd`.
- `ui/`: peta, panel, dan sentuhan.
- `tests/`: tes dan pemain otomatis.
