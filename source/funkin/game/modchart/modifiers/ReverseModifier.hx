package funkin.game.modchart.modifiers;

import funkin.backend.math.Vector3;

class ReverseModifier extends NoteModifier
{
	inline function lerp(a:Float, b:Float, c:Float)
	{
		return a + (b - a) * c;
	}
	
	override function getOrder() return REVERSE;
	
	override function getName() return 'reverse';
	
	static final REVERSE_KEYS:Array<String> = ['reverse0', 'reverse1', 'reverse2', 'reverse3', 'reverse4', 'reverse5', 'reverse6', 'reverse7', 'reverse8'];

	public function getReverseValue(dir:Int, player:Int, ?scrolling = false)
	{
		final isScroll:Bool = (scrolling == true);
		var receptors = modMgr.receptors[player];
		var kNum = receptors.length;
		var val:Float = 0;
		if (dir >= kNum * 0.5) val += getSubmodValue(isScroll ? "splitScroll" : "split", player);
		
		if ((dir & 1) == 1) val += getSubmodValue(isScroll ? "alternateScroll" : "alternate", player);
		
		var first = kNum * 0.25;
		var last = kNum - 1 - first;
		
		if (dir >= first && dir <= last) val += getSubmodValue(isScroll ? "crossScroll" : "cross", player);
		
		if (!isScroll)
		{
			final revKey = (dir >= 0 && dir < REVERSE_KEYS.length) ? REVERSE_KEYS[dir] : ('reverse$dir');
			val += getValue(player) + getSubmodValue(revKey, player);
		}
		else val += getSubmodValue("reverseScroll", player);
		
		if (val != 0 && getSubmodValue("unboundedReverse", player) == 0)
		{
			val %= 2;
			if (val > 1) val = 2 - val;
		}
		
		if (ClientPrefs.downScroll) val = 1 - val;
		
		return val;
	}
	
	public function getScrollReversePerc(dir:Int, player:Int) return getReverseValue(dir, player) * 100;
	
	override function shouldExecute(player:Int, val:Float) return true;
	
	override function getPos(time:Float, visualDiff:Float, timeDiff:Float, beat:Float, pos:Vector3, data:Int, player:Int, obj:FlxSprite)
	{
		if (!hasAnyNonZero)
		{
			pos.y = ClientPrefs.downScroll
				? ((FlxG.height - 50 - Note.swagWidth * 0.5) - visualDiff)
				: ((50 + Note.swagWidth * 0.5) + visualDiff);
			return pos;
		}
		var perc = getReverseValue(data, player);
		var shift = MathUtil.scale(perc, 0, 1, 50, FlxG.height - 50 - Note.swagWidth);
		var mult = MathUtil.scale(perc, 0, 1, 1, -1);
		shift = MathUtil.scale(getSubmodValue("centered", player), 0, 1, shift, FlxG.height / 2);
		
		pos.y = (shift + (visualDiff * mult) + Note.swagWidth * .5);
		
		return pos;
	}
	
	override function getSubmods()
	{
		var subMods:Array<String> = [
			"cross",
			"split",
			"alternate",
			"reverseScroll",
			"crossScroll",
			"splitScroll",
			"alternateScroll",
			"centered",
			"unboundedReverse"
		];
		
		var receptors = modMgr.receptors[0];
		for (i in 0...PlayState.SONG.keys)
		{
			subMods.push('reverse${i}');
		}
		return subMods;
	}
}
