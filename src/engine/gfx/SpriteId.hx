package engine.gfx;

abstract SpriteId(Int) from Int to Int {
	public inline function new(v:Int) this = v;
	public inline function getSheetIndex():Int return (this >>> 16) & 0xFFFF;
	public inline function getSpriteIndex():Int return this & 0xFFFF;
	public static inline function pack(sheetIndex:Int, spriteIndex:Int):SpriteId {
		return new SpriteId(((sheetIndex & 0xFFFF) << 16) | (spriteIndex & 0xFFFF));
	}
	public static inline final NONE:SpriteId = new SpriteId(-1);
	public inline function isNone():Bool return (this : Int) == -1;
}
