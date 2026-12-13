package funkin.nx;

import flixel.FlxG;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * Shown on real Nintendo Switch hardware if the .nro is launched from the Album
 * (Library Applet mode, limited to ~350-440 MB RAM) instead of Title Override (Full Application RAM).
 */
class AppletGuardState extends FlxState
{
	var nextState:Class<FlxState>;
	var inputDelay:Float = 0.4;

	public function new(nextState:Class<FlxState>)
	{
		super();
		this.nextState = nextState;
	}

	override public function create():Void
	{
		super.create();

		bgColor = 0xFF0D0D14;

		var title = new FlxText(0, 120, FlxG.width - 120, 'APPLET MODE DETECTED');
		title.setFormat(Paths.font('vcr.ttf'), 46, 0xFFFF4455, CENTER, OUTLINE, FlxColor.BLACK);
		title.borderSize = 3;
		title.screenCenter(X);
		add(title);

		var body = new FlxText(0, 230, FlxG.width - 180,
			'VS Impostor: Legacy requires Full RAM (Application Mode).\n\n'
			+ 'Launching from the Album limits memory and may crash during songs.\n\n'
			+ 'To launch properly on your Switch:\n'
			+ 'Hold [R] while opening any installed game/app on the HOME Menu\n'
			+ 'to open the Homebrew Menu with full memory, then start ImpostorLegacy.\n\n'
			+ 'Press [+] or [B] to Exit to Homebrew Menu\n'
			+ 'Press [X] to Continue Anyway (Not Recommended)');
		body.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		body.borderSize = 2;
		body.screenCenter(X);
		add(body);
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (inputDelay > 0)
		{
			inputDelay -= elapsed;
			return;
		}

		if (NXControllerManager.justPressed(PLUS) || NXControllerManager.justPressed(B))
		{
			funkin.utils.WindowUtil.exit();
		}
		else if (NXControllerManager.justPressed(X))
		{
			FlxG.switchState(() -> Type.createInstance(nextState, []));
		}
	}
}
