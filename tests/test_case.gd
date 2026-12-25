extends RefCounted
## Kelas dasar semua test. Penguji mengisi `tree` sebelum menjalankan test.

var tree: SceneTree
var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


## Untuk perintah `Lines` yang harus diterima. Tanpa ini, perintah yang ditolak lewat begitu saja
## dan test tidak lagi menguji apa-apa.
func ok(alasan: String) -> void:
	check(alasan == "", "perintah ditolak: " + alasan)
