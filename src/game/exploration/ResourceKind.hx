package game.exploration;

enum abstract ResourceKind(Int) from Int to Int {
	var Gold    = 0;
	var Wood    = 1;
	var Ore     = 2;
	var Crystal = 3;
	var Gems    = 4;
	var Sulfur  = 5;
	var Mercury = 6;

	public function shortName():String return switch (this:Int) {
		case 0: "Au";
		case 1: "Wd";
		case 2: "Or";
		case 3: "Cr";
		case 4: "Gm";
		case 5: "Sl";
		case 6: "Hg";
		default: "?";
	};

	public function letter():String return switch (this:Int) {
		case 0: "$";
		case 1: "W";
		case 2: "O";
		case 3: "C";
		case 4: "G";
		case 5: "S";
		case 6: "M";
		default: "?";
	};
}
