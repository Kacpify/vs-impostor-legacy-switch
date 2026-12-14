package funkin.game.modchart.modifiers;

// NOTE: THIS SHOULDNT HAVE ITS PERCENTAGE MODIFIED
// THIS IS JUST HERE TO ALLOW OTHER MODIFIERS TO HAVE PERSPECTIVE
// did my research
// i now know what a frustrum is lmao
// stuff ill forget after tonight
// its the next day and yea i forgot already LOL
// something somethng clipping idk
// either way
// perspective projection woo
class PerspectiveModifier extends NoteModifier
{
	override function getName() return 'perspectiveDONTUSE';
	
	override function getOrder() return Modifier.ModifierOrder.LAST + 100;
	
	override function shouldExecute(player:Int, val:Float) return true;
	
	var halfOffset = Vector3.get(FlxG.width / 2, FlxG.height / 2);
	
	var fov = Math.PI / 2;
	var near = 0;
	var far = 2;
	
	inline function fastTan(rad:Float) // thanks schmoovin
	{
		return FlxMath.fastSin(rad) / FlxMath.fastCos(rad);
	}
	
	public inline function getVector(curZ:Float, pos:Vector3):Vector3
	{
		if (curZ == 0)
		{
			pos.z = 1;
			return pos;
		}
		
		final oX = pos.x - halfOffset.x;
		final oY = pos.y - halfOffset.y;
		
		var shit = curZ - 1;
		if (shit > 0) shit = 0;
		
		final ta = fastTan(fov * 0.5);
		final a = (near + far) / (near - far);
		final b = 2 * near * far / (near - far);
		final z = (a * shit + b);
		final invZ = 1 / (ta * z);
		pos.x = oX * invZ + halfOffset.x;
		pos.y = oY * invZ + halfOffset.y;
		pos.z = z;
		
		return pos;
	}
	
	override function getPos(time:Float, visualDiff:Float, timeDiff:Float, beat:Float, pos:Vector3, data:Int, player:Int, obj:FlxSprite) return getVector(pos.z, pos);
	
	override function updateReceptor(beat:Float, receptor:StrumNote, pos:Vector3, player:Int) if (pos.z != 1) receptor.scale.scale(1 / pos.z);
	
	override function updateNote(beat:Float, note:Note, pos:Vector3, player:Int) if (pos.z != 1) note.scale.scale(1 / pos.z);
	
	override function updateNoteSplash(beat:Float, splash:NoteSplash, pos:Vector3, player:Int) if (pos.z != 1) splash.scale.scale(1 / pos.z);
	
	override function updateSustainSplash(beat:Float, splash:SustainSplash, pos:Vector3, player:Int) if (pos.z != 1) splash.scale.scale(1 / pos.z);
}
