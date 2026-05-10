package game.campaign;

import game.campaign.missions.Mission01;

class Missions {
	static var registry:Map<String, MissionDef>;

	public static function init():Void {
		if (registry != null) return;
		registry = new Map<String, MissionDef>();
		register(Mission01.get());
	}

	public static function register(def:MissionDef):Void {
		if (registry == null) registry = new Map<String, MissionDef>();
		registry.set(def.id, def);
	}

	public static function get(id:String):Null<MissionDef> {
		init();
		return registry.get(id);
	}

	public static function all():Array<MissionDef> {
		init();
		return [for (k in registry.keys()) registry.get(k)];
	}
}
