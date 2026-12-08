#
# RewardResolver: gives the rewards of a completed challenge, in the progress
# data given (a copy, saved by the manager: a failed save gives nothing and
# completes nothing).
#
# - a challenge gives its rewards once (challenges.completed)
# - content already unlocked / owned is not given again (listed as "already")
#
extends Reference

const SECTION := {
	"hero": ["unlocked", "heroes"],
	"scenario": ["unlocked", "scenarios"],
	"card": ["owned", "cards"],
	"card_pack": ["owned", "card_packs"],
}

# returns {"granted": [{type, id}], "already": [{type, id}]}, or {} when the
# challenge was completed before
func complete(data: Dictionary, challenge: Dictionary, battle_id: String) -> Dictionary:
	var id = str(challenge.get("id", ""))
	if data["challenges"]["completed"].has(id):
		return {}
	var now = OS.get_unix_time()
	var result = {"challenge": id, "granted": [], "already": []}
	for r in challenge.get("rewards", []):
		var item = {"type": str(r["type"]), "id": str(r["id"])}
		if grant(data, item["type"], item["id"], "challenge:" + id, now):
			result["granted"].append(item)
		else:
			result["already"].append(item)
	data["challenges"]["completed"][id] = {"at": now, "battle_id": battle_id}
	data["rewards_granted"][id] = result["granted"].duplicate(true)
	return result

# one content: false when it was already there
static func grant(data: Dictionary, type: String, id: String, source: String, now: int = 0) -> bool:
	if !SECTION.has(type) or !id:
		return false
	var where = SECTION[type]
	var section = data[where[0]][where[1]]
	if section.has(id):
		return false
	var entry = {"source": source, "at": now if now else OS.get_unix_time()}
	if type == "card":
		#how many copies a player owns is not decided yet: 1 = owned
		entry["count"] = 1
	section[id] = entry
	return true
