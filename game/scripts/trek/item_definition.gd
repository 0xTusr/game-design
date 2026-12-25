class_name ItemDefinition
extends Resource
## Something to buy, carry and use. What it does is one of the EFFECTS the rules know (TrekBoard); a theme only gives it a name and a look.

enum Effect { MORE_DICE, PICK_NUMBER, TO_GOAL, SWAP, TRAP, KNOCK_BACK, STEAL_ITEM, TAKE_COINS, HALF_PRICE, HAZARD, SHIELD }

@export var title: String = ""
## May hold the board's own words, {coins} and so on (BoardThemeConfig.fill).
@export_multiline var help: String = ""
## The small picture on cards and beside the names (tools/icons/make.sh).
@export var icon: Texture2D
@export var effect: Effect = Effect.MORE_DICE
@export_range(0, 40) var price: int = 5
## Dice, steps back, coins ... whatever counts for this effect.
@export_range(0, 20) var power: int = 1
## Coins the other one drops with it.
@export_range(0, 20) var spill: int = 0
## Furthest away somebody can be to be hit, in steps. 0 = everywhere.
@export_range(0, 60) var reach: int = 0
## The model that stands for it (RoomKit), and how big.
@export var model: String = ""
@export var model_size: float = 0.5
@export var color: Color = Color.WHITE
## How often a shop has it and a purple tile gives it.
@export_range(0.0, 5.0, 0.1) var weight: float = 1.0


## Does it need somebody to use it on?
func needs_target() -> bool:
	return effect in [Effect.SWAP, Effect.KNOCK_BACK, Effect.STEAL_ITEM, Effect.TAKE_COINS, Effect.HAZARD]


## Works without a press.
func is_passive() -> bool:
	return effect == Effect.SHIELD or effect == Effect.HALF_PRICE
