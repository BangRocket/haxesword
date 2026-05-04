package game;

import engine.gfx.SpriteId;

typedef HoverInfo = {
	title:String,
	body:String,
	?sprite:SpriteId
};

interface Hoverable {
	function describe():String;
	function getRightClickInfo():Null<HoverInfo>;
}
