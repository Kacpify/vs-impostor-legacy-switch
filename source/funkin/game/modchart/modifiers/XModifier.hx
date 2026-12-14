package funkin.game.modchart.modifiers;

class XModifier extends NoteModifier
{
	override function getName() return 'xmod';
	
	override function shouldExecute(player:Int, val:Float) return true;
	
	static final XMOD_KEYS:Array<String> = ['xmod0', 'xmod1', 'xmod2', 'xmod3', 'xmod4', 'xmod5', 'xmod6', 'xmod7', 'xmod8'];

	var _xmodSubs:Null<Array<Modifier>> = null;

	override function updateNote(beat:Float, daNote:Note, pos:Vector3, player:Int)
	{
		if (_xmodSubs == null)
		{
			_xmodSubs = [];
			final k = PlayState.SONG != null ? PlayState.SONG.keys : 4;
			for (i in 0...k) _xmodSubs.push(submods.get(i < XMOD_KEYS.length ? XMOD_KEYS[i] : 'xmod$i'));
		}
		final d = daNote.noteData;
		final sub = (d >= 0 && d < _xmodSubs.length) ? _xmodSubs[d] : null;
		daNote.multSpeed = getValue(player) * (sub != null ? sub.getValue(player) : 1.0);
	}
	
	override function getSubmods()
	{
		var subMods:Array<String> = [];
		for (i in 0...PlayState.SONG.keys)
			subMods.push('xmod$i');
			
		return subMods;
	}
}
