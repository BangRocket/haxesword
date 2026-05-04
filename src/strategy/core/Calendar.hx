package strategy.core;

class Calendar {
	public var day:Int = 1;

	public function new() {}

	public inline function dayOfWeek():Int return ((day - 1) % 7) + 1;
	public inline function week():Int return Std.int((day - 1) / 7) + 1;
	public inline function month():Int return Std.int((day - 1) / 28) + 1;

	public inline function isFirstOfWeek():Bool return dayOfWeek() == 1;
	public inline function isFirstOfMonth():Bool return ((day - 1) % 28) == 0;

	public inline function advance():Void { day++; }
}
