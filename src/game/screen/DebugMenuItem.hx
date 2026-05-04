package game.screen;

class DebugMenuItem {
	public var label:String;
	public var subtitle:String;
	public var action:Void->Void;
	public var enabled:Bool;

	public function new(label:String, action:Void->Void, ?subtitle:String, enabled:Bool = true) {
		this.label = label;
		this.action = action;
		this.subtitle = subtitle == null ? "" : subtitle;
		this.enabled = enabled;
	}
}
