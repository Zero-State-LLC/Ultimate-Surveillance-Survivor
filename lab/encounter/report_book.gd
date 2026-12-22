extends RefCounted
## Ephemeral, run-local record. Entries refer to actual arrivals, not inferred
## enemy knowledge. A pause never writes this information to saves or replays.
const ROWS := 8
var pages := []
var _last_tick := -1
var _seen := {}
var _groups := {}
var headline := ""
var deadline := -1
var _pinned := -1
var sent_until := -1
var sent_line := ""
var earned := 0
var spent := 0

func clear():
	pages.clear()
	_last_tick = -1
	_seen.clear()
	_groups.clear()
	headline = ""
	deadline = -1
	_pinned = -1
	sent_until = -1
	sent_line = ""
	earned=0
	spent=0

func observe(tick: int, events: Array):
	if tick<_last_tick:
		clear()
	if tick!=_last_tick:
		_last_tick = tick
		_seen.clear()
		_groups.clear()
	for ev in events:
		if ev.eventType in ["syncGranted","syncSpent"]:
			# A render can repeat the accepted tick during pause or a card.
			var root := "%s/%s/%s" % [ev.eventType,ev.get("ordinal",0),ev.get("payload",{}).get("id","")]
			if not _seen.has(root):
				_seen[root]=true
				if ev.eventType=="syncGranted":earned+=1
				else:spent+=1
			continue
		if ev.eventType not in ["alertEmitted","alertDelivered","alertDropped"]: continue
		var info: Dictionary = ev.get("payload",{})
		var hop: int = info.get("hop",1)
		var source := str(ev.primaryId)
		var to := str(ev.get("secondaryId",""))
		var sent: bool = ev.eventType=="alertEmitted"
		var verb := "Sent" if sent else ("Cut" if ev.eventType=="alertDropped" else ("Forwarded" if hop>1 else "Delivered"))
		var key := "%s/%s/%s/%s" % [ev.tick,verb,"" if sent else to,hop]
		var origin := str(info.get("source",source))
		var fingerprint := "%s/%s/%s/%s" % [key,source,origin,info.get("sequence",0)]
		if _seen.has(fingerprint): continue
		_seen[fingerprint] = true
		if not _groups.has(key):
			var group := {"sources":[],"origins":[],"line":""}
			_groups[key] = group
			pages.append(group)
		var row: Dictionary = _groups[key]
		if not source in row.sources: row.sources.append(source)
		if not origin in row.origins: row.origins.append(origin)
		var route := " + ".join(row.sources)
		if not sent and to: route += " → "+to
		var from := "   /   from "+" + ".join(row.origins) if hop>1 else ""
		var seconds := int(ev.tick)/60
		row.line = "%02d:%02d    %s   %s%s" % [seconds/60,seconds%60,verb,route,from]
		if sent:
			sent_until = tick+60
			sent_line = "Sent by "+route
		if ev.eventType!="alertDelivered": continue
		# A later hop must not erase a just-delivered packet. Repeated first
		# hops at the same tick update the same line in place.
		if hop==1 and (tick>=deadline or _pinned==tick or _pinned<0):
			headline = "Delivered  "+route
			_pinned = tick
			deadline = tick+90
		elif tick>=deadline:
			headline = "Forwarded  "+route+("  from "+" + ".join(row.origins) if info.has("source") else "")
			deadline = tick+48
			_pinned = -1

func note(tick:int, message:String):
	var elapsed:=tick/60
	pages.append({"line":"%02d:%02d    %s" % [elapsed/60,elapsed%60,message]})

func page(index: int) -> Array:
	var result := []
	if index<0: return result
	var start := pages.size()-1-index*ROWS
	for i in range(start,maxi(-1,start-ROWS),-1):
		result.append(pages[i].line)
	return result

func count() -> int:
	return ceili(float(pages.size())/ROWS)
