package game.combat;

enum abstract TacticalUnitType(Int) from Int to Int {
	var LightInfantry = 0;
	var HeavyInfantry = 1;
	var Scout = 2;
	var Cavalry = 3;
	var HeavyCavalry = 4;
	var Catapult = 5;
	var Trebuchet = 6;
	var Ballista = 7;
	var SkyBallista = 8;
	var FlyingSkirmisher = 9;
	var AirTransport = 10;
	var Interceptor = 11;
	var SiegeFlier = 12;
	var Ferry = 13;
	var Warship = 14;
	var Submersible = 15;
	var Bombard = 16;
	var SupplyWagon = 17;
}
