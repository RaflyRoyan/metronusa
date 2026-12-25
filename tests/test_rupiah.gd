extends "res://tests/test_case.gd"


func test_lengkap() -> void:
	check(Rupiah.full(0) == "Rp 0", Rupiah.full(0))
	check(Rupiah.full(5000) == "Rp 5.000", Rupiah.full(5000))
	check(Rupiah.full(1_234_567) == "Rp 1.234.567", Rupiah.full(1_234_567))
	check(Rupiah.full(-300_000) == "-Rp 300.000", Rupiah.full(-300_000))


func test_ringkas() -> void:
	var harapan := {
		0: "Rp 0", 950: "Rp 950", 4500: "Rp 4,5 rb", 3_000_000: "Rp 3 jt",
		1_200_000_000: "Rp 1,2 M", 1_299_999_999: "Rp 1,2 M", 20_000_000_000: "Rp 20 M",
		155_500_000: "Rp 155 jt", 2_500_000_000_000: "Rp 2,5 T", -1_200_000_000: "-Rp 1,2 M",
	}
	for nilai: int in harapan:
		check(Rupiah.short(nilai) == harapan[nilai], "%d menjadi %s" % [nilai, Rupiah.short(nilai)])


func test_bertanda() -> void:
	check(Rupiah.signed(3_000_000) == "+Rp 3 jt", Rupiah.signed(3_000_000))
	check(Rupiah.signed(-3_000_000) == "-Rp 3 jt", Rupiah.signed(-3_000_000))
	check(Rupiah.signed(0) == "Rp 0", Rupiah.signed(0))
