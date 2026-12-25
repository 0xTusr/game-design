class_name AlienFit
extends Resource
## How things to wear sit on one kind of alien: one file per alien in assets/characters/fit/, to tune in Godot's Inspector.
## Look at the result: `res://scenes/dev/rig_show.tscn -- --quiet --looks --into=FOLDER` saves a picture per alien.

@export_group("Hat")
## Metres from the "hat" mark on top of the model: + is to its left, up, to the front.
@export var hat_position: Vector3 = Vector3.ZERO
## Degrees: nodding, turning, leaning.
@export var hat_rotation: Vector3 = Vector3.ZERO
@export_range(0.3, 1.6, 0.01) var hat_scale: float = 0.86
## A single hat that sits badly on this alien: its file name (AlienHat.FILES) and how much higher (+) or lower (-) it goes, in metres.
@export var hat_lift: Dictionary[String, float] = {}
## The same for its size: 1.1 is a tenth bigger.
@export var hat_size: Dictionary[String, float] = {}

@export_group("Glasses")
## Metres from the middle of each eye: + is outwards (on both sides), up, to the front.
@export var glasses_position: Vector3 = Vector3(0.0, 0.0, 0.12)
## Degrees: nodding, turning outwards, leaning outwards (the last two mirrored for the other eye).
@export var glasses_rotation: Vector3 = Vector3.ZERO
## Compared with the size of the eye.
@export_range(0.5, 2.0, 0.01) var glasses_scale: float = 1.0
## How high the bridge between the two sits, in metres from the middle of the eyes.
@export var bridge_height: float = 0.0
