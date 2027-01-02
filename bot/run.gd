extends SceneTree
## Runs the playthrough bot on levels and exits 1 if any fails. Use `.agents/playthrough`, which runs:
##   godot --headless --path . --fixed-fps 60 --script res://bot/run.gd -- [level.tscn ...]
## Without levels it plays every scene in levels/ that has a BotRoute.
## Autoloads don't exist yet when this compiles, so it names no game types and loads the bot at runtime.

const SAVE: String = "user://bot_progress.cfg"


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var paths: PackedStringArray = OS.get_cmdline_user_args()
	if paths.is_empty():
		for file: String in DirAccess.get_files_at("res://levels"):
			if file.get_extension() == "tscn":
				paths.append("levels/" + file)
	# Godot ignores XDG_DATA_HOME on macOS, so user:// is the player's real folder there. The bot
	# saves to its own file instead, and the player's save is never written.
	var progress: Node = root.get_node("Progress")
	progress.set("path", SAVE)
	var failed: int = 0
	var played: int = 0
	for path: String in paths:
		var scene: PackedScene = load("res://" + path.trim_prefix("res://"))
		if not scene:
			print("%s: FAIL, could not load it" % path)
			failed += 1
			continue
		var level: Node = scene.instantiate()
		if not level.has_node("BotRoute"):
			print("%s: skipped, it has no BotRoute" % path.get_file().get_basename())
			level.free()
			continue
		# Start each level with nothing but the abilities its route brings from other levels.
		progress.erase()
		for ability: String in level.get_node("BotRoute").get("abilities"):
			progress.unlock_ability(ability)
		root.add_child(level)
		current_scene = level
		var bot: Node = load("res://bot/playthrough_bot.gd").new(level)
		level.add_child(bot)
		var result: Array = await bot.finished
		print(result[1])
		played += 1
		if not result[0]:
			failed += 1
		# Let the last frame draw the result in a recording.
		for frame: int in 60:
			await process_frame
		level.queue_free()
		await process_frame
	DirAccess.remove_absolute(SAVE)
	print("%d of %d routed levels passed" % [played - failed, played])
	quit(1 if failed > 0 or played == 0 else 0)
