extends RefCounted
## How a conversation of the main character's went, in one plain sentence,
## from what the simulation logged (P-050): never a number. Presentation only.

const People := preload("res://view/people.gd")
const Describe := preload("res://view/describe.gd")
const History := preload("res://sim/systems/history.gd")
const Confidences := preload("res://sim/systems/confidences.gd")

## What each way of talking is called on the menu, and what it is like.
## The names are the ones the story's texts quote (docs/HANDOFF.md §0).
const APPROACHES: Array[Array] = [
	["chat", "Friendly chat", "Easy and safe. Hardly anyone minds."],
	["ask", "Ask about them", "Quiet people open up. Some would rather not."],
	["joke", "Share a joke", "A gamble: a big laugh, or a long silence."],
]
const DOING: Dictionary = {"chat": "A friendly chat", "ask": "Asking about them", "joke": "Sharing a joke", "": "Talking"}

const WENT: Dictionary = {
	"well": {
		"chat": ["%s enjoyed that.", "You and %s got on well."],
		"ask": ["%s was glad to be asked, and told you plenty.", "%s opened up to you."],
		"joke": ["%s laughed at that.", "%s laughed out loud."],
		"": ["%s was glad of the company.", "%s enjoyed talking with you."],
	},
	"fine": {
		"chat": ["A pleasant few minutes with %s.", "%s was happy to pass the time of day."],
		"ask": ["%s told you a little.", "%s gave you a short answer, kindly."],
		"joke": ["%s smiled at that.", "%s gave that one a polite laugh."],
		"": ["A pleasant few minutes with %s.", "%s had a few friendly words for you."],
	},
	"flat": {
		"chat": ["%s didn't have much to say.", "The talk with %s never got going."],
		"ask": ["%s would rather not be asked.", "%s kept things to themselves."],
		"joke": ["%s wasn't in the mood for a joke.", "%s didn't see what was funny."],
		"": ["%s seemed to have other things to think about.", "The talk with %s never got going."],
	},
}
## Said when how the two stand has changed for the better or the worse.
const NOW: Dictionary = {
	"Friend": "You're friends now.", "Friendly": "You're on friendly terms now.", "Acquaintance": "Now you know each other.",
	"Cool": "Things are a little cool between you.", "Unfriendly": "You're not on good terms now.",
}


## {other_id, text, mood, word, warmer}: the sentence, the face the other
## person makes ("happy", "fine", "low"), and the new word for how the two
## stand, "" if it is the same as word_before.
static func result(sim: RefCounted, event: Dictionary, word_before: String) -> Dictionary:
	var other_id: String = event["b"] if event["a"] == sim.state.main_character_id else event["a"]
	var name: String = Describe.given_name(sim, other_id)
	var outcome: String = str(event["outcome"]) if WENT.has(event["outcome"]) else "fine"
	var approach: String = str(event.get("approach", ""))
	var wordings: Array = WENT[outcome][approach if WENT[outcome].has(approach) else ("ask" if outcome == "flat" else "")]
	var text: String = str(wordings[posmod(int(event["id"]), wordings.size())]) % name
	var made: Dictionary = {
		"other_id": other_id, "text": text, "word": "",
		"mood": {"well": "happy", "fine": "fine", "flat": "low"}[outcome], "warmer": outcome != "flat",
	}
	if People.is_family(sim, other_id):
		return made
	var word: String = People.standing(sim, other_id)
	if word != word_before:
		made["word"] = word
		if outcome != "flat" and ["Cool", "Unfriendly"].has(word):
			# They liked it; it is the main character who came away the cooler.
			made["text"] = "%s was friendly enough, but the two of you didn't quite take to each other." % name
			made["mood"] = "fine"
			made["warmer"] = false
		else:
			made["text"] = text + " " + str(NOW.get(word, ""))
	elif outcome == "well":
		made["text"] = text + " You're getting friendlier."
	if event.has("about"):
		made["text"] = made["text"].replace(text, said(sim, event))
	if event.has("learned"):
		made["text"] += " " + str(Confidences.record(sim, event["learned"]).get("told", "")).replace("{name}", name)
	if event.has("told"):
		# Event IDs run from 1 without a gap, so an ID finds its place in the log.
		made["text"] += " %s had news, too: %s" % [name, Describe.event(sim, sim.state.event_log[int(event["told"]) - 1])]
	if event.has("topic"):
		made["text"] = "You got talking about %s. %s" % [History.event_by_id(sim.world, event["topic"]).get("talk", "the news"), made["text"]]
	return made


## What was said about something a person cares about.
static func said(sim: RefCounted, event: Dictionary) -> String:
	var other_id: String = event["b"] if event["a"] == sim.state.main_character_id else event["a"]
	var one: Dictionary = Confidences.record(sim, event["about"])
	var step: int = event["step"]
	var words: String = ""
	if one["type"] == "interest":
		words = one["lines"][posmod(step - 1, 2)]
	else:
		words = one["steps"][step - 1] if step < Confidences.STEPS else one["end"]
	return words.replace("{name}", Describe.given_name(sim, other_id))


## How a talk is going, over the bar.
static func doing(sim: RefCounted, approach: String, name: String) -> String:
	if Confidences.is_item(approach):
		var one: Dictionary = Confidences.record(sim, approach)
		return "Talking %s with %s" % [one["name"], name] if one["type"] == "interest" else "Asking %s about %s" % [name, one["about"]]
	return "Asking %s about themselves" % name if approach == "ask" else "%s with %s" % [DOING[approach], name]
