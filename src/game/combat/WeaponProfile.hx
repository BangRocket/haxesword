package game.combat;

class WeaponProfile {
	public var baseDamage:Int;
	public var usesPrimaryAmmo:Bool;

	public function new(baseDamage:Int, usesPrimaryAmmo:Bool) {
		this.baseDamage = baseDamage;
		this.usesPrimaryAmmo = usesPrimaryAmmo;
	}
}
