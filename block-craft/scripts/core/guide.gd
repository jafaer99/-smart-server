class_name Guide
extends RefCounted
## The first minute of a new player: three prepared moves that show dragging,
## clearing a row and a column, and clearing two lines at once.

## Row texts of the board ("#" = filled), the piece, and where it must go.
const STEPS := [
	{"board": {5: "##...###"}, "piece": "line3_0", "color": 2, "at": Vector2i(2, 5)},
	{"board": {0: "...#....", 1: "...#....", 5: "...#....", 6: "...#....", 7: "...#...."}, "piece": "line3_1", "color": 0, "at": Vector2i(3, 2)},
	{"board": {3: "######..", 4: "######.."}, "piece": "square2_0", "color": 4, "at": Vector2i(6, 3)},
]
const SLOT := 1

var step: int = 0


func is_done() -> bool:
	return step >= STEPS.size()


func target() -> Vector2i:
	return STEPS[step]["at"]


## Puts the current step on the board and in the tray.
func prepare(state: GameState) -> void:
	state.board.clear()
	var rows: Dictionary = STEPS[step]["board"]
	for y: int in rows:
		for x in Board.SIZE:
			if rows[y][x] == "#":
				state.board.place(Piece.from_rows(["X"], (x + step) % 6), Vector2i(x, y))
	state.tray.assign([null, null, null])
	state.tray[SLOT] = PieceLibrary.create(STEPS[step]["piece"], STEPS[step]["color"])
	state.refresh_game_over()
