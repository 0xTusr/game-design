class_name ProgressRules
extends Resource
## How fast levels go up. The numbers in use: res://scripts/progress_rules.tres. A level is only a number and a funny title:
## it never makes anybody stronger, and there is nothing to grind for.

@export_group("Points for playing")
## For every minigame you finish, whatever your place.
@export var for_a_game: int = 10
## On top of that: first, second, third ...
@export var for_a_place: Array[int] = [12, 8, 6, 4, 3, 2, 1, 0]
## A board game: for each round of it, and for winning it.
@export var for_a_round: int = 4
@export var for_a_board_win: int = 50

@export_group("Points for a level")
## From level 1 to 2, how much more every next one takes, and the most it ever takes.
@export var first_level: int = 40
@export var more_each: int = 10
@export var at_most: int = 150

@export_group("Titles")
## A new title every so many levels.
@export var levels_a_title: int = 3
@export var titles: PackedStringArray = ["Crumb", "Sock Explorer", "Pillow Pilot", "Desk Climber", "Shelf Captain", "Lamp Keeper", "Bedroom Hero", "Star Invader"]
