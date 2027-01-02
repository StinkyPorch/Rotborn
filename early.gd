extends RefCounted
## The very first thing at a start of the game (2027-01-01): reads the files the cave is made of on other threads
## while the game's own code is still being read, which takes 2 to 3 seconds. Names no game classes, or it would
## have to wait for that code itself. warmup.gd takes the list over. Loaded by path from save_migrate.gd.

const DIRS := {"res://models/caverns/": ".glb", "res://models/altar/": ".glb", "res://models/tunnel/": ".glb",
	"res://shaders/": ".gdshader", "res://textures/caverns/": ".webp"}
static var asked := {}   # path -> true

static func begin() -> void:
	load("res://mesh_store.gd").begin()
	for dir: String in DIRS:
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(DIRS[dir]) and ResourceLoader.load_threaded_request(dir + file) == OK:
				asked[dir + file] = true
