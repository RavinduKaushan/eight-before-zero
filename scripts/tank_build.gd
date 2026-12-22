extends RefCounted

enum Shell { KINETIC, FIRE, FROST, LIGHTNING }

const SHELL_NAMES := ["Kinetic", "Fire", "Frost", "Lightning"]
const SHELL_INK := [Color("#d84e35"), Color("#e97832"), Color("#4a9cce"), Color("#9a79c7")]
const UPGRADES := [
	{"name": "Extended Reach", "benefit": "+12% shell range", "cost": "-4% drive speed", "cap": 2, "stats": {"range": 0.12, "speed": -0.04}},
	{"name": "Overdrive", "benefit": "+14% drive speed", "cost": "-6% shell range", "cap": 2, "stats": {"speed": 0.14, "range": -0.06}},
	{"name": "Armor Plate", "benefit": "+1 armor and capacity", "cost": "-8% drive speed", "cap": 2, "stats": {"armor": 1, "speed": -0.08}},
	{"name": "Second Bounce", "benefit": "+1 ricochet", "cost": "-14% shell range", "cap": 2, "stats": {"bounce": 1, "range": -0.14}},
	{"name": "Quick Loader", "benefit": "-18% reload time", "cost": "-8% shell range", "cap": 2, "stats": {"reload": -0.18, "range": -0.08}},
	{"name": "Racing Treads", "benefit": "+25% turn speed", "cost": "-18% braking", "cap": 2, "stats": {"turn": 0.25, "brake": -0.18}},
	{"name": "Counterweight", "benefit": "+25% braking", "cost": "-12% acceleration", "cap": 2, "stats": {"brake": 0.25, "accel": -0.12}},
	{"name": "Reverse Gear", "benefit": "+30% reverse speed", "cost": "-8% forward speed", "cap": 2, "stats": {"reverse": 0.30, "forward": -0.08}},
	{"name": "Hot Powder", "benefit": "+25% shell speed", "cost": "-10% shell range", "cap": 2, "stats": {"projectile": 0.25, "range": -0.10}},
	{"name": "Rapid Breech", "benefit": "-35% reload time", "cost": "-20% drive speed", "cap": 1, "stats": {"reload": -0.35, "speed": -0.20}},
	{"name": "Siege Barrel", "benefit": "+40% shell range", "cost": "-30% turn speed", "cap": 1, "stats": {"range": 0.40, "turn": -0.30}},
	{"name": "Citadel Plates", "benefit": "+2 armor and capacity", "cost": "-24% drive speed", "cap": 1, "stats": {"armor": 2, "speed": -0.24}},
	{"name": "Fire Rune", "benefit": "Unlock Fire. Extra damage ticks sooner.", "cost": "+18% reload time", "cap": 2, "shell": Shell.FIRE, "stats": {"reload": 0.18}},
	{"name": "Frost Rune", "benefit": "Unlock Frost. Stacks slow longer.", "cost": "-16% drive speed", "cap": 2, "shell": Shell.FROST, "stats": {"speed": -0.16}},
	{"name": "Lightning Rune", "benefit": "Unlock Lightning. Stacks stun longer.", "cost": "-24% shell range", "cap": 2, "shell": Shell.LIGHTNING, "stats": {"range": -0.24}},
	{"name": "Light Flywheel", "benefit": "+26% acceleration", "cost": "-12% turn speed", "cap": 2, "stats": {"accel": 0.26, "turn": -0.12}},
]

var stacks: Dictionary[int, int] = {}
var modifiers: Dictionary = {}
var shell_ranks: Dictionary[int, int] = {}

func available_cards() -> Array[int]:
	var available: Array[int] = []
	for index in UPGRADES.size():
		if stacks.get(index, 0) < UPGRADES[index].cap:
			available.append(index)
	return available

func add_upgrade(index: int) -> bool:
	if index < 0 or index >= UPGRADES.size():
		return false
	var card: Dictionary = UPGRADES[index]
	var count: int = stacks.get(index, 0)
	if count >= card.cap:
		return false
	stacks[index] = count + 1
	for stat: String in card.stats:
		modifiers[stat] = modifiers.get(stat, 0) + card.stats[stat]
	if card.has("shell"):
		shell_ranks[card.shell] = count + 1
	return true

func snapshot():
	var copy = get_script().new()
	copy.stacks = stacks.duplicate()
	copy.modifiers = modifiers.duplicate()
	copy.shell_ranks = shell_ranks.duplicate()
	return copy

func factor(stat: String) -> float:
	return maxf(0.25, 1.0 + float(modifiers.get(stat, 0.0)))

func count_bonus(stat: String) -> int:
	return int(modifiers.get(stat, 0))

func has_shell(shell: int) -> bool:
	return shell == Shell.KINETIC or shell_ranks.has(shell)

func next_shell(current: int, step: int) -> int:
	for offset in SHELL_NAMES.size():
		current = posmod(current + step, SHELL_NAMES.size())
		if has_shell(current):
			return current
	return Shell.KINETIC
