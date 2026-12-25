# Metronusa: Rancangan Versi Pertama

Tanggal: 2026-12-25
Status: konsep disetujui di percakapan. Bagian bertanda **(usulan)** adalah keputusan perancang yang belum dibahas dan boleh diubah.
Perubahan: game dipindah ke HP Android dengan Godot dan layar horizontal, atas keputusan pengguna.

## Maksud

Game strategi tentang mengatur jaringan transportasi umum di kota bergaya Indonesia. Pengguna menginginkan game yang menantang, dekat dengan Cities: Skylines, dan berfokus pada transportasi umum. Pemain berperan sebagai pengatur jaringan, bukan sopir atau pemilik PO bus.

## Tujuan

- Pemain menarik trayek di peta, menaruh halte, lalu mengatur armada dan tarif.
- Setiap keputusan punya akibat yang terlihat pada warga, kemacetan, dan kas.
- Kekalahan terasa adil karena penyebabnya bisa dilihat pemain.

## Di luar cakupan

- Mode menyetir, 3D, dan multiplayer.
- Membangun kota: kota tumbuh sendiri.
- Persaingan bisnis antaroperator.

## Yang harus dihindari

- Satu strategi yang selalu menang, misalnya hanya membangun kereta.
- Warga yang memilih rute tanpa alasan yang bisa dipahami pemain.

## Pendekatan

1. **Pengatur jaringan, peta 2D tampak atas (dipilih pengguna).** Tantangannya strategi dan paling dekat dengan Cities: Skylines. Kekurangannya, aksi langsung lebih sedikit.
2. **Sopir.** Lebih seru secara langsung, tetapi butuh 3D dan fisika kendaraan.
3. **Pemilik PO bus.** Tantangannya bisnis, sehingga jaringan kota bukan lagi fokus utama.

Untuk teknologi:

1. **Godot 4.8 (dipilih pengguna).** Dibuat untuk game, dan jalur APK sudah terbukti di game sebelumnya.
2. **TypeScript + Capacitor.** Berjalan di WebView dan lebih berat di HP murah.
3. **Flutter.** Kurang cocok untuk peta dan animasi game.

## Aturan permainan

### Kota
- Peta berupa petak dengan jalan, permukiman, perkantoran, pasar, dan sekolah.
- Kota tumbuh sendiri seiring waktu.
- **(usulan)** Versi pertama memakai satu peta tetap berukuran 32x32 petak supaya terbaca di HP dan keseimbangan mudah diuji.

### Trayek dan moda
- Pemain menarik garis, menaruh halte, serta mengatur jumlah armada dan tarif per trayek.
- Angkot: murah, lincah, muatan kecil, ikut terjebak macet.
- Bus: muatan sedang, ikut terjebak macet kecuali di jalur khusus.
- Kereta: mahal, muatan besar, memakai rel sendiri, bebas macet.
- Jalur khusus mempercepat bus, tetapi mengurangi kapasitas jalan untuk kendaraan lain.

### Warga
- Setiap warga punya rumah dan tujuan.
- Warga membandingkan angkutan umum (termasuk transit) dengan motor pribadi berdasarkan waktu dan biaya.
- **(usulan)** Biaya perjalanan = waktu jalan kaki + waktu tunggu + waktu tempuh + penalti transit + tarif yang dikonversi ke waktu.
- **(usulan)** Warga disimulasikan per kelompok asal-tujuan, bukan satu per satu, supaya kota besar tetap lancar.
- **(usulan)** Mengetuk zona menampilkan alasan pilihan rutenya.

### Kemacetan
- Motor pribadi, angkot, dan bus memakai kapasitas jalan. Makin penuh, makin lambat.
- Layanan yang buruk menambah motor, yang memperlambat bus dan angkot.
- Ada jam sibuk pagi dan sore.

### Kejadian
- Banjir menutup jalan.
- Konser memicu lonjakan penumpang.
- Mudik Lebaran mengubah pola perjalanan.
- Sopir angkot berdemo jika trayeknya tergusur.

### Menang dan kalah
- Menang: 60% warga naik angkutan umum dalam 10 tahun permainan.
- Kalah: kas habis atau kota macet total.
- **(usulan)** Macet total berarti kecepatan rata-rata jalan di bawah 15% kecepatan normal selama 30 hari permainan berturut-turut.
- **(usulan)** Jika 10 tahun berakhir tanpa mencapai 60%, pemain kalah.
- **(usulan)** Kas habis berarti saldo negatif selama 30 hari permainan berturut-turut, supaya pemain sempat memperbaiki keadaan.

## Layar

Layar HP horizontal, dimainkan dengan dua jempol.

```
+--------------------------------------------------------------+
| Rp 1,2 M   12 Mar Th 2   Angkutan umum 34% / 60%   || 1x 2x 4x |
+------+------------------------------------------+------------+
|Angkot|                                          | Bus 3      |
| Bus  |                                          | Armada - 6 +|
|Kereta|                 PETA                     | Tarif  - 5rb +|
|Jalur |                                          | 4.210 orang|
|Lapis |                                          | +Rp 3 jt   |
+------+------------------------------------------+------------+
```

- Bilah atas: kas, tanggal, persentase pengguna angkutan umum, jeda, dan kecepatan.
- Alat di kiri, panel trayek di kanan. Panel kanan hanya muncul saat ada yang dipilih.
- Geser peta dengan satu jari, zoom dengan dua jari.
- Membuat trayek: pilih moda, ketuk halte satu per satu, lalu tekan **Buka trayek**. Tersedia **Urungkan** dan **Batal**.
- **(usulan)** Ketukan menempel ke petak sah terdekat dalam jarak 2 petak.
- **(usulan)** Tombol berukuran minimal 48 dp dan tidak tertutup poni kamera.
- Lapisan peta: kemacetan, permintaan perjalanan, dan kepadatan halte.

## Teknis

- Godot 4.8, GDScript, renderer GL Compatibility. Android dulu, tanpa internet. iPhone di luar cakupan.
- **(usulan)** Logika simulasi terpisah dari tampilan, sehingga bisa diuji tanpa layar.
- **(usulan)** Simulasi memakai langkah waktu tetap dan pengacak dengan seed, sehingga hasilnya bisa diulang.
- Permainan tersimpan otomatis dan berhenti sementara saat aplikasi ditinggalkan.

## Diserahkan kepada pembuat

- Angka keseimbangan: harga, kapasitas, kecepatan, dan laju pertumbuhan kota.
- Gaya gambar, warna, suara, dan animasi.
- Struktur file dan kode.

## Kriteria selesai

- Satu permainan bisa dimainkan dari awal sampai menang atau kalah.
- Ketiga moda, transit, jalur khusus, dan keempat kejadian berfungsi.
- Kota tanpa angkutan umum makin macet, dan jaringan yang baik menurunkan jumlah motor.
- Permainan yang disimpan bisa dilanjutkan.
- APK terpasang dan bisa dimainkan di HP Android dengan layar horizontal.
