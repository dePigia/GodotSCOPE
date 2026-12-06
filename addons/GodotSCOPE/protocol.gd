## This script contains a set of parameters and functions that all the other scripts in the plugin can use.

const CHANNEL: String = "debugger_pl"

const INITIALIZE: String = "initialize"
const CONFIG: String = "config"
const BATCH: String = "batch"
const ALARM: String = "alarm"

const MSG_INITIALIZE: String = CHANNEL + ":" + INITIALIZE
const MSG_BATCH: String = CHANNEL + ":" + BATCH
const MSG_ALARM: String = CHANNEL + ":" + ALARM
const MSG_CONFIG: String = CHANNEL + ":" + CONFIG

const OPERATORS: Array[String] = ["<", "<=", "==", ">=", ">"]
const OPERATOR_LABELS: Array[String] = [
    "is below (<)",
	"is below or equal (<=)",
	"is equal (==)",
	"is above or equal (>=)",
	"is above (>)",
]

const COLORS: Array[Color] = [Color("378ADD"), Color("BA7517"), Color("1D9E75"), Color("D4537E")]


## Function when the alarm starts to compare the value and the limit.
static func compare(value: float, op: String, limit: float) -> bool:
    match op:
        "<":
            return value < limit
        "<=":
            return value <= limit
        "==":
            return is_equal_approx(value, limit)
        ">=":
            return value >= limit
        ">":
            return value > limit

    return false