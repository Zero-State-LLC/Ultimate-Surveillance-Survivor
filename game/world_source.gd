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

# Local metres. Camera rows give skin, mount XZ, interaction XZ, then the
# full aperture X0 Z0 X1 Z1 before projection of solid and mist shadows.
const CIVIC_PLAN := {
	"cameras": {
		"71": ["dome", -2, -14, -2, -11, -9, -13, -1, 1],
		"72": ["storefront", 19, -14, 16, -14, 11, -17, 18, -11],
		"74": ["trafficReader", -13, -12, -10, -12, -12, -15, 2, -9],
		"75": ["trafficReader", 13, -3, 10, -3, -2, -5, 12, -1],
		"77": ["ornamentalCivic", -12, 5, -9, 5, -11, 2, 3, 7],
		"78": ["ornamentalCivic", 12, 5, 9, 5, -3, 2, 11, 7]
	},
	"paired": {
		"24": ["storefront", 6, 4],
		"25": ["mast", 7, 5],
		"26": ["ornamentalCivic", 8, 8],
		"27": ["dome", 8, 8]
	},
	"hvac": [-5, -4, 2, 2],
	"mist": [13, -15, 14, -13, 2]
}
const CIVIC_TUNING := {
	"arenaVersion":"uss-civic-seam-002", "generatorVersion":"uss-worldgen-002",
	"sightMask":4, "shadowStep":2,
	"priorityTicks":120,
	"strips":[{"id":"T1","surface":"22","reader":"74","x0":-17408,"x1":-16640,"y":512,"z":12416},
		{"id":"P1","surface":"23","reader":"77","x0":-1664,"x1":-640,"y":512,"z":320}],
	"dispatch":{"surface":"22","id":"102","x":-16384,"z":15360,"y":512,"warningTicks":60}
}
const CIVIC_SOURCE := "e868b01a077e77af3cdd6bb0ee234a6b485b8d58ab7f7f6618acce5588ae41c9"
const CIVIC_CONTENT := "805c02b8bbfee72e195272bea51490edaffe457fa6248c7154b9a979dfdf22b3"
