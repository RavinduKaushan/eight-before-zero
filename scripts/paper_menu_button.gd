extends TextureButton

@export var caption := ""

static var artwork_mask: BitMap


func _ready() -> void:
	$Label.text = caption
	if artwork_mask == null:
		artwork_mask = BitMap.new()
		artwork_mask.create_from_image_alpha(texture_normal.get_image(), 0.15)
	texture_click_mask = artwork_mask
	mouse_entered.connect(_on_mouse_entered)
	pressed.connect(_on_pressed)


func _on_mouse_entered() -> void:
	$HoverSound.play()


func _on_pressed() -> void:
	$ClickSound.play()
