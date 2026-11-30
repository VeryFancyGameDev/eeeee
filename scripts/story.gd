extends RefCounted
## All story content: quests, dialogue graphs, epilogues.
##
## Dialogue node format:
##   "id": {"speaker": String, "text": String, "next": String (optional),
##          "do": [commands], "choices": [{"text", "next", "cond", "do"}]}
## Text may contain {kills}, {weapon}, {upgrade_cost}, {level_cost}, {level}.

const QUESTS := {
	"flame": {
		"title": "The Dying Flame", "main": true,
		"stages": [
			"Speak with Maren, keeper of the Ashen Bonfire.",
			"Find a way through the Crypt Gate. Brannoch the smith holds its key.",
			"Descend into the catacombs, defeat the Hollow Warden and take the Ember Crest from his altar.",
			"Return the Ember Crest to Maren at the bonfire.",
		],
	},
	"hammer": {
		"title": "The Smith's Hammer", "main": false,
		"stages": [
			"Recover Brannoch's hammer from the catacombs.",
			"Return the hammer to Brannoch.",
		],
	},
	"cleanse": {
		"title": "Rest for the Restless", "main": false,
		"stages": [
			"Lay six wandering dead to rest for Sister Isolde ({kills}/6).",
			"Report back to Sister Isolde.",
		],
	},
}

const INTRO := [
	{"speaker": "", "text": "The last flame of Ashen Hollow gutters in the dark."},
	{"speaker": "", "text": "Beneath the ruined chapel the dead have begun to stir, and no bell has rung in a hundred years."},
	{"speaker": "", "text": "You wake among cold ash, Unkindled, with an ember still burning where your heart once was."},
]

const EPILOGUES := {
	"rekindle": "You lay the Ember Crest in the bonfire and the Hollow blazes gold.\n\nThe flame roars back, and the dead beneath the chapel are finally, gently, consumed by its light. Maren smiles as the fire climbs, and does not say what the light will cost her.\n\nThe age of fire is renewed.",
	"ash": "You close your hand around the Ember Crest, and the last flame of Ashen Hollow sinks into soft grey ash.\n\nThe dead lie down at last, and the dark settles over the village like a blanket. Maren sits beside the cold bonfire and, for the first time in a century, rests.\n\nThe age of dark begins, and it is quiet.",
}

const D := {
	# ---------------------------------------------------------------- Maren
	"maren_intro": {"speaker": "Maren", "next": "maren_intro2",
		"text": "Ah. Another ember stirs in the ash. Easy now, Unkindled. The Hollowing takes the mind first, and I would rather you kept yours."},
	"maren_intro2": {"speaker": "Maren", "next": "maren_menu",
		"text": "I am Maren, keeper of this bonfire. It is the last flame in Ashen Hollow, and it is dying. Each night it burns lower, and the dead beneath the chapel grow bolder."},
	"maren_menu": {"speaker": "Maren", "text": "What would you ask of me?", "choices": [
		{"text": "What is the Ember Crest?", "next": "maren_crest_lore"},
		{"text": "Where do I begin?", "next": "maren_begin", "cond": "quest:flame>=0", "do": []},
		{"text": "Who are you, really?", "next": "maren_who"},
		{"text": "Farewell.", "next": ""},
	]},
	"maren_crest_lore": {"speaker": "Maren", "next": "maren_menu",
		"text": "The Crest is a shard of the first flame, kept in the crypt below the chapel by the Hollow Warden, a knight who swore to guard it and never stopped, even after death. Bring it to the bonfire and the flame will burn again."},
	"maren_who": {"speaker": "Maren", "next": "maren_menu",
		"text": "Only a keeper. I tend the flame, and the flame tends me. Do not look for more than that."},
	"maren_begin": {"speaker": "Maren", "next": "",
		"do": ["quest:flame:stage:1"],
		"text": "The crypt gate is locked. Brannoch, the smith by the eastern wall, forged that lock and kept the only key. He is stubborn, but not cruel. Go to him. And Unkindled, rest here whenever you must. The bonfire remembers you."},
	"maren_hint1": {"speaker": "Maren", "next": "maren_menu2",
		"text": "Brannoch holds the key to the Crypt Gate. He will be at his forge, by the eastern wall."},
	"maren_hint2": {"speaker": "Maren", "next": "maren_menu2",
		"text": "The gate stands open. The catacombs lie beyond, and the Warden at their end. Take the Crest from his altar and carry it back to me."},
	"maren_menu2": {"speaker": "Maren", "text": "Is there something else?", "choices": [
		{"text": "What is the Hollowing?", "next": "maren_hollow"},
		{"text": "Farewell.", "next": ""},
	]},
	"maren_hollow": {"speaker": "Maren", "next": "maren_menu2",
		"text": "A slow forgetting. First your name goes, then your purpose, and at last you stand in some dark hall, swinging at anything that moves. The Warden has been swinging for a very long time."},
	"maren_crest": {"speaker": "Maren", "next": "maren_crest2",
		"text": "You carry it. I can feel it from here, warm and very tired."},
	"maren_crest2": {"speaker": "Maren", "text": "Two paths lie before us. Lay the Crest in the bonfire and the flame will roar again, though its light will burn the sleeping dead. Or keep the ember, and let the flame die as it should. The dark is gentle, in its way.", "choices": [
		{"text": "Rekindle the flame.", "next": "maren_end_a", "do": ["ending:rekindle"]},
		{"text": "Let the flame die.", "next": "maren_end_b", "do": ["ending:ash"]},
		{"text": "I need more time.", "next": ""},
		{"text": "(Sister Isolde asked me to be kind.)", "next": "maren_isolde", "cond": "flag:isolde_plea"},
	]},
	"maren_isolde": {"speaker": "Maren", "next": "maren_crest2",
		"text": "Isolde. She has prayed for her congregation every night since the bells stopped. If you listen to her, you will choose the dark. If you listen to me, I will not stop you from choosing either."},
	"maren_end_a": {"speaker": "Maren", "next": "", "text": "Then burn, old flame. Burn bright."},
	"maren_end_b": {"speaker": "Maren", "next": "", "text": "Thank you, Unkindled. Sit with me a while."},
	"maren_after_rekindle": {"speaker": "Maren", "next": "",
		"text": "The flame is high and golden. I can feel the Hollow burning away in its light. You did what was needed, Unkindled."},
	"maren_after_ash": {"speaker": "Maren", "next": "",
		"text": "The ash is soft, and the night is long. Rest, Unkindled. You have earned it."},

	# ------------------------------------------------------------ Brannoch
	"bran_intro": {"speaker": "Brannoch", "next": "bran_menu",
		"text": "Hrm. Another one crawling out of the ash. If you want a blade, I have none to spare. If you want to be underfoot, there is the door."},
	"bran_menu": {"speaker": "Brannoch", "text": "Well? Spit it out.", "choices": [
		{"text": "Maren sent me. I need the Crypt key.", "next": "bran_key", "cond": "quest:flame>=1"},
		{"text": "Maren sent me. (Speak to Maren first.)", "next": "bran_wait", "cond": "!quest:flame>=1"},
		{"text": "Nothing. Just looking.", "next": ""},
	]},
	"bran_wait": {"speaker": "Brannoch", "next": "",
		"text": "Then go and speak with her properly, and come back when she has told you what she wants."},
	"bran_key": {"speaker": "Brannoch", "next": "bran_key2",
		"text": "The key. Aye, I have it. Forged that lock myself, back when there was a chapel worth guarding."},
	"bran_key2": {"speaker": "Brannoch", "text": "But I dropped my smithing hammer down there when the dead rose, and without it my forge is just a fire. Fetch it, and the key is yours.", "choices": [
		{"text": "I will find your hammer.", "next": "bran_accept",
			"do": ["quest:hammer:start", "flag:key_given", "unlock_gate", "quest:flame:stage:2", "toast:Brannoch hands you the Crypt Key"]},
		{"text": "Take 200 souls for the key instead.", "next": "bran_pay", "cond": "souls>=200",
			"do": ["souls:-200", "flag:key_given", "unlock_gate", "quest:flame:stage:2", "toast:Brannoch hands you the Crypt Key"]},
		{"text": "Not now.", "next": ""},
	]},
	"bran_accept": {"speaker": "Brannoch", "next": "",
		"text": "Good. Take the key, the gate opens easily enough. Mind the dead, they do not stay down."},
	"bran_pay": {"speaker": "Brannoch", "next": "",
		"text": "Souls spend as well as anything. Here. And if you ever see a hammer down there, I will want it back."},
	"bran_waiting": {"speaker": "Brannoch", "text": "Found my hammer yet? The forge is cold.", "choices": [
		{"text": "About that hammer...", "next": "bran_hammer_offer", "cond": "!quest:hammer"},
		{"text": "Still looking.", "next": ""},
	]},
	"bran_hammer_offer": {"speaker": "Brannoch", "next": "",
		"do": ["quest:hammer:start"],
		"text": "It is somewhere in the catacombs, in the second hall, I think. Bring it back and I will reforge your steel, and you will not find a better smith this side of the grave."},
	"bran_hammer_return": {"speaker": "Brannoch", "next": "bran_shop",
		"do": ["quest:hammer:done", "flag:hammer_returned", "souls:300"],
		"text": "That is it! That is my hammer! Ha! I thought the dead had made off with it. Take these souls, and my thanks."},
	"bran_shop": {"speaker": "Brannoch", "text": "The forge is lit. Your {weapon} could use some attention. What do you need?", "choices": [
		{"text": "Reforge my weapon ({upgrade_cost} souls).", "next": "bran_forged", "cond": "souls>=upgrade", "do": ["weapon:up"]},
		{"text": "(Not enough souls to reforge.)", "next": "bran_poor", "cond": "!souls>=upgrade"},
		{"text": "Farewell.", "next": ""},
	]},
	"bran_forged": {"speaker": "Brannoch", "next": "bran_shop", "text": "There. Feel the balance of that. It will bite harder now."},
	"bran_poor": {"speaker": "Brannoch", "next": "bran_shop", "text": "Come back with {upgrade_cost} souls and I will make that steel sing."},

	# ------------------------------------------------------------- Isolde
	"iso_intro": {"speaker": "Sister Isolde", "next": "iso_menu",
		"text": "Peace, traveller. I am Isolde, of the broken chapel. The dead below were my congregation. I can hear them still, kneeling in the dark and asking when the bells will ring."},
	"iso_menu": {"speaker": "Sister Isolde", "text": "Is there something you wish to ask?", "choices": [
		{"text": "Can I help?", "next": "iso_task", "cond": "!quest:cleanse"},
		{"text": "What do you know of the Warden?", "next": "iso_warden"},
		{"text": "I should go.", "next": ""},
	]},
	"iso_warden": {"speaker": "Sister Isolde", "next": "iso_menu", "do": ["flag:isolde_plea"],
		"text": "Ser Aldric Vael. He guarded the Crest in life and refused to lay it down in death. He does not hate you, Unkindled. He simply cannot stop. If you must end him, make it quick, and make it kind."},
	"iso_task": {"speaker": "Sister Isolde", "next": "",
		"do": ["quest:cleanse:start"],
		"text": "Lay six of the wandering dead to rest, no more. I would ask a priest, if I had one left. In return I have a flask of blessed ash, which will mend you once more than it did before."},
	"iso_hint": {"speaker": "Sister Isolde", "next": "iso_menu",
		"text": "Six, Unkindled, only six. {kills} of them are at rest so far."},
	"iso_report": {"speaker": "Sister Isolde", "next": "iso_after",
		"do": ["quest:cleanse:done", "estus:1", "souls:200"],
		"text": "It is done? I can hear the halls growing quieter. Take this flask. It will hold one more draught, and may it serve you well."},
	"iso_after": {"speaker": "Sister Isolde", "next": "iso_menu",
		"text": "Whatever you decide at the flame, Unkindled, I will not blame you for it."},

	# -------------------------------------------------------------- Boss
	"boss_wake": {"speaker": "Ser Aldric Vael", "next": "boss_wake2",
		"text": "None... may pass..."},
	"boss_wake2": {"speaker": "Ser Aldric Vael", "next": "",
		"text": "The Crest... is not... yours to take."},
	"boss_dead": {"speaker": "Ser Aldric Vael", "next": "",
		"text": "At last... the watch is ended. Take it, Unkindled. Be kinder to it than I was."},
}

## Picks the opening dialogue node for an NPC based on the current game state.
static func entry(npc: String, gs: Node) -> String:
	match npc:
		"maren":
			if gs.ending == "rekindle":
				return "maren_after_rekindle"
			if gs.ending == "ash":
				return "maren_after_ash"
			if gs.flag("has_crest"):
				return "maren_crest"
			if not gs.flag("met_maren"):
				gs.set_flag("met_maren")
				return "maren_intro"
			match gs.quest_stage("flame"):
				0: return "maren_menu"
				1: return "maren_hint1"
				_: return "maren_hint2"
		"brannoch":
			if gs.flag("has_hammer") and gs.quest_started("hammer") and not gs.quest_done("hammer"):
				return "bran_hammer_return"
			if gs.flag("hammer_returned"):
				return "bran_shop"
			if gs.flag("key_given"):
				return "bran_waiting"
			return "bran_intro"
		"isolde":
			if gs.quest_done("cleanse"):
				return "iso_after"
			if gs.quest_started("cleanse"):
				return "iso_report" if gs.quest_stage("cleanse") >= 1 else "iso_hint"
			if gs.flag("isolde_met"):
				return "iso_menu"
			gs.set_flag("isolde_met")
			return "iso_intro"
	return ""
