extends SceneTree
# After cavern_ground.py: godot --headless -s tools/blender/to_webp.gd   (big .png -> small .webp)
# DIR=bosses: textures/bosses instead (after boss_warden.py, boss_keeper.py)
func _initialize():
	var d := ProjectSettings.globalize_path("res://textures/%s/" % (OS.get_environment("DIR") if OS.has_environment("DIR") else "caverns"))
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".png") and f not in ["noises.png", "rot_crust.png"]:   # (lossy blocks would show as stripes in the noises)
			var im := Image.load_from_file(d + f)
			im.save_webp(d + f.get_basename() + ".webp", true, 0.93)
			DirAccess.remove_absolute(d + f)
			var o: String = OS.get_environment("SHOW")
			if o != "":
				im.convert(Image.FORMAT_RGBA8)
				for y in im.get_height():
					for x in im.get_width():
						var c := im.get_pixel(x, y); c.a = 1.0; im.set_pixel(x, y, c)
				im.resize(1024, 1024)
				im.save_png(o + f)
	quit()
