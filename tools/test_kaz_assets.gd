extends SceneTree

const ASSETS := "res://assets/kaz-green/"
const DIRECTIONS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
const CARDINALS := ["south", "east", "north", "west"]

var _failed := false
var _checked_frames := 0
var _capture_dir := ""


func _initialize() -> void:
	auto_accept_quit = false
	root.close_requested.connect(func():
		push_error("Kaz regression interrupted before completion")
		quit(1)
	)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _frame(path: String, size: Vector2i) -> void:
	_check(ResourceLoader.exists(path), "Missing Kaz frame: " + path)
	if not ResourceLoader.exists(path):
		return
	var texture := load(path) as Texture2D
	_check(texture != null, "Invalid Kaz texture: " + path)
	if texture == null:
		return
	var image := texture.get_image()
	var bounds := image.get_used_rect()
	_check(image.get_size() == size, "Incorrect Kaz canvas: " + path)
	_check(bounds.has_area(), "Empty Kaz frame: " + path)
	_check(bounds.position.x > 0 and bounds.position.y > 0 and bounds.end.x < size.x and bounds.end.y < size.y, "Clipped Kaz frame: " + path)
	_checked_frames += 1


func _capture(name: String, dialogue: CanvasLayer) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var was_visible := dialogue.visible
	dialogue.visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_capture_dir.path_join(name + ".png"))
	dialogue.visible = was_visible
	_check(error == OK, "Could not capture Kaz home transition: " + name)


func _home_scene() -> bool:
	root.get_node("PartyData").call("gain", "elan", true)
	set_meta("interior_kind", "base")
	var scene: PackedScene = load("res://scenes/interior.tscn")
	var home = scene.instantiate()
	root.add_child(home)
	home.set_process_input(false)
	home.set_process_unhandled_input(false)
	await create_timer(0.75).timeout
	home._home_beat2()
	await create_timer(0.45).timeout
	await _capture("kaz-home-set-sword", home._talk)
	await create_timer(0.6).timeout
	_check(home._home_poses.has(home.player), "Sword placement pose was unexpectedly cleared")
	if not home._home_poses.has(home.player):
		home.queue_free()
		await process_frame
		return false
	var pose: AnimatedSprite2D = home._home_poses[home.player]["sprite"]
	_check(pose.frame == 7, "Home sword placement did not finish")
	home._talk_next.call()
	var swordless: Texture2D = home.player._sprite.sprite_frames.get_frame_texture(home.player.facing, 0)
	_check(swordless.resource_path.contains("/kaz-green/home-walk-"), "Actual home dialogue restored an armed or old model after placing the sword")
	await _capture("kaz-home-swordless", home._talk)
	home._home_beat3()
	home._talk_next.call()
	home._talk_next.call()
	await create_timer(0.45).timeout
	_check(home._home_poses.has(home.player), "Head pat pose was not started")
	if not home._home_poses.has(home.player):
		home.queue_free()
		await process_frame
		return false
	pose = home._home_poses[home.player]["sprite"]
	pose.stop()
	pose.frame = 4
	var pat: Texture2D = pose.sprite_frames.get_frame_texture("pose", pose.frame)
	_check(pat.resource_path.contains("/kaz-green/anim-home-pat-head-west/"), "Actual home dialogue uses the wrong head pat")
	var alina: AnimatedSprite2D
	for child in home._alina.get_children():
		if child is AnimatedSprite2D and child.visible:
			alina = child
	_check(alina != null, "Child sprite missing during head pat")
	if alina == null:
		home.queue_free()
		await process_frame
		return false
	var child_texture := alina.sprite_frames.get_frame_texture(alina.animation, alina.frame)
	var bounds := child_texture.get_image().get_used_rect()
	var crown := alina.to_global(Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y) - child_texture.get_size() * 0.5 + alina.offset)
	# Frame 4's downward-facing palm in the approved adult Kaz head-pat animation.
	var palm := pose.to_global(Vector2(32, 40) - pat.get_size() * 0.5 + pose.offset)
	_check(palm.distance_to(crown) <= 4.0, "Head pat misses crown by %.2f pixels (palm %s, crown %s)" % [palm.distance_to(crown), palm, crown])
	await _capture("kaz-home-pat-head", home._talk)
	home._home_clear_all_poses()
	_check(home.player._sprite.sprite_frames.get_frame_texture(home.player.facing, 0).resource_path.contains("/kaz-green/home-walk-"), "Actual home head pat restores the old model")
	home.queue_free()
	await process_frame
	return true


func _run() -> void:
	for direction in DIRECTIONS:
		_frame(ASSETS + direction + ".png", Vector2i(64, 64))
		for i in 8:
			_frame(ASSETS + "walk/walk-%s-%d.png" % [direction, i], Vector2i(112, 112))
			_frame(ASSETS + "home-walk-%s/%d.png" % [direction, i], Vector2i(112, 112))
	for action in ["cross-arms", "draw-sword", "set-sword", "home-pat-head"]:
		for direction in CARDINALS:
			for i in 8:
				_frame(ASSETS + "anim-%s-%s/%d.png" % [action, direction, i], Vector2i(112, 112))
	for i in 7:
		_frame(ASSETS + "anim-nod-north/%d.png" % i, Vector2i(112, 112))
	_check(_checked_frames == 271, "Incomplete Kaz replacement frame set")
	_check(ResourceLoader.exists(ASSETS + "home-sword.png"), "Missing matching home greatsword")
	var kaz: Dictionary = root.get_node("PartyData").call("char_of", "kaz")
	_check(kaz["art"] == ASSETS + "south.png", "Battle portrait still uses the old Kaz")

	var player = load("res://scripts/player.gd").new()
	player.frozen = true
	root.add_child(player)
	for direction in DIRECTIONS:
		player.face(direction)
		var texture: Texture2D = player._sprite.sprite_frames.get_frame_texture(direction, 0)
		_check(texture.resource_path == ASSETS + "walk/walk-%s-0.png" % direction, "Player walk uses the wrong Kaz")
		_check(player._sprite.sprite_frames.get_frame_count(direction) == 8, "Player walk lost frames")

	var interior = load("res://scripts/interior.gd").new()
	interior.player = player
	var armed: SpriteFrames = player._sprite.sprite_frames
	interior._set_home_kaz_swordless(true)
	var home: SpriteFrames = player._sprite.sprite_frames
	for direction in DIRECTIONS:
		var texture: Texture2D = home.get_frame_texture(direction, 0)
		_check(texture.resource_path == ASSETS + "home-walk-%s/0.png" % direction, "Swordless walk uses old assets")
	interior._home_pose(player, ASSETS + "anim-home-pat-head-west")
	var pat: AnimatedSprite2D = interior._home_poses[player]["sprite"]
	_check(pat.sprite_frames.get_frame_count("pose") == 8 and not player._sprite.visible, "Head pat overlaps the walking sprite")
	_check(pat.offset == Vector2(0, -26), "Head pat ground anchor changed")
	_check(pat.z_index == 6, "Head pat hand is drawn behind the child")
	interior._home_clear_pose(player)
	_check(player._sprite.visible and player._sprite.sprite_frames == home, "Head pat did not restore the swordless model")
	interior._set_home_kaz_swordless(false)
	_check(player._sprite.sprite_frames == armed, "Taking the sword did not restore the new armed model")
	interior.free()

	var city = load("res://scripts/city.gd").new()
	city.player = player
	city._alley_pose(player, ASSETS + "anim-draw-sword-north")
	var draw: AnimatedSprite2D = city._alley_poses[player]["sprite"]
	var drawn: Texture2D = draw.sprite_frames.get_frame_texture("pose", 7)
	_check(drawn.resource_path == ASSETS + "anim-draw-sword-north/7.png", "Alley sword draw still uses the old model")
	city._alley_clear_pose(player)
	_check(player._sprite.visible, "Sword draw left the player hidden")
	city.free()

	var duration: float = player.play_oneshot(ASSETS + "anim-nod-north", 8.0)
	_check(is_equal_approx(duration, 7.0 / 8.0), "Nod duration changed")
	await create_timer(duration + 0.1).timeout
	var restored: Texture2D = player._sprite.sprite_frames.get_frame_texture(player.facing, 0)
	_check(restored.resource_path.begins_with(ASSETS), "Nod restored the old walking model")
	player.queue_free()
	await process_frame
	_check(await _home_scene() == true, "Actual home dialogue transition test did not complete")
	if not _failed:
		print("PASS: 271 Kaz frames, portraits, armed/home transitions, story poses, nod restoration; deferred fishing unchanged")
	quit(1 if _failed else 0)
