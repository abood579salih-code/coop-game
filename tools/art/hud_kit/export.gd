extends SceneTree

func _init():
    var count := 0
    for folder in ["keycaps","powers","pings","portraits"]:
        var root := "res://assets/ui/" + str(folder) + "/"
        for file in DirAccess.get_files_at(root):
            if not file.ends_with(".svg"):
                continue
            var icon := Image.new()
            if icon.load_svg_from_string(FileAccess.get_file_as_string(root + file)) != OK or icon.get_size() != Vector2i(128,128) or icon.get_used_rect().size.x < 8:
                push_error(file)
                quit(1)
                return
            if icon.save_png(root + file.get_basename() + ".png") != OK:
                quit(1)
                return
            count += 1
    print("Exported ", count)
    quit(0 if count == 66 else 1)

