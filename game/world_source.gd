extends RefCounted
## Original Civic Seam inputs in metres. The offline verifier checks both pins.

const SOURCE := "2eb924273b0ab2a0a9cf3a3a6c5cca8d29e489d546c60559a373adbf7ca9773a"
const CONTENT := "eaa00ec3d9e8cc9692eff0317164d6396d179a2ca610292e94f4b88a8b88f6a5"

const PLAN := {
	"districts": [
		["Residential Wedge", -64, 0, 0],
		["Transit Cut", -64, 2, 64],
		["Civic Plaza", 0, 2, 0],
		["Service Seam", 0, 4, 64],
		["Grid Junction", 64, 4, 0],
		["Authority Court", 128, 4, 0],
		["Phoenix Steps", 192, 2, 0]
	],
	"links": [
		[1, 2, "open"],
		[1, 3, "restore", "quick"],
		[2, 4, "open", "restore"],
		[3, 4, "open"],
		[3, 5, "open"],
		[5, 6, "daemon"],
		[6, 7, "moderate"]
	],
	"slots": [
		["start", 1, -8, 0, "open"],
		["cache", 1, 0, 0, "open"],
		["pulse", 3, 0, 0, "cache"],
		["disrupt", 5, 0, 6, "pulse"],
		["daemon", 5, 8, 0, "disrupt"],
		["moderate", 6, 0, 0, "daemon"],
		["restore", 4, 0, -7, "open"],
		["token", 2, 0, -7, "open"],
		["phoenixSteps", 7, 0, 0, "moderate"],
		["serviceGate", 4, 8, 0, "restore"],
		["transitExit", 2, 8, 0, "token"],
		["rescue", 3, -8, 0, "open"],
		["refuge", 4, -8, 0, "open"]
	],
	"half": 24,
	"width": 4,
	"clearance": 1,
	"columns": [
		-13,
		-10,
		10,
		13
	],
	"spawns": [
		-8,
		8
	],
	"warning": 60,
	"asset": "uss.blockout.001"
}

# Build-time projection of the locked gameplay-v3.json fields used by U-03.
const TUNING := {"arenaVersion":"uss-civic-seam-001","generatorVersion":"uss-worldgen-001","unit":256,"spawn":8,"cameras":[8,16],"fanout":4,"hold":{"phoenixSteps":300,"serviceGate":360,"transitExit":420}}
