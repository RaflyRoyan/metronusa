class_name Autosave extends RefCounted
## Menggabungkan permintaan simpan supaya paling banyak satu simpanan per detik.

const _JEDA := 1.0

var path: String = SaveStore.DEFAULT_PATH

var _perlu: bool
var _sejak: float = _JEDA


func request() -> void:
	_perlu = true


## Dipanggil tiap bingkai. Mengembalikan false jika penyimpanan gagal.
func tick(delta: float, s: GameState) -> bool:
	_sejak += delta
	if not _perlu or _sejak < _JEDA:
		return true
	return flush(s)


## Menyimpan sekarang juga.
func flush(s: GameState) -> bool:
	_sejak = 0.0
	# Yang gagal dicoba lagi satu detik kemudian.
	_perlu = not SaveStore.save(s, path)
	return not _perlu
