package strategy.core;

abstract PlayerId(Int) from Int to Int {
	public inline function new(v:Int) this = v;

	public static inline final NEUTRAL:PlayerId = new PlayerId(-1);

	public inline function isNeutral():Bool return (this : Int) == -1;
}
