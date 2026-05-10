package game.combat;

enum abstract TacticalMovementType(Int) from Int to Int {
	var Foot = 0;
	var Boot = 1;
	var Tires = 2;
	var Treads = 3;
	var Sea = 4;
	var Lander = 5;
	var Air = 6;
}
