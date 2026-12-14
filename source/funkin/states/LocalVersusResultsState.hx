package funkin.states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.backend.MusicBeatState;

class LocalVersusResultsState extends MusicBeatState
{
	public static var songTitle:String = '';
	public static var isCpuOpponent:Bool = false;
	public static var winByAccuracy:Bool = false;

	public static var player1Score:Float = 0;
	public static var player1Hits:Int = 0;
	public static var player1Misses:Int = 0;
	public static var player1MaxCombo:Int = 0;
	public static var player1RatingSum:Float = 0;
	public static var player1Sicks:Int = 0;
	public static var player1Goods:Int = 0;
	public static var player1Bads:Int = 0;
	public static var player1Shits:Int = 0;

	public static var player2Score:Float = 0;
	public static var player2Hits:Int = 0;
	public static var player2Misses:Int = 0;
	public static var player2MaxCombo:Int = 0;
	public static var player2RatingSum:Float = 0;
	public static var player2Sicks:Int = 0;
	public static var player2Goods:Int = 0;
	public static var player2Bads:Int = 0;
	public static var player2Shits:Int = 0;

	var curAction:Int = 0; // 0 = Rematch, 1 = Change Song, 2 = VS Lobby
	var actionBgs:Array<FlxSprite> = [];
	var actionLabels:Array<FlxText> = [];

	override function create():Void
	{
		super.create();

		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FunkinSound.playMusic(Paths.music('freakyMenu'), 0.6);

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0A0D17));

		var starBG = new FlxBackdrop(Paths.image('menu/common/starBG'));
		starBG.velocity.x = -4;
		add(starBG);

		var starFG = new FlxBackdrop(Paths.image('menu/common/starFG'));
		starFG.velocity.x = -9;
		add(starFG);

		final p1Acc = calcAccuracy(player1RatingSum, player1Hits, player1Misses);
		final p2Acc = calcAccuracy(player2RatingSum, player2Hits, player2Misses);

		// Determine winner according to chosen match rule
		var winnerId:Int = 0; // 0 = draw, 1 = P1, 2 = P2
		if (winByAccuracy)
		{
			if (p1Acc > p2Acc + 0.0001) winnerId = 1;
			else if (p2Acc > p1Acc + 0.0001) winnerId = 2;
			else if (player1Score > player2Score) winnerId = 1;
			else if (player2Score > player1Score) winnerId = 2;
		}
		else
		{
			if (player1Score > player2Score) winnerId = 1;
			else if (player2Score > player1Score) winnerId = 2;
			else if (p1Acc > p2Acc + 0.0001) winnerId = 1;
			else if (p2Acc > p1Acc + 0.0001) winnerId = 2;
		}

		final p2Name = isCpuOpponent ? 'CPU' : 'PLAYER 2';
		final winnerText = switch (winnerId)
		{
			case 1: 'PLAYER 1 WINS!';
			case 2: '$p2Name WINS!';
			default: 'IT\'S A DRAW!';
		};
		final winnerColor = switch (winnerId)
		{
			case 1: 0xFF24D3EE;
			case 2: 0xFFFF5C6E;
			default: 0xFFFFE066;
		};

		// Header
		var topBar = new FlxSprite(0, 0).makeGraphic(FlxG.width, 82, 0xCC111626);
		add(topBar);
		final ruleStr = winByAccuracy ? 'RULE: HIGHEST ACCURACY' : 'RULE: HIGHEST SCORE';
		final songStr = (songTitle != null && songTitle.length > 0) ? songTitle.toUpperCase() : 'LOCAL VERSUS';
		addCenteredText('$songStr  -  $ruleStr', 24, 24, 0xFFC5D2E8);

		// Winner Banner
		var banner = addCenteredText(winnerText, 98, 52, winnerColor);
		banner.scale.set(0.85, 0.85);
		FlxTween.tween(banner.scale, {x: 1.0, y: 1.0}, 0.45, {ease: FlxEase.backOut});

		// Side-by-side Result Cards (Left = P2, Right = P1 — matches gameplay!)
		final cardW:Int = 540;
		final cardH:Int = 350;
		final cardY:Int = 178;
		final leftX:Int = 64;
		final rightX:Int = FlxG.width - 64 - cardW;

		buildResultCard(leftX, cardY, cardW, cardH, '$p2Name  (LEFT SIDE)', 0xFFFF4D5E, 0xFF8C1D2C, winnerId == 2,
			Std.int(player2Score), p2Acc, player2Hits, player2Misses, player2MaxCombo,
			player2Sicks, player2Goods, player2Bads, player2Shits);

		buildResultCard(rightX, cardY, cardW, cardH, 'PLAYER 1  (RIGHT SIDE)', 0xFF24D3EE, 0xFF0E687A, winnerId == 1,
			Std.int(player1Score), p1Acc, player1Hits, player1Misses, player1MaxCombo,
			player1Sicks, player1Goods, player1Bads, player1Shits);

		// Bottom Action Buttons (aligned horizontally)
		final labels = ['REMATCH', 'CHANGE SONG', 'VS LOBBY'];
		final btnW:Int = 310;
		final btnH:Int = 54;
		final gap:Int = 28;
		final totalW = btnW * 3 + gap * 2;
		final startX = Std.int((FlxG.width - totalW) * 0.5);
		final btnY:Int = 568;

		for (i in 0...labels.length)
		{
			final bx = startX + i * (btnW + gap);
			var bg = new FlxSprite(bx, btnY).makeGraphic(btnW, btnH, 0xDD1C243A);
			add(bg);
			actionBgs.push(bg);

			var txt = new FlxText(bx, btnY + 14, btnW, labels[i], 22);
			txt.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(txt);
			actionLabels.push(txt);
		}

		addCenteredText('LEFT/RIGHT: Select   A / ENTER: Confirm   B / ESC: VS Lobby', 644, 18, 0xFF9AA8C0);
		refreshActions();
	}

	function buildResultCard(x:Int, y:Int, w:Int, h:Int, title:String, accent:FlxColor, headerCol:FlxColor, isWinner:Bool,
		score:Int, acc:Float, hits:Int, misses:Int, maxCombo:Int, sicks:Int, goods:Int, bads:Int, shits:Int):Void
	{
		var border = new FlxSprite(x - 4, y - 4).makeGraphic(w + 8, h + 8, isWinner ? 0xFFFFD84D : accent);
		add(border);
		var bg = new FlxSprite(x, y).makeGraphic(w, h, 0xEC14192A);
		add(bg);
		var hdr = new FlxSprite(x, y).makeGraphic(w, 48, headerCol);
		add(hdr);

		var headerTxt = new FlxText(x, y + 11, w, isWinner ? '$title  [WINNER]' : title, 22);
		headerTxt.setFormat(Paths.font('vcr.ttf'), 22, isWinner ? 0xFFFFE66D : FlxColor.WHITE, FlxTextAlign.CENTER,
			FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(headerTxt);

		var scoreTxt = new FlxText(x, y + 66, w, 'SCORE: $score', 32);
		scoreTxt.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(scoreTxt);

		var accTxt = new FlxText(x, y + 112, w, 'ACCURACY: ${formatAccuracy(acc)}', 24);
		accTxt.setFormat(Paths.font('vcr.ttf'), 24, 0xFF9BE7FF, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(accTxt);

		var statsTxt = new FlxText(x + 28, y + 162, w - 56,
			'HITS: $hits     MISSES: $misses     MAX COMBO: ${maxCombo}x', 20);
		statsTxt.setFormat(Paths.font('vcr.ttf'), 20, 0xFFE2EAF6, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(statsTxt);

		var div = new FlxSprite(x + 36, y + 206).makeGraphic(w - 72, 2, 0x55FFFFFF);
		add(div);

		var judgeTxt = new FlxText(x + 28, y + 224, w - 56,
			'SICK: $sicks    GOOD: $goods\nBAD: $bads    SHIT: $shits', 20);
		judgeTxt.setFormat(Paths.font('vcr.ttf'), 20, 0xFFB8C7E0, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(judgeTxt);

		final rank = Highscore.getLetterRank(Math.round(acc * 10000) / 100, misses);
		var rankTxt = new FlxText(x, y + 292, w, 'RANK: $rank', 26);
		rankTxt.setFormat(Paths.font('vcr.ttf'), 26, isWinner ? 0xFFFFD84D : FlxColor.WHITE, FlxTextAlign.CENTER,
			FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(rankTxt);
	}

	function refreshActions():Void
	{
		for (i in 0...actionBgs.length)
		{
			final sel = (i == curAction);
			actionBgs[i].color = sel ? (i == 0 ? 0xFF1E8758 : 0xFF28558F) : 0xFFFFFFFF;
			actionBgs[i].alpha = sel ? 1.0 : 0.7;
			actionLabels[i].color = sel ? 0xFFFFE66D : FlxColor.WHITE;
		}
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (controls.UI_LEFT_P)
		{
			curAction = (curAction - 1 + actionBgs.length) % actionBgs.length;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshActions();
		}
		else if (controls.UI_RIGHT_P)
		{
			curAction = (curAction + 1) % actionBgs.length;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshActions();
		}

		if (controls.ACCEPT)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);
			switch (curAction)
			{
				case 0: // REMATCH!
					FreeplayState.localVersusMode = true;
					PlayState.localVersusMode = true;
					FlxG.switchState(PlayState.new);
				case 1: // CHANGE SONG
					FreeplayState.localVersusMode = true;
					PlayState.localVersusMode = true;
					FlxG.switchState(FreeplayState.new);
				default: // VS LOBBY
					FreeplayState.localVersusMode = true;
					PlayState.localVersusMode = true;
					FlxG.switchState(LocalVersusLobbyState.new);
			}
		}
		else if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.7);
			FreeplayState.localVersusMode = true;
			PlayState.localVersusMode = true;
			FlxG.switchState(LocalVersusLobbyState.new);
		}
	}

	function addCenteredText(text:String, y:Float, size:Int, color:FlxColor):FlxText
	{
		final label = new FlxText(0, y, FlxG.width, text, size);
		label.setFormat(Paths.font('vcr.ttf'), size, color, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		label.borderSize = 2;
		add(label);
		return label;
	}

	static function calcAccuracy(ratingSum:Float, hits:Int, misses:Int):Float
	{
		final total = hits + misses;
		if (total <= 0) return 0;
		return Math.max(0, Math.min(1, ratingSum / total));
	}

	static function formatAccuracy(value:Float):String
	{
		return '${Math.round(value * 10000) / 100}%';
	}
}
