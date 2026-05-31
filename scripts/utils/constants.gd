class_name Constants
## Global game constants for City Guard Manager.

# --- Balance ---
const STARTING_GOLD: int = 200
const STARTING_GUARDS: int = 4
const BASE_CITY_BUDGET: int = 30  # gold per day from the city
const RECRUIT_BASE_WAGE: int = 3
const VETERAN_MAX_WAGE: int = 12

# --- Time ---
const HOURS_IN_DAY: int = 24
const MORNING_START: int = 6
const DAY_START: int = 10
const EVENING_START: int = 18
const NIGHT_START: int = 22
const SECONDS_PER_GAME_HOUR: float = 30.0  # real seconds per game hour
const ROAD_TRAVEL_UNITS_PER_HOUR: float = 220.0

# --- Combat ---
const DETECTION_RADIUS: float = 150.0
const MIN_DETECTION_CHANCE: float = 0.05
const MAX_DETECTION_CHANCE: float = 0.95
const NIGHT_DETECTION_MODIFIER: float = 0.6

# --- XP ---
const XP_MINOR_CRIME: int = 15
const XP_MODERATE_CRIME: int = 40
const XP_SEVERE_CRIME: int = 100
const XP_PER_LEVEL_BASE: int = 100  # level * this = xp needed

# --- Healing ---
const LIGHT_WOUND_HEAL_DAYS: int = 2
const HEAVY_WOUND_HEAL_DAYS: int = 7

# --- Limits ---
const MIN_SQUAD_SIZE: int = 2
const MAX_SQUAD_SIZE: int = 6
const MAX_MORALE: float = 100.0
const MAX_FATIGUE: float = 100.0
