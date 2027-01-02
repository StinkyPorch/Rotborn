extends RefCounted
## Depths (2027-01-01): harder runs, opened one at a time by killing the Rot King. Each one keeps what the ones before
## it do, adds one thing of its own and pays a quarter more spores. Picked on the hero screen (co-op: by the host in
## the lobby); 0 is the game as it always was. It is set when round 1 starts and holds for everyone in the run.
## Loaded by path.

const LIST := ["25% more enemies", "Quicker enemies", "Tougher bosses", "Harder hits", "Half the potions"]   # what each one adds
const PAY := 0.25
const MOST := 5
static var now := 0           # this run's, on every screen

static func count() -> float:
	return 1.25 if now >= 1 else 1.0
static func speed() -> float:
	return 1.08 if now >= 2 else 1.0
static func boss() -> float:
	return 1.33 if now >= 3 else 1.0
static func hit() -> float:
	return 1.18 if now >= 4 else 1.0
static func potions() -> float:
	return 0.5 if now >= 5 else 1.0
static func pay() -> float:
	return 1.0 + PAY * now

static func says(n: int) -> String:
	return "The usual run" if n <= 0 else str(LIST[clampi(n, 1, MOST) - 1])
