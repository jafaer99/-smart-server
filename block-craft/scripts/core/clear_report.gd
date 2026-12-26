class_name ClearReport
extends RefCounted
## What Board.clear_lines() did.

## Colored cells that were emptied: cell -> color index.
var removed: Dictionary = {}
## Obstacles that are gone: cell -> Board.Kind.
var destroyed: Dictionary = {}
## Obstacles that were hit but are still there.
var damaged: Array[Vector2i] = []
## Cells where a star was collected.
var stars: Array[Vector2i] = []
var keys: Array[Vector2i] = []
## Locks that the last key opened.
var unlocked: Array[Vector2i] = []
