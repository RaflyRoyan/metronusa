extends "res://tests/test_case.gd"


## Menjalankan jam selama satu detik dengan 60 bingkai.
func _satu_detik(clock: Clock, speed: int) -> int:
	var total: int = 0
	for i: int in 60:
		total += clock.advance(1.0 / 60.0, speed)
	return total


func test_clock() -> void:
	check(Clock.new().advance(1.0, 1) == 4, "kecepatan 1 harus 4 langkah per detik")
	check(_satu_detik(Clock.new(), 0) == 0, "jeda tidak boleh melangkah")
	# Galat pecahan boleh menggeser satu langkah ke bingkai berikutnya.
	check(absi(_satu_detik(Clock.new(), 1) - 4) <= 1, "kecepatan 1 per bingkai")
	check(absi(_satu_detik(Clock.new(), 4) - 16) <= 1, "kecepatan 4 harus 16 langkah per detik")


func test_sisa_waktu_tidak_hilang() -> void:
	var clock := Clock.new()
	check(clock.advance(0.2, 1) == 0, "0,2 detik belum satu langkah")
	check(clock.advance(0.1, 1) == 1, "sisa waktu harus ikut dihitung")


func test_lompatan_waktu_dibatasi() -> void:
	var clock := Clock.new()
	check(clock.advance(3600.0, 4) == 8, "paling banyak 8 langkah")
	check(clock.advance(0.0, 4) == 0, "sisa lompatan harus dibuang")
