extends RefCounted

const LINES: Array[String] = [
	"Ha ha, you lost!!",
	"You're a loser. The stopwatch checked twice.",
	"Time flies when you're missing.",
	"The red dot sends its regards.",
	"The walls thank you for your business.",
	"Nice strategy. The clock ate it.",
	"That run was a rough draft. In ink.",
	"The tank would like a different driver.",
	"Have you tried hitting the red thing?",
	"Your aim took the scenic route.",
	"Even the obstacles are embarrassed.",
	"You're putting the 'try' in Try Again.",
	"That was a bold interpretation of winning.",
	"The stopwatch ranks that one as a doodle.",
	"The red dot has requested a worthy opponent.",
	"Your past self is filing a complaint.",
	"Time called. It isn't coming back.",
	"Those treads did all that for nothing.",
	"Good news. The walls are unharmed.",
	"The target stood very still. You still missed.",
	"One more try. For the dignity of the tank.",
	"Your excuse has been saved for the next round.",
	"The clock hand did more work than you.",
	"That was almost a plan.",
	"Well played, says absolutely nobody.",
	"Tick. Tock. Oops.",
	"At least the tank looked cool.",
	"Next time, try intimidating the target.",
	"You made that look impressively difficult.",
	"Eight before zero. You got the zero part.",
]

static var remaining: Array[String] = []
static var last_line := ""


static func next_line() -> String:
	if remaining.is_empty():
		remaining.assign(LINES)
		remaining.shuffle()
		if remaining.back() == last_line:
			remaining.push_front(remaining.pop_back())

	last_line = remaining.pop_back()
	return last_line
