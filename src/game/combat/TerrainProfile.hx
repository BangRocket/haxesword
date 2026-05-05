package game.combat;

class TerrainProfile {
	public var name:String;
	public var cover:Int;

	public function new(name:String, cover:Int) {
		this.name = name;
		this.cover = cover;
	}

	public static function plain():TerrainProfile {
		return new TerrainProfile("Plain", 1);
	}

	public static function road():TerrainProfile {
		return new TerrainProfile("Road", 0);
	}
}
