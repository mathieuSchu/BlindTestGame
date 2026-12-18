extends Node2D
@onready var label :Label= $Label
@onready var image :TextureRect= $TextureRect
@onready var sound :AudioStreamPlayer= $Audio
var l_size
var w_size
const MIN_REMAINING_SECONDS := 20.0
var audio_start := 0.0

func set_text(new_text) ->void:
	label.text=new_text;
	update_size()
func set_image(path_image)->void:
	if ResourceLoader.exists(path_image):
		image.texture = load(path_image)
	elif path_image.ends_with(".svg"):
		# Permet aussi de jouer avant le premier import par l’éditeur.
		var source = Image.new()
		if source.load_svg_from_string(FileAccess.get_file_as_string(path_image)) == OK:
			image.texture = ImageTexture.create_from_image(source)
	if not image.texture:
		push_error("Illustration introuvable : " + path_image)
		return
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.show()
	update_size()

	
func set_image_v(v)->void:
	image.visible=v;

static func random_start(duration: float) -> float:
	return randf_range(0.0, maxf(0.0, duration - MIN_REMAINING_SECONDS))

func set_audio(path_audio: String, random_excerpt := false) -> void:
	if ResourceLoader.exists(path_audio):
		sound.stream = load(path_audio)
	elif path_audio.get_extension().to_lower() == "ogg":
		sound.stream = AudioStreamOggVorbis.load_from_file(path_audio)
	else:
		sound.stream = AudioStreamMP3.load_from_file(path_audio)
	if sound.stream == null:
		push_error("Piste audio introuvable : " + path_audio)
		return
	audio_start = random_start(sound.stream.get_length()) if random_excerpt else 0.0
	sound.play(audio_start)
	
func _ready() -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SignalInt.update_size.connect(update_size)
	w_size=Global.window_size
	
	
func _on_audio_finished() -> void:
	sound.play(audio_start)
func update_size()->void:
	w_size=Global.window_size
	l_size=Vector2(w_size.x * 0.78,w_size.y/5)
	if image.texture:
		l_size = w_size * Vector2(0.9, 0.15)
		image.position = w_size * Vector2(0.1, 0.23)
		image.size = w_size * Vector2(0.8, 0.35)
	var score=Global.window_size / Global.BASE_RESOLUTION
	label.add_theme_font_size_override("font_size", Global.BASE_FONT_SIZE*score.x)
	label.size=l_size
	l_size=label.size
	label.position=Vector2((w_size.x/2)-(l_size.x/2),w_size.y/15)
