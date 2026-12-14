package funkin.states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;
import funkin.backend.MusicBeatState;
import funkin.data.ClientPrefs;
import funkin.objects.menu.AmongControls;

/**
 * Clean, self-explanatory 2-Player Local Versus Lobby.
 * Shows exact Left (P2) vs Right (P1) chart sides, live controller status,
 * 2P Human vs CPU toggle, and win condition before entering song select.
 */
class LocalVersusLobbyState extends MusicBeatState
{
	public static var versusCpuMode:Bool = false;
	public static var winByAccuracy:Bool = false;

	var starBG:FlxBackdrop;
	var starFG:FlxBackdrop;

	var p2StatusBadge:FlxSprite;
	var p2StatusText:FlxText;
	var p2ControlsText:FlxText;
	var p2TitleText:FlxText;

	var modeValueText:FlxText;
	var ruleValueText:FlxText;
	var startHintText:FlxText;

	var curOption:Int = 0; // 0 = Start Song Select, 1 = Opponent Mode, 2 = Win Rule
	var rowBgs:Array<FlxSprite> = [];
	var rowLabels:Array<FlxText> = [];

	var lastP2Connected:Bool = false;
	var lastCpuMode:Bool = false;
	var lastWinRule:Bool = false;

	override function create():Void
	{
		super.create();

		FreeplayState.localVersusMode = true;
		PlayState.localVersusMode = true;

		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FunkinSound.playMusic(Paths.music('freakyMenu'), 0.7);

		// Space background matching MainMenu / Options
		var bg = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0B0E18);
		add(bg);

		starBG = new FlxBackdrop(Paths.image('menu/common/starBG'));
		starBG.velocity.x = -5;
		add(starBG);

		starFG = new FlxBackdrop(Paths.image('menu/common/starFG'));
		starFG.velocity.x = -11;
		add(starFG);

		// Top header bar
		var headerBar = new FlxSprite(0, 0).makeGraphic(FlxG.width, 96, 0xCC111626);
		add(headerBar);
		var headerAccent = new FlxSprite(0, 94).makeGraphic(FlxG.width, 3, 0xFF32D2F2);
		add(headerAccent);

		var title = new FlxText(0, 14, FlxG.width, 'LOCAL VERSUS MODE', 42);
		title.setFormat(Paths.font('vcr.ttf'), 42, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		title.borderSize = 2;
		add(title);

		var subtitle = new FlxText(0, 62, FlxG.width, 'HEAD-TO-HEAD RHYTHM DUEL  -  CHOOSE YOUR RULES & PICK ANY SONG', 17);
		subtitle.setFormat(Paths.font('vcr.ttf'), 17, 0xFFB8C7E0, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(subtitle);

		// Side-by-side Player Cards (Left = P2 / Dad side, Right = P1 / BF side — matches gameplay!)
		final cardW:Int = 540;
		final cardH:Int = 250;
		final cardY:Int = 122;
		final leftX:Int = 64;
		final rightX:Int = FlxG.width - 64 - cardW;

		// ---- LEFT CARD: PLAYER 2 (LEFT NOTES) ----
		var p2Border = new FlxSprite(leftX - 3, cardY - 3).makeGraphic(cardW + 6, cardH + 6, 0xFFFF4D5E);
		add(p2Border);
		var p2Bg = new FlxSprite(leftX, cardY).makeGraphic(cardW, cardH, 0xE6161B2C);
		add(p2Bg);

		var p2Header = new FlxSprite(leftX, cardY).makeGraphic(cardW, 46, 0xFF8C1D2C);
		add(p2Header);

		p2TitleText = new FlxText(leftX, cardY + 10, cardW, 'PLAYER 2  -  LEFT NOTES', 24);
		p2TitleText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p2TitleText);

		p2StatusBadge = new FlxSprite(leftX + 40, cardY + 64).makeGraphic(cardW - 80, 38, 0xFF2B344A);
		add(p2StatusBadge);

		p2StatusText = new FlxText(leftX + 40, cardY + 73, cardW - 80, '', 18);
		p2StatusText.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p2StatusText);

		p2ControlsText = new FlxText(leftX + 24, cardY + 118, cardW - 48, '', 17);
		p2ControlsText.setFormat(Paths.font('vcr.ttf'), 17, 0xFFD6E0F0, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p2ControlsText);

		// Center VS emblem
		var vsBadge = new FlxText(0, cardY + 92, FlxG.width, 'VS', 48);
		vsBadge.setFormat(Paths.font('vcr.ttf'), 48, 0xFFFFD84D, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		vsBadge.borderSize = 3;
		add(vsBadge);

		// ---- RIGHT CARD: PLAYER 1 (RIGHT NOTES) ----
		var p1Border = new FlxSprite(rightX - 3, cardY - 3).makeGraphic(cardW + 6, cardH + 6, 0xFF24D3EE);
		add(p1Border);
		var p1Bg = new FlxSprite(rightX, cardY).makeGraphic(cardW, cardH, 0xE6161B2C);
		add(p1Bg);

		var p1Header = new FlxSprite(rightX, cardY).makeGraphic(cardW, 46, 0xFF0E687A);
		add(p1Header);

		var p1Title = new FlxText(rightX, cardY + 10, cardW, 'PLAYER 1  -  RIGHT NOTES', 24);
		p1Title.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p1Title);

		var p1StatusBadge = new FlxSprite(rightX + 40, cardY + 64).makeGraphic(cardW - 80, 38, 0xFF1A6B42);
		add(p1StatusBadge);

		var p1StatusText = new FlxText(rightX + 40, cardY + 73, cardW - 80, 'READY  (CONTROLLER 1)', 18);
		p1StatusText.setFormat(Paths.font('vcr.ttf'), 18, 0xFF7CFFB2, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p1StatusText);

		var p1Controls = new FlxText(rightX + 24, cardY + 118, cardW - 48,
			#if switch
			'Plays the RIGHT (Boyfriend) chart.\nController 1 / Handheld / Sideways Joy-Con.\nBoth players share the stage live!'
			#else
			'Plays the RIGHT (Boyfriend) chart.\nUse your main keys (DFJK / WASD) or Gamepad 1.'
			#end,
			17);
		p1Controls.setFormat(Paths.font('vcr.ttf'), 17, 0xFFD6E0F0, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(p1Controls);

		// ---- INTERACTIVE MATCH OPTIONS PANEL ----
		final panelW:Int = 760;
		final panelX:Int = Std.int((FlxG.width - panelW) * 0.5);
		final panelY:Int = 398;

		final rowDefs = [
			{label: 'PICK SONG & START MATCH', hasVal: false},
			{label: 'OPPONENT (LEFT SIDE)', hasVal: true},
			{label: 'WIN CONDITION', hasVal: true}
		];

		for (i in 0...rowDefs.length)
		{
			final ry = panelY + i * 64;
			var rowBg = new FlxSprite(panelX, ry).makeGraphic(panelW, 52, 0xCC1A2136);
			add(rowBg);
			rowBgs.push(rowBg);

			var lbl = new FlxText(panelX + 24, ry + 14, rowDefs[i].hasVal ? 360 : panelW - 48, rowDefs[i].label, 22);
			lbl.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, rowDefs[i].hasVal ? FlxTextAlign.LEFT : FlxTextAlign.CENTER,
				FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			add(lbl);
			rowLabels.push(lbl);
		}

		modeValueText = new FlxText(panelX + 380, panelY + 64 + 14, panelW - 404, '', 22);
		modeValueText.setFormat(Paths.font('vcr.ttf'), 22, 0xFFFFD84D, FlxTextAlign.RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(modeValueText);

		ruleValueText = new FlxText(panelX + 380, panelY + 128 + 14, panelW - 404, '', 22);
		ruleValueText.setFormat(Paths.font('vcr.ttf'), 22, 0xFF7CE8FF, FlxTextAlign.RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(ruleValueText);

		startHintText = new FlxText(0, 602, FlxG.width, '', 18);
		startHintText.setFormat(Paths.font('vcr.ttf'), 18, 0xFFFFE066, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(startHintText);

		var bottomControls = new AmongControls([
			['arrow', 'select'],
			['enter', 'conf'],
			['esc', 'back']
		], false);
		add(bottomControls);

		#if switch
		// If P2 controller isn't connected on entry, keep Human selected if connected, else default cleanly
		lastP2Connected = !funkin.nx.NXControllerManager.isPlayerConnected(1);
		#end
		lastCpuMode = !versusCpuMode;
		lastWinRule = !winByAccuracy;

		refreshSelection();
		refreshDynamicStatus(true);
	}

	function isP2Connected():Bool
	{
		#if switch
		return funkin.nx.NXControllerManager.isPlayerConnected(1);
		#else
		return true;
		#end
	}

	function refreshSelection():Void
	{
		for (i in 0...rowBgs.length)
		{
			final selected = (i == curOption);
			rowBgs[i].color = selected ? (i == 0 ? 0xFF1E7E52 : 0xFF284878) : 0xFFFFFFFF;
			rowBgs[i].alpha = selected ? 0.96 : 0.72;
			rowLabels[i].color = selected ? 0xFFFFE66D : FlxColor.WHITE;
		}
	}

	function refreshDynamicStatus(force:Bool = false):Void
	{
		final p2Conn = isP2Connected();
		if (!force && p2Conn == lastP2Connected && versusCpuMode == lastCpuMode && winByAccuracy == lastWinRule)
			return;

		lastP2Connected = p2Conn;
		lastCpuMode = versusCpuMode;
		lastWinRule = winByAccuracy;

		if (versusCpuMode)
		{
			p2TitleText.text = 'CPU OPPONENT  -  LEFT NOTES';
			p2StatusBadge.color = 0xFF7A5616;
			p2StatusText.text = 'CPU ACTIVE  (SOLO VS BATTLE)';
			p2StatusText.color = 0xFFFFE66D;
			p2ControlsText.text = 'The CPU plays the LEFT chart head-to-head!\nBeat the CPU score & push the tug-of-war bar\nall the way to your side!';
			modeValueText.text = '< VS CPU (1P) >';
			startHintText.text = 'Ready! Press A to pick a song (X toggles 2P Human / VS CPU).';
		}
		else if (p2Conn)
		{
			p2TitleText.text = 'PLAYER 2  -  LEFT NOTES';
			p2StatusBadge.color = 0xFF1A6B42;
			p2StatusText.text = 'READY  (CONTROLLER 2 CONNECTED)';
			p2StatusText.color = 0xFF7CFFB2;
			p2ControlsText.text = 'Plays the LEFT (Opponent) chart.\nController 2 / Sideways Joy-Con ready!\nHead-to-head split scoring & live tug-of-war.';
			modeValueText.text = '< 2P HUMAN >';
			startHintText.text = 'Both players ready! Press A to choose a song.';
		}
		else
		{
			p2TitleText.text = 'PLAYER 2  -  LEFT NOTES';
			p2StatusBadge.color = 0xFF6B202A;
			p2StatusText.text = 'WAITING FOR CONTROLLER 2...';
			p2StatusText.color = 0xFFFF9EA8;
			p2ControlsText.text = 'Connect a 2nd controller or sideways Joy-Con\nin Switch Controllers menu, OR press X / Left-Right\nto switch to VS CPU mode!';
			modeValueText.text = '< 2P HUMAN >';
			startHintText.text = 'Connect Controller 2 for 2P, or press X to play VS CPU!';
		}

		ruleValueText.text = winByAccuracy ? '< HIGHEST ACCURACY >' : '< HIGHEST SCORE >';
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		refreshDynamicStatus(false);

		if (controls.UI_UP_P)
		{
			curOption = (curOption - 1 + rowBgs.length) % rowBgs.length;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshSelection();
		}
		else if (controls.UI_DOWN_P)
		{
			curOption = (curOption + 1) % rowBgs.length;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshSelection();
		}
		else if (controls.UI_LEFT_P || controls.UI_RIGHT_P)
		{
			if (curOption == 1)
			{
				versusCpuMode = !versusCpuMode;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
				refreshDynamicStatus(true);
			}
			else if (curOption == 2)
			{
				winByAccuracy = !winByAccuracy;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
				refreshDynamicStatus(true);
			}
		}

		#if switch
		if (funkin.nx.NXControllerManager.justPressed(X))
		{
			versusCpuMode = !versusCpuMode;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshDynamicStatus(true);
		}
		if (funkin.nx.NXControllerManager.justPressed(L) || funkin.nx.NXControllerManager.justPressed(R))
		{
			winByAccuracy = !winByAccuracy;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshDynamicStatus(true);
		}
		#else
		if (FlxG.keys.justPressed.TAB)
		{
			versusCpuMode = !versusCpuMode;
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
			refreshDynamicStatus(true);
		}
		#end

		if (controls.ACCEPT)
		{
			if (curOption == 1)
			{
				versusCpuMode = !versusCpuMode;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
				refreshDynamicStatus(true);
			}
			else if (curOption == 2)
			{
				winByAccuracy = !winByAccuracy;
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.5);
				refreshDynamicStatus(true);
			}
			else
			{
				if (!versusCpuMode && !isP2Connected())
				{
					// Auto-prompt clearly instead of silently failing
					FlxG.sound.play(Paths.sound('cancelMenu'), 0.7);
					startHintText.text = 'No Controller 2 detected! Press X to switch to VS CPU or connect P2.';
					return;
				}
				FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);
				FreeplayState.localVersusMode = true;
				PlayState.localVersusMode = true;
				FlxG.switchState(FreeplayState.new);
			}
		}
		else if (controls.BACK)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.7);
			FreeplayState.localVersusMode = false;
			PlayState.localVersusMode = false;
			FlxG.switchState(MainMenuState.new);
		}
	}
}
