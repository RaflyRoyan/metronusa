class_name Rules extends RefCounted
## Isi kartu Cara bermain. Dua kolom baris pendek supaya cepat dibaca di HP. Semua angkanya dari
## Balance.

const _LEBAR := 540.0
const _IKON := 40.0


static func content(s: GameState) -> Control:
	var kolom := HBoxContainer.new()
	kolom.add_theme_constant_override("separation", 40)
	var gawat: Texture2D = preload("res://ui/ikon/peringatan.svg")
	var tambah: Texture2D = preload("res://ui/ikon/tambah.svg")
	var kiri: VBoxContainer = _kolom(kolom)
	_bagian(kiri, "Menang")
	_baris(kiri, preload("res://ui/ikon/centang.svg"), UiTheme.UNTUNG,
			"Dalam %d tahun, %d%% warga naik angkutan umum (rata-rata %d hari)" % [
			TopBar.TAHUN_MAKS, roundi(Balance.WIN_SHARE * 100.0), Balance.HISTORY_DAYS])
	_baris(kiri, preload("res://ui/ikon/lapisan.svg"), UiTheme.TINTA, "Gabungkan bus dan kereta")
	_bagian(kiri, "Kalah")
	_baris(kiri, gawat, UiTheme.BAHAYA, "Kas minus %d hari berturut-turut" % Balance.BANKRUPT_DAYS)
	_baris(kiri, gawat, UiTheme.BAHAYA, "Laju jalan di bawah %d%% selama %d hari berturut-turut. Terakhir %d%%" % [
			roundi(Balance.JAM_SPEED * 100.0), Balance.JAM_DAYS, floori(s.avg_speed * 100.0)])
	_bagian(kiri, "Uang")
	_baris(kiri, tambah, UiTheme.TINTA, "Subsidi %s per bulan, belum termasuk di hasil harian" % Rupiah.short(Balance.MONTHLY_SUBSIDY))

	var kanan: VBoxContainer = _kolom(kolom)
	_bagian(kanan, "Trayek")
	var muat: Array[int] = Balance.VEHICLE_CAPACITY
	var moda: Array[String] = [
		"Angkot: murah, muat %d, ikut macet" % muat[GameState.Mode.ANGKOT],
		"Bus: muat %d, lambat, ikut macet" % muat[GameState.Mode.BUS],
		"Kereta: muat %d, cepat, bebas macet, tetapi mahal" % muat[GameState.Mode.KERETA],
		"Jalur khusus: bus bebas macet, ruang kendaraan lain berkurang. %s per petak" % Rupiah.short(Balance.BUS_LANE_PRICE),
	]
	for i: int in moda.size():
		_baris(kanan, UiTheme.MODA_IKON[i], UiTheme.TINTA, moda[i])
	_baris(kanan, tambah, UiTheme.TINTA, "Naikkan tarif sedikit demi sedikit. Terlalu mahal, orang naik motor")
	_baris(kanan, tambah, UiTheme.TINTA, "Paling banyak %d kendaraan per trayek" % Balance.MAX_FLEET)
	return kolom


static func _kolom(induk: HBoxContainer) -> VBoxContainer:
	var hasil := VBoxContainer.new()
	hasil.add_theme_constant_override("separation", 6)
	induk.add_child(hasil)
	return hasil


static func _bagian(kolom: VBoxContainer, judul: String) -> void:
	kolom.add_child(Kit.label(judul, UiTheme.TEKS, UiTheme.TINTA_REDUP, 800))


static func _baris(kolom: VBoxContainer, ikon: Texture2D, warna: Color, teks: String) -> void:
	var baris := HBoxContainer.new()
	kolom.add_child(baris)
	var gambar: TextureRect = Kit.picture(ikon, _IKON, warna)
	gambar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	baris.add_child(gambar)
	baris.add_child(Kit.paragraph(teks, _LEBAR - _IKON - UiTheme.SELA))
