extends RefCounted
## One set of timings and easings for every sheet and panel that moves, so
## they all feel alike: sheets pop open with a slight overshoot and fade
## away quickly; panels (the postcard view, folding a card) glide with an
## ease in and out. Presentation only.

## Sheets (the week's paper, the menu, help, settings).
const OPEN_SECONDS: float = 0.22
const CLOSE_SECONDS: float = 0.14
const OPEN_SCALE: Vector2 = Vector2(0.94, 0.94)
## A sheet that is already open and is given new content settles in place.
const SWAP_SECONDS: float = 0.16
const SWAP_SCALE: Vector2 = Vector2(0.98, 0.98)
## Panels sliding away and back, and cards folding up.
const SLIDE_SECONDS: float = 0.32
const SLIDE_TRANS: Tween.TransitionType = Tween.TRANS_CUBIC
const SLIDE_EASE: Tween.EaseType = Tween.EASE_IN_OUT


## Opens a sheet: the layer fades in while the card grows to full size.
static func open(tween: Tween, layer: CanvasItem, card: Control) -> void:
	layer.modulate.a = 0.0
	card.scale = OPEN_SCALE
	tween.set_parallel(true)
	tween.tween_property(layer, "modulate:a", 1.0, OPEN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", Vector2.ONE, OPEN_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Closes a sheet: the layer fades out, then hides.
static func close(tween: Tween, layer: CanvasItem) -> void:
	tween.tween_property(layer, "modulate:a", 0.0, CLOSE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: layer.visible = false)


## New content in a sheet that is already open: a small settle, not a jump.
static func swap(tween: Tween, card: Control) -> void:
	card.scale = SWAP_SCALE
	card.modulate.a = 0.6
	tween.set_parallel(true)
	tween.tween_property(card, "scale", Vector2.ONE, SWAP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate:a", 1.0, SWAP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## A panel property gliding to a value.
static func slide(tween: Tween, target: Object, property: NodePath, value: Variant) -> PropertyTweener:
	return tween.tween_property(target, property, value, SLIDE_SECONDS).set_trans(SLIDE_TRANS).set_ease(SLIDE_EASE)
