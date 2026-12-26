class_name Session
extends RefCounted
## Which mode the game scene should open. Set it before changing scenes.

const CLASSIC := "classic"
const DAILY := "daily"
const JOURNEY := "journey"

static var mode: String = CLASSIC
## The Journey level to play.
static var level: int = 1
