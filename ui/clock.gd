class_name Clock extends RefCounted
## Mengubah waktu nyata menjadi jumlah langkah simulasi.

const STEPS_PER_SECOND := 4.0
## Batas langkah sekali panggil, supaya permainan tidak melompat setelah tersendat.
const MAX_STEPS := 8

var _sisa: float


## Jumlah langkah yang harus dijalankan. Kecepatan 0 berarti jeda.
func advance(delta: float, speed: int) -> int:
	if speed <= 0:
		return 0
	_sisa += delta * speed * STEPS_PER_SECOND
	# Kelonggaran kecil supaya galat pecahan tidak menunda satu langkah.
	var langkah: int = floori(_sisa + 0.000001)
	if langkah > MAX_STEPS:
		_sisa = 0.0
		return MAX_STEPS
	_sisa -= langkah
	return langkah
