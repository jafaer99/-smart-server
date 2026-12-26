class_name PaperTheme
extends Resource
## One look for the whole game: colors and textures. The files are in
## data/themes. Real art can replace the textures without touching any code.

@export var id: String = ""
## In Buttons. 0 = free, -1 = not for sale (a full month of daily stamps).
@export var price: int = 0
## How much the paper color of a Journey world replaces the theme's own.
@export_range(0.0, 1.0) var world_tint: float = 1.0
@export var background: Color
@export var board: Color
@export var grid: Color
## Text on the background, and text on cards (settings and similar).
@export var text: Color
@export var card: Color
@export var card_text: Color
## Six piece colors. Buttons use some of them too.
@export var pieces: PackedColorArray
@export var grain: Texture2D
@export var square: Texture2D
@export var shadow: Texture2D
@export var plane: Texture2D
@export var patterns: Texture2D
## Journey: the star is tinted, the obstacles keep their own colors.
@export var star: Texture2D
@export var pin: Texture2D
## Tape and box by clears left: index 0 = one clear left.
@export var tape: Array[Texture2D]
@export var boxes: Array[Texture2D]
@export var weight: Texture2D
@export var lock: Texture2D
@export var key: Texture2D
## In the order of Helpers.NAMES.
@export var helper_icons: Array[Texture2D]
