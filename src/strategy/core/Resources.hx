package strategy.core;

class Resources {
	public var gold:Int = 0;
	public var wood:Int = 0;
	public var ore:Int = 0;
	public var crystal:Int = 0;
	public var gems:Int = 0;
	public var sulfur:Int = 0;
	public var mercury:Int = 0;

	public function new(?starter:{?gold:Int, ?wood:Int, ?ore:Int, ?crystal:Int, ?gems:Int, ?sulfur:Int, ?mercury:Int}) {
		if (starter == null) return;
		if (starter.gold != null)    gold    = starter.gold;
		if (starter.wood != null)    wood    = starter.wood;
		if (starter.ore != null)     ore     = starter.ore;
		if (starter.crystal != null) crystal = starter.crystal;
		if (starter.gems != null)    gems    = starter.gems;
		if (starter.sulfur != null)  sulfur  = starter.sulfur;
		if (starter.mercury != null) mercury = starter.mercury;
	}

	public function add(other:Resources):Void {
		gold    += other.gold;
		wood    += other.wood;
		ore     += other.ore;
		crystal += other.crystal;
		gems    += other.gems;
		sulfur  += other.sulfur;
		mercury += other.mercury;
	}

	public function subtract(other:Resources):Void {
		gold    -= other.gold;
		wood    -= other.wood;
		ore     -= other.ore;
		crystal -= other.crystal;
		gems    -= other.gems;
		sulfur  -= other.sulfur;
		mercury -= other.mercury;
	}

	public function has(other:Resources):Bool {
		return gold    >= other.gold
			&& wood    >= other.wood
			&& ore     >= other.ore
			&& crystal >= other.crystal
			&& gems    >= other.gems
			&& sulfur  >= other.sulfur
			&& mercury >= other.mercury;
	}
}
