extends Control
## A surface painted by a function: plate.paint = func(c): ...

var paint: Callable

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if paint.is_valid(): paint.call(self)
