class_name MoveResult
extends RefCounted
## What happened in one move. The screen uses it to play effects.

var lines: Lines
## Cleared cell (Vector2i) -> the color index it had.
var cleared: Dictionary = {}
## True when the move emptied the tray and 3 new pieces were dealt.
var dealt: bool = false
