extends SceneTree
func _initialize():
	call_deferred("check")
func check():
	var a = preload("res://game/audio.gd").new()
	a.pref = {"o":{"ambience":65,"music":70,"ui":80,"sounds":85}}
	root.add_child(a)
	a.score(true)
	for cue in a.EFFECTS:
		a.play(cue)
		a.play_at(cue,Vector3.ZERO)
		var clip = a._clip(cue)
		assert(clip.get_length() > .05 and not clip.stereo)
	for region in a.BEDS:
		a.ambient(region)
		await process_frame
		a._process(.95)
		var bed = a._beds[a._active].stream
		assert(bed.stereo and bed.loop_end>0 and bed.get_length()>13)
	a.score(false)
	assert(a._current.is_empty())
	print("Verified ",a.EFFECTS.size()," cues, ",a.BEDS.size()," stereo beds")
	a.queue_free()
	await create_timer(0.3).timeout
	quit()
