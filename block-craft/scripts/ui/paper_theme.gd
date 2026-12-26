class_name PaperTheme
extends Resource
## One look for the whole game: colors and textures. The files are in
## data/themes. Real art can replace the textures without touching any code.

@export var id: String = ""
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
## Tape with 1 and with 2 clears left.
@export var tape_1: Texture2D
@export var tape_2: Texture2D
