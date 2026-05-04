package game.entity;

import engine.entity.Entity;

import engine.gfx.Screen;
import engine.gfx.SpriteId;
import game.item.FurnitureItem;
import game.item.PowerGloveItem;

class Furniture extends Entity {
	public static var iconSpriteIds:Array<SpriteId> = [];
	public static var baseSpriteIds:Array<SpriteId> = [];

	var pushTime:Int = 0;
	var pushDir:Int = -1;
	public var col:Int;
	public var sprite:Int;
	public var name:String;
	var shouldTake:Player;

	public function getIconSpriteId():SpriteId {
		return (sprite >= 0 && sprite < iconSpriteIds.length) ? iconSpriteIds[sprite] : SpriteId.NONE;
	}

	public function getBaseSpriteId():SpriteId {
		return (sprite >= 0 && sprite < baseSpriteIds.length) ? baseSpriteIds[sprite] : SpriteId.NONE;
	}

	public function new(name:String) {
		super();
		this.name = name;
		xr = 3;
		yr = 3;
	}

	override public function tick() {
		if (shouldTake != null) {
			if (Std.isOfType(shouldTake.activeItem, PowerGloveItem)) {
				remove();
				shouldTake.inventory.addSlot(0, shouldTake.activeItem);
				shouldTake.activeItem = new FurnitureItem(this);
			}
			shouldTake = null;
		}
		if (pushDir == 0) move(0, 1);
		if (pushDir == 1) move(0, -1);
		if (pushDir == 2) move(-1, 0);
		if (pushDir == 3) move(1, 0);
		pushDir = -1;
		if (pushTime > 0) pushTime--;
	}

	override public function render(screen:Screen) {
		var base = getBaseSpriteId();
		var sheet = base.getSheetIndex();
		var idx = base.getSpriteIndex();
		var tl = base;
		var tr = SpriteId.packAddress(sheet, idx + 1);
		var bl = SpriteId.packAddress(sheet, idx + 32);
		var br = SpriteId.packAddress(sheet, idx + 33);
		screen.renderSpriteColored(x - 8, y - 8 - 4, tl, col, 0);
		screen.renderSpriteColored(x - 0, y - 8 - 4, tr, col, 0);
		screen.renderSpriteColored(x - 8, y - 0 - 4, bl, col, 0);
		screen.renderSpriteColored(x - 0, y - 0 - 4, br, col, 0);
	}

	override public function blocks(e:Entity):Bool {
		return true;
	}

	override function touchedBy(entity:Entity) {
		if (Std.isOfType(entity, Player) && pushTime == 0) {
			pushDir = cast(entity, Player).dir;
			pushTime = 10;
		}
	}

	public function take(player:Player) {
		shouldTake = player;
	}
}
