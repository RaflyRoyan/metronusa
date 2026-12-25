class_name Forecast extends RefCounted
## Rute warga untuk ditampilkan. Simulasi menghitung ulang rute bergiliran saat waktu berjalan,
## jadi beberapa langkah setelah sebuah perintah yang dipakai adalah perkiraan, tanpa mengubah
## permainan. Hanya dihitung saat ada yang menampilkannya.

## Langkah sampai semua kelompok pasti sudah mendapat giliran.
const _LANGKAH := 2 * Balance.REFRESH_SLOTS

var _sisa: int
var _hasil: Array[GameState.Group] = []


## Dipanggil setelah permainan berubah tanpa langkah simulasi.
func mark() -> void:
	_sisa = _LANGKAH
	_hasil = []


## Dipanggil setelah tiap langkah simulasi.
func step() -> void:
	_sisa = maxi(0, _sisa - 1)
	_hasil = []


func groups(s: GameState) -> Array[GameState.Group]:
	if _sisa == 0:
		return s.groups
	if _hasil.is_empty():
		_hasil = Demand.preview(s)
	return _hasil
