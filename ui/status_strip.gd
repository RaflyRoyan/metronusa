class_name StatusStrip extends HFlowContainer
## Kejadian yang sedang berlangsung dan hitungan mundur kekalahan. Selalu terlihat.

const _NAMA: Array[String] = ["Banjir", "Konser", "Mudik", "Demo angkot"]

var _isi: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 8)
	add_theme_constant_override("v_separation", 8)


func show_state(s: GameState) -> void:
	var baru: Array = []
	if s.negative_days > 0:
		baru.append(["Kas minus: kalah dalam %d hari" % maxi(0, Balance.BANKRUPT_DAYS - s.negative_days), null])
	if s.jam_days > 0:
		baru.append(["Macet total: kalah dalam %d hari" % maxi(0, Balance.JAM_DAYS - s.jam_days), null])
	for e: GameState.Event in s.events:
		if e.berlaku(s.day):
			baru.append(["%s %d hari" % [_NAMA[e.kind], e.end_day - s.day], e.kind])
	if baru == _isi:
		return
	var bertambah: bool = baru.size() > _isi.size()
	_isi = baru
	for anak: Node in get_children():
		remove_child(anak)
		anak.queue_free()
	for data: Array in baru:
		_kepingan(data[0], data[1])
	if bertambah:
		Kit.fade_in(self)


func _kepingan(teks: String, kind: Variant) -> void:
	var gawat: bool = kind == null
	var warna: Color = Color.WHITE if gawat else UiTheme.PERINGATAN
	var wadah := PanelContainer.new()
	wadah.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wadah.add_theme_stylebox_override("panel", UiTheme.box(
			UiTheme.BAHAYA if gawat else UiTheme.PERINGATAN_MUDA, 14, Color.TRANSPARENT, Vector2(12, 6)))
	var baris := HBoxContainer.new()
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_theme_constant_override("separation", 8)
	wadah.add_child(baris)
	var gambar: Texture2D = preload("res://ui/ikon/peringatan.svg") if gawat else UiTheme.KEJADIAN_IKON[kind]
	baris.add_child(Kit.picture(gambar, 30, warna))
	baris.add_child(Kit.label(teks, UiTheme.TEKS, warna, 700))
	add_child(wadah)


## Kalimat pemberitahuan saat sebuah kejadian dimulai.
static func announcement(s: GameState, e: GameState.Event) -> String:
	match e.kind:
		GameState.EventKind.BANJIR:
			return "Banjir: jalan di dekat sungai tutup %d hari" % Balance.FLOOD_DAYS
		GameState.EventKind.KONSER:
			return "Konser hari ini di %s" % UiTheme.ZONA_NAMA[s.zones[e.zone].kind].to_lower()
		GameState.EventKind.MUDIK:
			return "Mudik Lebaran: kantor sepi, pasar ramai"
	return "Sopir angkot berdemo %d hari" % Balance.DEMO_DAYS
