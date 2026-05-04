package strategy.army;

class Creature {
	public var id:Int;
	public var name:String;
	public var attack:Int;
	public var defense:Int;
	public var damageMin:Int;
	public var damageMax:Int;
	public var hp:Int;
	public var speed:Int;
	public var isShooter:Bool;
	public var shotsPerBattle:Int;
	public var isLarge:Bool;
	public var tier:Int;

	public function new(id:Int, name:String, atk:Int, def:Int, dmin:Int, dmax:Int, hp:Int, speed:Int,
	                    isShooter:Bool = false, shots:Int = 0, isLarge:Bool = false, tier:Int = 1) {
		this.id = id;
		this.name = name;
		this.attack = atk;
		this.defense = def;
		this.damageMin = dmin;
		this.damageMax = dmax;
		this.hp = hp;
		this.speed = speed;
		this.isShooter = isShooter;
		this.shotsPerBattle = shots;
		this.isLarge = isLarge;
		this.tier = tier;
	}
}
