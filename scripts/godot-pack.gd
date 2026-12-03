# Packs the Godot theme into a Forma theme add-on: <out>/cyber/theme.pck and addon.json. Run
# with Godot from this repository's root (npm run godot:pack):
#   godot --headless --path scripts/godot-pack -s ../godot-pack.gd -- <out>
# The pack holds res://themes/cyber/: the theme (godot/) and Cyber's pictures and facts of each
# system (public/systems/<id>/: info.json, logo.webp, logo-small.webp, photo.webp, its best
# sellers' boxes; art.json).
extends SceneTree

const ROOT := "res://themes/cyber/"
const SYSTEM_FILES := ["info.json", "logo.webp", "logo-small.webp", "photo.webp"]


func _init() -> void:
	var repo := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else repo.path_join("dist-godot")
	var theme = JSON.parse_string(FileAccess.get_file_as_string(repo.path_join("godot/theme.json")))
	var folder := out.path_join("cyber")
	DirAccess.make_dir_recursive_absolute(folder)
	var packer := PCKPacker.new()
	packer.pck_start(folder.path_join("theme.pck"))
	var count := _add_tree(packer, repo.path_join("godot"), ROOT)
	packer.add_file(ROOT + "systems/art.json", repo.path_join("public/systems/art.json"))
	var systems := repo.path_join("public/systems")
	for id in DirAccess.get_directories_at(systems):
		for file: String in SYSTEM_FILES:
			var source := systems.path_join(id).path_join(file)
			if FileAccess.file_exists(source):
				packer.add_file(ROOT + "systems/%s/%s" % [id, file], source)
				count += 1
		var sellers := systems.path_join(id).path_join("bestsellers")
		if DirAccess.dir_exists_absolute(sellers):
			for file in DirAccess.get_files_at(sellers):
				if file.ends_with(".webp"):
					packer.add_file(ROOT + "systems/%s/bestsellers/%s" % [id, file], sellers.path_join(file))
					count += 1
	packer.flush()
	FileAccess.open(folder.path_join("addon.json"), FileAccess.WRITE).store_string(JSON.stringify({
		"id": "cyber", "name": theme.name, "version": theme.version, "author": theme.author,
		"description": theme.description, "category": "theme",
		"theme": { "pack": "theme.pck", "contract": 1 } }, "  "))
	print("packed %d files into %s" % [count + 1, folder])
	quit()


func _add_tree(packer: PCKPacker, dir: String, at: String) -> int:
	var count := 0
	for file in DirAccess.get_files_at(dir):
		packer.add_file(at + file, dir.path_join(file))
		count += 1
	for sub in DirAccess.get_directories_at(dir):
		count += _add_tree(packer, dir.path_join(sub), at + sub + "/")
	return count
