class_name Forecast extends RefCounted
## Rute warga untuk ditampilkan. Simulasi baru menghitung ulang rute saat waktu berjalan, jadi
## setelah sebuah perintah yang dipakai adalah perkiraan, tanpa mengubah permainan.

var _usang: bool
var _hasil: Array[GameState.Group] = []


## Dipanggil setelah permainan berubah tanpa langkah simulasi.
func mark() -> void:
	_usang = true
	_hasil = []


## Dipanggil setelah simulasi melangkah.
func clear() -> void:
	_usang = false
	_hasil = []


func groups(s: GameState) -> Array[GameState.Group]:
	if not _usang:
		return s.groups
	if _hasil.is_empty():
		_hasil = Demand.preview(s)
	return _hasil
