class_name Rupiah extends RefCounted
## Satu-satunya pengubah jumlah uang menjadi teks.

const _SATUAN: Array[Array] = [
	[1_000_000_000_000, "T"], [1_000_000_000, "M"], [1_000_000, "jt"], [1_000, "rb"],
]


## Lengkap dengan titik ribuan, misalnya "Rp 5.000".
static func full(n: int) -> String:
	var angka: String = str(absi(n))
	var teks: String = ""
	while angka.length() > 3:
		teks = "." + angka.right(3) + teks
		angka = angka.left(-3)
	return ("-" if n < 0 else "") + "Rp " + angka + teks


## Ringkas dengan satu angka desimal, misalnya "Rp 1,2 M". Selalu dibulatkan ke arah nol supaya
## uang tidak terlihat lebih banyak dari yang ada.
static func short(n: int) -> String:
	var nilai: int = absi(n)
	var tanda: String = "-" if n < 0 else ""
	for satuan: Array in _SATUAN:
		var besar: int = satuan[0]
		if nilai < besar:
			continue
		@warning_ignore("integer_division")
		var persepuluh: int = nilai * 10 / besar if nilai < 100_000_000_000_000_000 \
				else nilai / besar * 10
		@warning_ignore("integer_division")
		var utuh: int = persepuluh / 10
		var desimal: String = "" if utuh >= 100 or persepuluh % 10 == 0 else ",%d" % (persepuluh % 10)
		return "%sRp %d%s %s" % [tanda, utuh, desimal, satuan[1]]
	return "%sRp %d" % [tanda, nilai]


## Ringkas dengan tanda tambah untuk untung, misalnya "+Rp 3 jt".
static func signed(n: int) -> String:
	return ("+" if n > 0 else "") + short(n)
