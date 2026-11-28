extends TextureButton

@export var caption := ""

static var artwork_mask: BitMap


func _ready() -> void:
	$Label.text = caption
	if artwork_mask == null:
		artwork_mask = BitMap.new()
		artwork_mask.create_from_image_alpha(texture_normal.get_image(), 0.15)
	texture_click_mask = artwork_mask
