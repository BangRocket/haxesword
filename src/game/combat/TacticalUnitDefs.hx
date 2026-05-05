package game.combat;

class TacticalUnitDefs {
	static var defs:Array<TacticalUnitDef> = null;

	public static function get(type:TacticalUnitType):TacticalUnitDef {
		init();
		return defs[typeIndex(type)];
	}

	public static function typeIndex(type:TacticalUnitType):Int {
		return cast type;
	}

	static function init():Void {
		if (defs != null) return;
		defs = [];
		add(new TacticalUnitDef(LightInfantry,     "Light Infantry",    1000, 3, 2, Foot,   99, 0, 0, 1, 1));
		add(new TacticalUnitDef(HeavyInfantry,     "Heavy Infantry",    3000, 2, 2, Boot,   70, 0, 3, 1, 1));
		add(new TacticalUnitDef(Scout,             "Scout",             4000, 8, 5, Tires,  80, 0, 0, 1, 1));
		add(new TacticalUnitDef(Cavalry,           "Cavalry",           7000, 6, 3, Treads, 70, 0, 9, 1, 1));
		add(new TacticalUnitDef(HeavyCavalry,      "Heavy Cavalry",    16000, 5, 1, Treads, 50, 0, 8, 1, 1));
		add(new TacticalUnitDef(Catapult,          "Catapult",          6000, 5, 1, Treads, 50, 0, 9, 2, 3, true));
		add(new TacticalUnitDef(Trebuchet,         "Trebuchet",        15000, 5, 1, Tires,  50, 0, 6, 3, 5, true));
		add(new TacticalUnitDef(Ballista,          "Ballista",          8000, 6, 2, Treads, 60, 0, 9, 1, 1));
		add(new TacticalUnitDef(SkyBallista,       "Sky Ballista",     12000, 4, 5, Tires,  50, 0, 6, 3, 5, true));
		add(new TacticalUnitDef(FlyingSkirmisher,  "Flying Skirmisher", 9000, 6, 3, Air,    99, 2, 6, 1, 1));
		add(new TacticalUnitDef(AirTransport,      "Air Transport",     5000, 6, 2, Air,    99, 2, 0, 0, 0));
		add(new TacticalUnitDef(Interceptor,       "Interceptor",      20000, 9, 2, Air,    99, 5, 9, 1, 1));
		add(new TacticalUnitDef(SiegeFlier,        "Siege Flier",      22000, 7, 2, Air,    99, 5, 9, 1, 1));
		add(new TacticalUnitDef(Ferry,             "Ferry",            12000, 6, 1, Lander, 99, 1, 0, 0, 0));
		add(new TacticalUnitDef(Warship,           "Warship",          18000, 6, 3, Sea,    99, 1, 9, 1, 1));
		add(new TacticalUnitDef(Submersible,       "Submersible",      20000, 5, 5, Sea,    60, 1, 6, 1, 1));
		add(new TacticalUnitDef(Bombard,           "Bombard",          28000, 5, 2, Sea,    99, 1, 9, 2, 6, true));
		add(new TacticalUnitDef(SupplyWagon,       "Supply Wagon",      5000, 6, 1, Treads, 60, 0, 0, 0, 0));
	}

	static function add(def:TacticalUnitDef):Void {
		defs[typeIndex(def.type)] = def;
	}
}
