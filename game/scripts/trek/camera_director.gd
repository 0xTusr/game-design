class_name CameraDirector
extends Node
## Moves the camera of a big board: close to whoever's turn it is, wide at a fork, on the goal when it moves, over everything at the
## start of a round. It only looks at the state, so every machine makes its own smooth way there.

## From the floor to the camera, one metre long: steep enough to read the tiles behind each other.
const BACK := Vector3(0.0, 0.79, 0.613)

@export var close: float = 11.5
@export var normal: float = 15.0
@export var at_fork: float = 19.0
@export var at_shop: float = 10.5
@export var everything: float = 43.0
## How quickly it follows. Higher = tighter.
@export var follow: float = 3.6

var game: TrekBoard
var _look: Vector3
var _far: float = 43.0
var _look_glide := Glide.new()
var _far_glide := Spring.new(43.0)
var _goal_seen: PackedInt32Array = []
var _goal_left: float = 0.0
var _goal_at: Vector3


func _ready() -> void:
	_look = game.overview()
	_look_glide.jump(_look)


func _process(delta: float) -> void:
	var look: Vector3 = game.overview()
	var far: float = everything
	var T := TurnManager.State
	if game.phase == Minigame.Phase.PLAYING:
		if game.goals != _goal_seen:
			for spot: int in game.goals:
				if spot >= 0 and not _goal_seen.has(spot):
					_goal_left = 1.7
					_goal_at = game.data.tiles[spot].at
			_goal_seen = game.goals.duplicate()
		var alien: Alien = game.alien_of(game.turns.whose())
		match game.turns.state:
			T.WALK, T.LAND, T.DONE, T.BUY:
				far = normal
			T.READY, T.SPIN, T.DRAW:
				far = close
			T.BATTLE:
				far = close
				if game.battle.size() == 4:
					alien = null
					look = game.data.tiles[game.tile_of[game.battle[0]]].at + Vector3(0.0, 1.1, 0.0)
			T.SHOP:  # the stall and its customer
				far = at_shop
				var shop: ShopDefinition = game.data.shop_on(game.tile_of.get(game.turns.whose(), -1) as int)
				if shop != null:
					alien = null
					look = game.data.tiles[shop.tile].at + shop.offset * 0.62 + Vector3(0.0, 0.55, 0.0)
			T.FORK:
				far = at_fork
			T.CHOOSE:
				far = at_fork
				if game.menu == TurnManager.Menu.TARGET and game.cursor < game.choices.size():
					alien = _named(game.choices[game.cursor][0] as String, alien)
			T.USED:  # whoever it is used on
				far = normal
				if game.act_seats.size() > 1:
					alien = game.alien_of(game.act_seats[1])
			T.DUEL:
				far = normal
			T.AWARDS:  # to whoever gets the trophy
				alien = game.alien_of(game.act_seats[0]) if not game.act_seats.is_empty() else null
				far = normal if alien != null else everything
			T.EVENT, T.ROUND, T.NEXT, T.SALE:
				alien = null
			T.LAUNCH:
				alien = game.alien_of(game.launched)
				far = 12.5
		if alien != null:
			look = alien.picture_position() + Vector3(0.0, 0.7, 0.0)
		# The new place of the light, while the last words of the sale are still up.
		_goal_left -= delta
		if _goal_left > 0.0 and game.turns.state in [T.ROUND, T.BUY, T.EVENT] and not (game.turns.state == T.BUY and game.turns.left > game.buy_seconds * 0.55 / game.turns.pace):
			look = _goal_at
			far = normal
	elif game.phase == Minigame.Phase.FINISHED:
		var winner: Alien = game.alien_of(game.launched)
		if winner != null:
			look = winner.picture_position() + Vector3(0.0, -0.6, 0.0)
			far = 12.5
	if _wants_map():
		look = game.overview()
		far = everything
	var halflife: float = 0.69 / maxf(follow, 0.1)
	_look = _look_glide.to(look, halflife, delta)
	_far = _far_glide.smooth(far, halflife * 1.25, delta)
	game._camera_home = _look + BACK * _far
	game._camera.global_position = game._camera_home
	game._camera.look_at(_look, Vector3.UP)
	game._camera_home = game._camera.global_position
	Look.focus_at(_far)


## Hold the block button: the whole map, only on your own screen.
func _wants_map() -> bool:
	var mine: Alien = game.my_alien()
	return (mine != null and game.phase == Minigame.Phase.PLAYING and not Session.demo and not PlayerInput.is_typing() and not get_tree().paused
			and Input.is_action_pressed(PlayerInput.action_name(mine.input_player, "block")))


func _named(words: String, otherwise: Alien) -> Alien:
	for seat: int in game.here():
		if Session.seat_name(seat, true) == words:
			return game.alien_of(seat)
	return otherwise
