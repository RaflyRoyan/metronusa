extends "res://tests/test_case.gd"


func test_layar_horizontal() -> void:
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "layar harus horizontal")


func test_layar_utama_bisa_dibuka() -> void:
	var main: Node = load("res://ui/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	check(main.is_inside_tree(), "layar utama harus terbuka")
	main.queue_free()
