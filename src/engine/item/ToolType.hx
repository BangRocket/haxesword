package engine.item;

import engine.gfx.SpriteId;
import engine.gfx.SpriteRegistry;

class ToolType {
	public static var shovel:ToolType = new ToolType("Shvl", 0);
	public static var hoe:ToolType = new ToolType("Hoe", 1);
	public static var sword:ToolType = new ToolType("Swrd", 2);
	public static var pickaxe:ToolType = new ToolType("Pick", 3);
	public static var axe:ToolType = new ToolType("Axe", 4);

	public var name:String;
	public var sprite:Int;
	public var spriteId:SpriteId = SpriteId.NONE;

	private function new(name:String, sprite:Int) {
		this.name = name;
		this.sprite = sprite;
	}

	public static function bindSprites(registry:SpriteRegistry):Void {
		shovel.spriteId  = registry.get("TOOL_SHOVEL");
		hoe.spriteId     = registry.get("TOOL_HOE");
		sword.spriteId   = registry.get("TOOL_SWORD");
		pickaxe.spriteId = registry.get("TOOL_PICKAXE");
		axe.spriteId     = registry.get("TOOL_AXE");
	}
}
