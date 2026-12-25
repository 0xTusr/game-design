class_name EventDefinition
extends Resource
## What a "?" tile can do.

enum Effect { DARK, HAZARD, SWEEP, SWAP, MOVE_GOAL, EVERYBODY_GETS, SALE, COLLECT }

@export var title: String = ""
@export var line: String = ""
@export var effect: Effect = Effect.EVERYBODY_GETS
@export_range(0, 20) var power: int = 5
@export_range(0.0, 5.0, 0.1) var weight: float = 1.0
@export var color: Color = Color("ffc93c")
