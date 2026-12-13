package funkin.states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;
import funkin.backend.MusicBeatState;

class LocalVersusResultsState extends MusicBeatState
{
	public static var player1Score:Float = 0;
	public static var player1Hits:Int = 0;
	public static var player1Misses:Int = 0;
	public static var player2Score:Float = 0;
	public static var player2Hits:Int = 0;
	public static var player2Misses:Int = 0;

	override function create():Void
	{
		super.create();

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.fromRGB(20, 20, 28)));
		addCenteredText('LOCAL VS RESULTS', 72, 48, FlxColor.WHITE);

		final player1Accuracy = accuracy(player1Hits, player1Misses);
		final player2Accuracy = accuracy(player2Hits, player2Misses);
		final winner = if (player1Accuracy > player2Accuracy) 'PLAYER 1 WINS'
			else if (player2Accuracy > player1Accuracy) 'PLAYER 2 WINS'
			else if (player1Score > player2Score) 'PLAYER 1 WINS'
			else if (player2Score > player1Score) 'PLAYER 2 WINS'
			else if (player1Misses < player2Misses) 'PLAYER 1 WINS'
			else if (player2Misses < player1Misses) 'PLAYER 2 WINS'
			else 'TIE';

		addCenteredText(winner, 170, 42, FlxColor.YELLOW);
		addCenteredText('P1: $player1Hits hits, $player1Misses misses, ${formatAccuracy(player1Accuracy)} accuracy', 290, 28, FlxColor.WHITE);
		addCenteredText('P2: $player2Hits hits, $player2Misses misses, ${formatAccuracy(player2Accuracy)} accuracy', 350, 28, FlxColor.WHITE);
		addCenteredText('A: song select / rematch     B: main menu', FlxG.height - 105, 22, FlxColor.GRAY);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (controls.ACCEPT)
		{
			FreeplayState.localVersusMode = true;
			FlxG.switchState(FreeplayState.new);
		}
		else if (controls.BACK)
		{
			FreeplayState.localVersusMode = false;
			PlayState.localVersusMode = false;
			FlxG.switchState(MainMenuState.new);
		}
	}

	function addCenteredText(text:String, y:Float, size:Int, color:FlxColor):Void
	{
		final label = new FlxText(0, y, FlxG.width, text, size);
		label.setFormat(Paths.font('vcr.ttf'), size, color, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(label);
	}

	static function accuracy(hits:Int, misses:Int):Float
	{
		final total = hits + misses;
		return total == 0 ? 0 : hits / total;
	}

	static function formatAccuracy(value:Float):String
	{
		return '${Math.round(value * 10000) / 100}%';
	}
}
