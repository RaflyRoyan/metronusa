class_name Autosave extends RefCounted
## Menggabungkan permintaan simpan supaya paling banyak satu simpanan per detik.

const _JEDA := 1.0

var path: String = SaveStore.DEFAULT_PATH

## Benar sejak penyimpanan gagal sampai ada yang benar-benar berhasil.
var failing: bool

var _perlu: bool
## Hari dan periode simpanan terakhir yang berhasil.
var _terakhir := Vector2i(-1, -1)
var _sejak: float = _JEDA


func request() -> void:
	_perlu = true


## Dipanggil tiap bingkai.
func tick(delta: float, s: GameState) -> void:
	_sejak += delta
	if _perlu and _sejak >= _JEDA:
		flush(s)


## Menyimpan hanya jika ada langkah atau perintah sejak simpanan terakhir, karena Android bisa
## mengirim dua pemberitahuan berturut-turut saat aplikasi ditinggalkan.
func flush_changes(s: GameState) -> void:
	if _perlu or _terakhir != Vector2i(s.day, s.period):
		flush(s)


## Menyimpan sekarang juga. Mengembalikan false jika gagal.
func flush(s: GameState) -> bool:
	_sejak = 0.0
	# Yang gagal dicoba lagi satu detik kemudian.
	failing = not SaveStore.save(s, path)
	_perlu = failing
	if not failing:
		_terakhir = Vector2i(s.day, s.period)
	return not failing
