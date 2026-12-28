extends Node
## Plays the way a person does, for the self-check and for pictures: finds
## what is on screen by its words and sends real mouse and key events through
## the viewport, so that anything covered, hidden or off the screen cannot be
## pressed. Development aid.



## The screen, whatever the window's shape.
func visible_rect() -> Rect2:
	return get_viewport().get_visible_rect()


func frames(count: int = 2) -> void:
	for frame: int in count:
		await get_tree().process_frame


func seconds(length: float) -> void:
	await get_tree().create_timer(length).timeout


func click_at(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	get_viewport().push_input(move, true)
	await frames(1)
	for pressed: bool in [true, false]:
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.position = point
		press.global_position = point
		press.button_index = button
		press.pressed = pressed
		press.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		get_viewport().push_input(press, true)
		await frames(1)


func hover(point: Vector2) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	get_viewport().push_input(move, true)


## Presses the button that says these words (or begins with them). Returns
## whether there was one that could be pressed.
func press(words: String) -> bool:
	var button: Button = find(words)
	if button == null or button.disabled:
		return false
	await click_at(button.get_global_rect().get_center())
	return true


## The button on screen that says these words, or null.
func find(words: String) -> Button:
	var begins: Button = null
	for button: Button in _buttons(get_tree().root):
		if not visible_rect().has_point(button.get_global_rect().get_center()):
			continue
		var says: String = said_by(button)
		if says == words:
			return button
		if begins == null and says.begins_with(words):
			begins = button
	return begins


## What a button says: its own text, or the first words laid inside it.
static func said_by(button: Button) -> String:
	if button.text != "":
		return button.text
	for label: Node in button.find_children("*", "Label", true, false):
		return (label as Label).text
	return ""


## Buttons that can be seen, the topmost first.
func _buttons(root: Node) -> Array[Button]:
	var found: Array[Button] = []
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and (node as Button).get_global_rect().has_area():
			found.push_front(node as Button)
	return found


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)
	await frames(1)


## Presses a key down, or lets it go.
func hold(code: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = down
	get_viewport().push_input(event)


func picture(path: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
