package funkin.nx;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.input.Controls.Action;

#if switch
import cpp.Pointer;
import cpp.UInt64;
import flixel.nx.FlxJoyCon.FlxJoyConType;
import flixel.nx.FlxJoyConVibration;
import switchLib.Result;
import switchLib.runtime.Pad;
import switchLib.services.Hid;
#end

enum abstract NXButton(Int) from Int to Int
{
	var A = 0;
	var B = 1;
	var X = 2;
	var Y = 3;
	var STICK_L = 4;
	var STICK_R = 5;
	var L = 6;
	var R = 7;
	var ZL = 8;
	var ZR = 9;
	var PLUS = 10;
	var MINUS = 11;
	var LEFT = 12;
	var UP = 13;
	var RIGHT = 14;
	var DOWN = 15;
	var STICK_L_LEFT = 16;
	var STICK_L_UP = 17;
	var STICK_L_RIGHT = 18;
	var STICK_L_DOWN = 19;
	var STICK_R_LEFT = 20;
	var STICK_R_UP = 21;
	var STICK_R_RIGHT = 22;
	var STICK_R_DOWN = 23;
	var LEFT_SL = 24;
	var LEFT_SR = 25;
	var RIGHT_SL = 26;
	var RIGHT_SR = 27;
	var ANY_SL = 28;
	var ANY_SR = 29;
}

typedef NXTouchPoint =
{
	var id:Int;
	var x:Float;
	var y:Float;
}

/**
 * Full Nintendo Switch controller, Joy-Con, Pro Controller, HD Rumble, and Touchscreen manager.
 * Runs as a Flixel plugin so every state/substate automatically gets fresh libnx HID state each frame.
 */
#if switch
@:headerCode('
#include <switch.h>
')
#end
class NXControllerManager extends FlxBasic
{
	public static var instance(default, null):Null<NXControllerManager> = null;
	static var noteButtonCache:Array<Array<Array<NXButton>>> = [[[], [], [], []], [[], [], [], []]];
	static var noteButtonBindRefs:Array<Null<Array<FlxGamepadInputID>>> = [null, null, null, null];
	static var noteButtonBindValues:Array<Array<FlxGamepadInputID>> = [[], [], [], []];
	static var noteButtonCachePreset:String = '';
	static var noteButtonCacheReady:Bool = false;

	public static var stickLX(default, null):Float = 0;
	public static var stickLY(default, null):Float = 0;
	public static var stickRX(default, null):Float = 0;
	public static var stickRY(default, null):Float = 0;

	// Touchscreen state (in 1280x720 game coordinates)
	public static var touchPressed(default, null):Bool = false;
	public static var touchJustPressed(default, null):Bool = false;
	public static var touchJustReleased(default, null):Bool = false;
	public static var touchX(default, null):Float = 0;
	public static var touchY(default, null):Float = 0;
	public static var touches(default, null):Array<NXTouchPoint> = [];

	// 4-lane handheld touch state for PlayState rhythm lanes (0..3)
	public static var touchLanePressed(default, null):Array<Bool> = [false, false, false, false];
	public static var touchLaneJustPressed(default, null):Array<Bool> = [false, false, false, false];
	public static var touchLaneJustReleased(default, null):Array<Bool> = [false, false, false, false];

	// Joy-Con shell colors (for theming accents)
	public static var leftJoyConColor(default, null):FlxColor = 0xFF0AB9E6;
	public static var rightJoyConColor(default, null):FlxColor = 0xFFFF3C28;

	#if switch
	@:unreflective
	var _pad:PadState;
	@:unreflective
	var _player2Pad:PadState;
	@:unreflective
	var _touchState:HidTouchScreenState;
	var _vibration:Null<FlxJoyConVibration> = null;
	var _downMask:Int = 0;
	var _heldMask:Int = 0;
	var _upMask:Int = 0;
	var _player2DownMask:Int = 0;
	var _player2HeldMask:Int = 0;
	var _player2UpMask:Int = 0;
	var _player2Connected:Bool = false;
	var _isHandheld:Bool = false;
	var _isSingleJoyCon:Bool = false;
	var _player2IsSingleJoyCon:Bool = false;
	var _colorTimer:Float = 0;
	var _prevTouchPressed:Bool = false;
	var _prevLanePressed:Array<Bool> = [false, false, false, false];
	var _touchPool:Array<NXTouchPoint> = [for (_ in 0...8) {id: 0, x: 0.0, y: 0.0}];
	var _lastRumbleHitTime:Float = 0;
	var _rumbleMutex:cpp.vm.Mutex = new cpp.vm.Mutex();
	var _rumbleRunning:Bool = false;
	var _rumblePending:Bool = false;
	var _rumblePendingBoth:Bool = false;
	var _rumblePendingJoy:Int = 0;
	var _rumblePendingDur:Float = 0;
	var _rumblePendingAL:Float = 0;
	var _rumblePendingFL:Float = 160.0;
	var _rumblePendingAH:Float = 0;
	var _rumblePendingFH:Float = 320.0;
	var _rumblePendingHandheld:Bool = false;
	static var _tauntButtonsCache:Array<NXButton> = [];
	static var _tauntCacheDirty:Bool = true;
	static var _tauntCacheSingle:Bool = false;
	static var _rumbleWorkerData:flixel.nx.FlxJoyConVibration.FlxJoyConVibrationData = {
		joycon: FlxJoyConType.LEFT,
		duration: 0.035,
		amplitude_low: 0.12,
		frequency_low: 160.0,
		amplitude_high: 0.20,
		frequency_high: 320.0
	};
	#end

	public static function init():Void
	{
		if (instance == null)
		{
			instance = new NXControllerManager();
			FlxG.plugins.addPlugin(instance);
		}
	}

	public function new()
	{
		super();
		visible = false;

		#if switch
		// Enable Handheld, Dual Joy-Con, Pro Controller, AND Single Joy-Con (Left or Right)!
		untyped __cpp__('padConfigureInput(2, HidNpadStyleSet_NpadStandard | HidNpadStyleTag_NpadJoyLeft | HidNpadStyleTag_NpadJoyRight)');
		_pad = new PadState();
		Pad.padInitializeDefault(Pointer.addressOf(_pad));
		_player2Pad = new PadState();
		untyped __cpp__('padInitialize(&{0}, HidNpadIdType_No2)', _player2Pad);

		Hid.hidInitializeTouchScreen();
		_touchState = new HidTouchScreenState();

		try
		{
			_vibration = new FlxJoyConVibration();
			startRumbleThread();
		}
		catch (e:Dynamic)
		{
			_vibration = null;
		}

		refreshJoyConColors();
		#end
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		#if switch
		Pad.padUpdate(Pointer.addressOf(_pad));

		_downMask = Pad.padGetButtonsDown(Pointer.addressOf(_pad)).toInt();
		_heldMask = Pad.padGetButtons(Pointer.addressOf(_pad)).toInt();
		_upMask = Pad.padGetButtonsUp(Pointer.addressOf(_pad)).toInt();
		final wantPlayer2 = funkin.states.PlayState.localVersusMode || funkin.states.FreeplayState.localVersusMode;
		if (wantPlayer2)
		{
			Pad.padUpdate(Pointer.addressOf(_player2Pad));
			_player2DownMask = Pad.padGetButtonsDown(Pointer.addressOf(_player2Pad)).toInt();
			_player2HeldMask = Pad.padGetButtons(Pointer.addressOf(_player2Pad)).toInt();
			_player2UpMask = Pad.padGetButtonsUp(Pointer.addressOf(_player2Pad)).toInt();
			var player2Connected:Bool = false;
			untyped __cpp__('{0} = padIsConnected(&{1})', player2Connected, _player2Pad);
			_player2Connected = player2Connected;
			var player2StyleBits:Int = 0;
			untyped __cpp__('{0} = (int)padGetStyleSet(&{1})', player2StyleBits, _player2Pad);
			_player2IsSingleJoyCon = (player2StyleBits == untyped __cpp__('HidNpadStyleTag_NpadJoyLeft')
				|| player2StyleBits == untyped __cpp__('HidNpadStyleTag_NpadJoyRight'));
		}
		else
		{
			_player2DownMask = 0;
			_player2HeldMask = 0;
			_player2UpMask = 0;
			_player2Connected = false;
			_player2IsSingleJoyCon = false;
		}

		_isHandheld = Pad.padIsHandheld(Pointer.addressOf(_pad));

		var styleBits:Int = 0;
		untyped __cpp__('{0} = (int)padGetStyleSet(&{1})', styleBits, _pad);
		_isSingleJoyCon = (styleBits == untyped __cpp__('HidNpadStyleTag_NpadJoyLeft')
			|| styleBits == untyped __cpp__('HidNpadStyleTag_NpadJoyRight'));

		final sL = Pad.padGetStickPos(Pointer.addressOf(_pad), 0);
		final sR = Pad.padGetStickPos(Pointer.addressOf(_pad), 1);
		final dz = ClientPrefs.switchStickDeadzone;
		stickLX = applyDeadzone(sL.x / Hid.JOYSTICK_MAX, dz);
		stickLY = applyDeadzone(-sL.y / Hid.JOYSTICK_MAX, dz); // Invert Y so down is +1 (Flixel screen coords)
		stickRX = applyDeadzone(sR.x / Hid.JOYSTICK_MAX, dz);
		stickRY = applyDeadzone(-sR.y / Hid.JOYSTICK_MAX, dz);

		_rumblePendingHandheld = _isHandheld;

		_colorTimer += elapsed;
		if (_colorTimer >= 2.0)
		{
			_colorTimer = 0;
			refreshJoyConColors();
		}

		updateTouchScreen();
		#end
	}

	#if switch
	static inline function applyDeadzone(v:Float, dz:Float = 0.18):Float
	{
		if (Math.abs(v) < dz) return 0.0;
		return v;
	}

	function refreshJoyConColors():Void
	{
		final leftCol = new HidNpadControllerColor();
		final rightCol = new HidNpadControllerColor();
		final npadId = _isHandheld ? HidNpadIdType.HidNpadIdType_Handheld : HidNpadIdType.HidNpadIdType_No1;
		final rc = Hid.hidGetNpadControllerColorSplit(npadId, Pointer.addressOf(leftCol), Pointer.addressOf(rightCol));
		if (Result.R_SUCCEEDED(rc))
		{
			leftJoyConColor = FlxColor.fromRGB((leftCol.main >> 0) & 0xFF, (leftCol.main >> 8) & 0xFF, (leftCol.main >> 16) & 0xFF, 255);
			rightJoyConColor = FlxColor.fromRGB((rightCol.main >> 0) & 0xFF, (rightCol.main >> 8) & 0xFF, (rightCol.main >> 16) & 0xFF, 255);
		}
	}

	function updateTouchScreen():Void
	{
		touches.resize(0);
		for (i in 0...4) touchLanePressed[i] = false;

		var count:Int = 0;
		final got = Hid.hidGetTouchScreenStates(Pointer.addressOf(_touchState), 1);
		if (got > 0) count = _touchState.count;
		var gameTouchCount = 0;

		if (count > 0)
		{
			final maxT = count > 8 ? 8 : count;
			for (i in 0...maxT)
			{
				var tx:Int = 0;
				var ty:Int = 0;
				var tid:Int = 0;
				untyped __cpp__('{0} = {3}.touches[{4}].x; {1} = {3}.touches[{4}].y; {2} = {3}.touches[{4}].finger_id;', tx, ty, tid, _touchState, i);

				// Switch touchscreen is natively 1280x720; scale cleanly to FlxG.width x FlxG.height
				final gx:Float = (tx / 1280.0) * FlxG.width;
				final gy:Float = (ty / 720.0) * FlxG.height;
				final pt = _touchPool[i];
				pt.id = tid;
				pt.x = gx;
				pt.y = gy;
				touches.push(pt);

				if (!ClientPrefs.switchTouchControls || SwitchPerfOverlay.containsPoint(gx, gy)) continue;
				if (gameTouchCount == 0)
				{
					touchX = gx;
					touchY = gy;
				}
				gameTouchCount++;

				// 4 vertical lanes across the screen for handheld touch play
				final lane:Int = Std.int(FlxMath.bound(Math.floor((gx / FlxG.width) * 4), 0, 3));
				touchLanePressed[lane] = true;
			}
		}

		touchPressed = gameTouchCount > 0;
		touchJustPressed = touchPressed && !_prevTouchPressed;
		touchJustReleased = !touchPressed && _prevTouchPressed;
		_prevTouchPressed = touchPressed;

		for (i in 0...4)
		{
			final cur = touchLanePressed[i];
			final prev = _prevLanePressed[i];
			touchLaneJustPressed[i] = cur && !prev;
			touchLaneJustReleased[i] = !cur && prev;
			_prevLanePressed[i] = cur;
		}
	}

	static function buttonToMask(btn:NXButton):Int
	{
		return switch (btn)
		{
			case A: HidNpadButton.HidNpadButton_A;
			case B: HidNpadButton.HidNpadButton_B;
			case X: HidNpadButton.HidNpadButton_X;
			case Y: HidNpadButton.HidNpadButton_Y;
			case STICK_L: HidNpadButton.HidNpadButton_StickL;
			case STICK_R: HidNpadButton.HidNpadButton_StickR;
			case L: HidNpadButton.HidNpadButton_L;
			case R: HidNpadButton.HidNpadButton_R;
			case ZL: HidNpadButton.HidNpadButton_ZL;
			case ZR: HidNpadButton.HidNpadButton_ZR;
			case PLUS: HidNpadButton.HidNpadButton_Plus;
			case MINUS: HidNpadButton.HidNpadButton_Minus;
			case LEFT: HidNpadButton.HidNpadButton_Left;
			case UP: HidNpadButton.HidNpadButton_Up;
			case RIGHT: HidNpadButton.HidNpadButton_Right;
			case DOWN: HidNpadButton.HidNpadButton_Down;
			case STICK_L_LEFT: HidNpadButton.HidNpadButton_StickLLeft;
			case STICK_L_UP: HidNpadButton.HidNpadButton_StickLUp;
			case STICK_L_RIGHT: HidNpadButton.HidNpadButton_StickLRight;
			case STICK_L_DOWN: HidNpadButton.HidNpadButton_StickLDown;
			case STICK_R_LEFT: HidNpadButton.HidNpadButton_StickRLeft;
			case STICK_R_UP: HidNpadButton.HidNpadButton_StickRUp;
			case STICK_R_RIGHT: HidNpadButton.HidNpadButton_StickRRight;
			case STICK_R_DOWN: HidNpadButton.HidNpadButton_StickRDown;
			case LEFT_SL: untyped __cpp__('HidNpadButton_LeftSL');
			case LEFT_SR: untyped __cpp__('HidNpadButton_LeftSR');
			case RIGHT_SL: untyped __cpp__('HidNpadButton_RightSL');
			case RIGHT_SR: untyped __cpp__('HidNpadButton_RightSR');
			case ANY_SL: untyped __cpp__('HidNpadButton_AnySL');
			case ANY_SR: untyped __cpp__('HidNpadButton_AnySR');
			default: 0;
		};
	}
	#end

	public static inline function justPressed(btn:NXButton):Bool
	{
		#if switch
		return instance != null && (instance._downMask & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function justPressedForPlayer(player:Int, btn:NXButton):Bool
	{
		#if switch
		if (instance == null) return false;
		return ((player == 1 ? instance._player2DownMask : instance._downMask) & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function pressed(btn:NXButton):Bool
	{
		#if switch
		return instance != null && (instance._heldMask & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function pressedForPlayer(player:Int, btn:NXButton):Bool
	{
		#if switch
		if (instance == null) return false;
		return ((player == 1 ? instance._player2HeldMask : instance._heldMask) & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function justReleased(btn:NXButton):Bool
	{
		#if switch
		return instance != null && (instance._upMask & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function justReleasedForPlayer(player:Int, btn:NXButton):Bool
	{
		#if switch
		if (instance == null) return false;
		return ((player == 1 ? instance._player2UpMask : instance._upMask) & buttonToMask(btn)) != 0;
		#else
		return false;
		#end
	}

	public static inline function anyJustPressed():Bool
	{
		#if switch
		return instance != null && (instance._downMask != 0 || touchJustPressed);
		#else
		return false;
		#end
	}

	public static inline function isHandheld():Bool
	{
		#if switch
		return instance != null && instance._isHandheld;
		#else
		return false;
		#end
	}

	public static inline function isSingleJoyCon():Bool
	{
		#if switch
		return instance != null && instance._isSingleJoyCon;
		#else
		return false;
		#end
	}

	public static inline function isSingleJoyConForPlayer(player:Int):Bool
	{
		#if switch
		if (instance == null) return false;
		return player == 1 ? instance._player2IsSingleJoyCon : instance._isSingleJoyCon;
		#else
		return false;
		#end
	}

	public static inline function isPlayerConnected(player:Int):Bool
	{
		#if switch
		return player == 1 && instance != null && instance._player2Connected;
		#else
		return false;
		#end
	}

	/**
	 * Maps a FlxGamepadInputID (from ClientPrefs.gamepadBinds) to our libnx NXButton.
	 * Uses Nintendo Switch face button layout (A=East, B=South, X=North, Y=West).
	 */
	public static function flxIdToNXButton(id:FlxGamepadInputID):Null<NXButton>
	{
		return switch (id)
		{
			case A: NXButton.A;
			case B: NXButton.B;
			case X: NXButton.X;
			case Y: NXButton.Y;
			case DPAD_LEFT: NXButton.LEFT;
			case DPAD_DOWN: NXButton.DOWN;
			case DPAD_UP: NXButton.UP;
			case DPAD_RIGHT: NXButton.RIGHT;
			case LEFT_SHOULDER: NXButton.L;
			case RIGHT_SHOULDER: NXButton.R;
			case LEFT_TRIGGER | LEFT_TRIGGER_BUTTON: NXButton.ZL;
			case RIGHT_TRIGGER | RIGHT_TRIGGER_BUTTON: NXButton.ZR;
			case START: NXButton.PLUS;
			case BACK | GUIDE: NXButton.MINUS;
			case LEFT_STICK_CLICK: NXButton.STICK_L;
			case RIGHT_STICK_CLICK: NXButton.STICK_R;
			case LEFT_STICK_DIGITAL_LEFT: NXButton.STICK_L_LEFT;
			case LEFT_STICK_DIGITAL_DOWN: NXButton.STICK_L_DOWN;
			case LEFT_STICK_DIGITAL_UP: NXButton.STICK_L_UP;
			case LEFT_STICK_DIGITAL_RIGHT: NXButton.STICK_L_RIGHT;
			case RIGHT_STICK_DIGITAL_LEFT: NXButton.STICK_R_LEFT;
			case RIGHT_STICK_DIGITAL_DOWN: NXButton.STICK_R_DOWN;
			case RIGHT_STICK_DIGITAL_UP: NXButton.STICK_R_UP;
			case RIGHT_STICK_DIGITAL_RIGHT: NXButton.STICK_R_RIGHT;
			default: null;
		};
	}

	/**
	 * Returns the active Switch buttons for a 4K note direction (0=Left, 1=Down, 2=Up, 3=Right)
	 * respecting both ClientPrefs.gamepadBinds and Switch control presets / Single Joy-Con mode.
	 */
	public static function invalidateButtonCache():Void
	{
		#if switch
		noteButtonCacheReady = false;
		_tauntCacheDirty = true;
		#end
	}

	public static function getNoteButtons(noteData:Int, player:Int = 0):Array<NXButton>
	{
		#if switch
		if (noteData < 0 || noteData > 3) return [];
		if (!noteButtonCacheReady || ClientPrefs.switchControlPreset != noteButtonCachePreset) refreshNoteButtonCache();
		return noteButtonCache[player == 1 ? 1 : 0][noteData];
		#else
		return [];
		#end
	}

	#if switch
	static function refreshNoteButtonCache():Void
	{
		final preset = ClientPrefs.switchControlPreset;
		var refresh = !noteButtonCacheReady || preset != noteButtonCachePreset;

		for (noteData in 0...4)
		{
			final action:Action = switch (noteData)
			{
				case 0: Action.NOTE_LEFT;
				case 1: Action.NOTE_DOWN;
				case 2: Action.NOTE_UP;
				default: Action.NOTE_RIGHT;
			};
			final binds = ClientPrefs.gamepadBinds.get(action);
			final snapshot = noteButtonBindValues[noteData];
			if (binds != noteButtonBindRefs[noteData] || (binds == null ? 0 : binds.length) != snapshot.length)
			{
				refresh = true;
			}
			else if (binds != null)
			{
				for (i in 0...binds.length)
					if (binds[i] != snapshot[i]) refresh = true;
			}
		}

		if (!refresh) return;

		for (player in 0...2)
		{
			for (noteData in 0...4)
			{
				noteButtonCache[player][noteData] = buildNoteButtons(noteData, preset == 'Single Joy-Con');
			}
		}

		for (noteData in 0...4)
		{
			final action:Action = switch (noteData)
			{
				case 0: Action.NOTE_LEFT;
				case 1: Action.NOTE_DOWN;
				case 2: Action.NOTE_UP;
				default: Action.NOTE_RIGHT;
			};
			final binds = ClientPrefs.gamepadBinds.get(action);
			noteButtonBindRefs[noteData] = binds;
			noteButtonBindValues[noteData] = binds == null ? [] : binds.copy();
		}

		noteButtonCachePreset = preset;
		noteButtonCacheReady = true;
	}

	static function buildNoteButtons(noteData:Int, singleJoyCon:Bool):Array<NXButton>
	{
		final stickBtn:NXButton = switch (noteData)
		{
			case 0: STICK_L_LEFT;
			case 1: STICK_L_DOWN;
			case 2: STICK_L_UP;
			default: STICK_L_RIGHT;
		};
		if (singleJoyCon)
		{
			final arr:Array<NXButton> = switch (noteData)
			{
				case 0: [LEFT, Y];
				case 1: [DOWN, B];
				case 2: [UP, X];
				case 3: [RIGHT, A];
				default: [];
			};
			if (ClientPrefs.switchStickNotes && !arr.contains(stickBtn)) arr.push(stickBtn);
			return arr;
		}

		final action:Action = switch (noteData)
		{
			case 0: Action.NOTE_LEFT;
			case 1: Action.NOTE_DOWN;
			case 2: Action.NOTE_UP;
			default: Action.NOTE_RIGHT;
		};
		final out:Array<NXButton> = [];
		final binds = ClientPrefs.gamepadBinds.get(action);
		if (binds != null)
		{
			for (bid in binds)
			{
				if (bid == FlxGamepadInputID.NONE) continue;
				final mapped = flxIdToNXButton(bid);
				if (mapped != null && !out.contains(mapped)) out.push(mapped);
			}
		}
		if (out.length == 0)
		{
			switch (noteData)
			{
				case 0: out.push(LEFT); out.push(ZL);
				case 1: out.push(DOWN); out.push(Y);
				case 2: out.push(UP); out.push(X);
				case 3: out.push(RIGHT); out.push(A);
				default:
			}
		}
		if (ClientPrefs.switchStickNotes && !out.contains(stickBtn)) out.push(stickBtn);
		return out;
	}
	#end

	public static function checkActionForPlayer(action:Action, player:Int):Bool
	{
		#if switch
		if (player == 0) return checkAction(action);
		if (player != 1 || instance == null) return false;
		return switch (action)
		{
			case NOTE_LEFT: checkAnyForPlayer(getNoteButtons(0, player), 0, player);
			case NOTE_DOWN: checkAnyForPlayer(getNoteButtons(1, player), 0, player);
			case NOTE_UP: checkAnyForPlayer(getNoteButtons(2, player), 0, player);
			case NOTE_RIGHT: checkAnyForPlayer(getNoteButtons(3, player), 0, player);
			case NOTE_LEFT_P: checkAnyForPlayer(getNoteButtons(0, player), 1, player);
			case NOTE_DOWN_P: checkAnyForPlayer(getNoteButtons(1, player), 1, player);
			case NOTE_UP_P: checkAnyForPlayer(getNoteButtons(2, player), 1, player);
			case NOTE_RIGHT_P: checkAnyForPlayer(getNoteButtons(3, player), 1, player);
			case NOTE_LEFT_R: checkAnyForPlayer(getNoteButtons(0, player), 2, player);
			case NOTE_DOWN_R: checkAnyForPlayer(getNoteButtons(1, player), 2, player);
			case NOTE_UP_R: checkAnyForPlayer(getNoteButtons(2, player), 2, player);
			case NOTE_RIGHT_R: checkAnyForPlayer(getNoteButtons(3, player), 2, player);
			default: false;
		};
		#else
		return false;
		#end
	}

	public static function applyPreset(presetName:String):Void
	{
		ClientPrefs.switchControlPreset = presetName;
		switch (presetName)
		{
			case 'Shoulder Pro':
				ClientPrefs.gamepadBinds.set(Action.NOTE_LEFT, [LEFT_TRIGGER, DPAD_LEFT]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_DOWN, [LEFT_SHOULDER, DPAD_DOWN]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_UP, [RIGHT_SHOULDER, DPAD_UP]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_RIGHT, [RIGHT_TRIGGER, DPAD_RIGHT]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_TAUNT, [X, Y]);
			case 'Single Joy-Con':
				ClientPrefs.gamepadBinds.set(Action.NOTE_LEFT, [DPAD_LEFT, Y]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_DOWN, [DPAD_DOWN, B]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_UP, [DPAD_UP, X]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_RIGHT, [DPAD_RIGHT, A]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_TAUNT, [LEFT_SHOULDER, RIGHT_SHOULDER]);
			default: // 'Split Classic'
				ClientPrefs.gamepadBinds.set(Action.NOTE_LEFT, [DPAD_LEFT, Y]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_DOWN, [DPAD_DOWN, B]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_UP, [DPAD_UP, X]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_RIGHT, [DPAD_RIGHT, A]);
				ClientPrefs.gamepadBinds.set(Action.NOTE_TAUNT, [LEFT_SHOULDER, RIGHT_SHOULDER]);
		}
		if (funkin.input.Controls.instance != null)
		{
			funkin.input.Controls.instance.removeGamepad();
			for (id in 0...FlxG.gamepads.numActiveGamepads)
			{
				if (FlxG.gamepads.getByID(id) != null) funkin.input.Controls.instance.addDefaultGamepad(id);
			}
		}
		invalidateButtonCache();
	}

	/**
	 * Checks any Controls.Action against libnx HID state (used by Controls.hx on Switch).
	 */
	public static function checkAction(action:Action):Bool
	{
		#if switch
		if (instance == null) return false;
		return switch (action)
		{
			case UI_UP: pressed(UP) || pressed(STICK_L_UP) || pressed(STICK_R_UP);
			case UI_DOWN: pressed(DOWN) || pressed(STICK_L_DOWN) || pressed(STICK_R_DOWN);
			case UI_LEFT: pressed(LEFT) || pressed(STICK_L_LEFT) || pressed(STICK_R_LEFT);
			case UI_RIGHT: pressed(RIGHT) || pressed(STICK_L_RIGHT) || pressed(STICK_R_RIGHT);
			case UI_UP_P: justPressed(UP) || justPressed(STICK_L_UP) || justPressed(STICK_R_UP);
			case UI_DOWN_P: justPressed(DOWN) || justPressed(STICK_L_DOWN) || justPressed(STICK_R_DOWN);
			case UI_LEFT_P: justPressed(LEFT) || justPressed(STICK_L_LEFT) || justPressed(STICK_R_LEFT);
			case UI_RIGHT_P: justPressed(RIGHT) || justPressed(STICK_L_RIGHT) || justPressed(STICK_R_RIGHT);
			case UI_UP_R: justReleased(UP) || justReleased(STICK_L_UP) || justReleased(STICK_R_UP);
			case UI_DOWN_R: justReleased(DOWN) || justReleased(STICK_L_DOWN) || justReleased(STICK_R_DOWN);
			case UI_LEFT_R: justReleased(LEFT) || justReleased(STICK_L_LEFT) || justReleased(STICK_R_LEFT);
			case UI_RIGHT_R: justReleased(RIGHT) || justReleased(STICK_L_RIGHT) || justReleased(STICK_R_RIGHT);

			case NOTE_LEFT: checkAny(getNoteButtons(0), 0) || touchLanePressed[0];
			case NOTE_DOWN: checkAny(getNoteButtons(1), 0) || touchLanePressed[1];
			case NOTE_UP: checkAny(getNoteButtons(2), 0) || touchLanePressed[2];
			case NOTE_RIGHT: checkAny(getNoteButtons(3), 0) || touchLanePressed[3];
			case NOTE_LEFT_P: checkAny(getNoteButtons(0), 1) || touchLaneJustPressed[0];
			case NOTE_DOWN_P: checkAny(getNoteButtons(1), 1) || touchLaneJustPressed[1];
			case NOTE_UP_P: checkAny(getNoteButtons(2), 1) || touchLaneJustPressed[2];
			case NOTE_RIGHT_P: checkAny(getNoteButtons(3), 1) || touchLaneJustPressed[3];
			case NOTE_LEFT_R: checkAny(getNoteButtons(0), 2) || touchLaneJustReleased[0];
			case NOTE_DOWN_R: checkAny(getNoteButtons(1), 2) || touchLaneJustReleased[1];
			case NOTE_UP_R: checkAny(getNoteButtons(2), 2) || touchLaneJustReleased[2];
			case NOTE_RIGHT_R: checkAny(getNoteButtons(3), 2) || touchLaneJustReleased[3];

			case NOTE_TAUNT: checkTaunt(0);
			case NOTE_TAUNT_P: checkTaunt(1);
			case NOTE_TAUNT_R: checkTaunt(2);

			case ACCEPT: justPressed(A) || justPressed(ANY_SR);
			case BACK: justPressed(B) || justPressed(ANY_SL);
			case PAUSE: justPressed(PLUS) || (isSingleJoyCon() && (justPressed(STICK_L) || justPressed(STICK_R)));
			case RESET: justPressed(MINUS);
			default: false;
		};
		#else
		return false;
		#end
	}

	#if switch
	static function checkAny(btns:Array<NXButton>, mode:Int):Bool
	{
		for (b in btns)
		{
			if (mode == 0 && pressed(b)) return true;
			if (mode == 1 && justPressed(b)) return true;
			if (mode == 2 && justReleased(b)) return true;
		}
		return false;
	}

	static function checkAnyForPlayer(btns:Array<NXButton>, mode:Int, player:Int):Bool
	{
		for (b in btns)
		{
			if (mode == 0 && pressedForPlayer(player, b)) return true;
			if (mode == 1 && justPressedForPlayer(player, b)) return true;
			if (mode == 2 && justReleasedForPlayer(player, b)) return true;
		}
		return false;
	}

	static function checkTaunt(mode:Int):Bool
	{
		final single = isSingleJoyCon();
		if (_tauntCacheDirty || _tauntCacheSingle != single)
		{
			_tauntButtonsCache.resize(0);
			final binds = ClientPrefs.gamepadBinds.get(Action.NOTE_TAUNT);
			if (binds != null)
			{
				for (bid in binds)
				{
					if (bid == FlxGamepadInputID.NONE) continue;
					final mapped = flxIdToNXButton(bid);
					if (mapped != null) _tauntButtonsCache.push(mapped);
				}
			}
			if (single)
			{
				_tauntButtonsCache.push(ANY_SL);
				_tauntButtonsCache.push(ANY_SR);
			}
			else if (_tauntButtonsCache.length == 0)
			{
				_tauntButtonsCache.push(L);
				_tauntButtonsCache.push(R);
			}
			_tauntCacheSingle = single;
			_tauntCacheDirty = false;
		}
		return checkAny(_tauntButtonsCache, mode);
	}
	#end

	/**
	 * Checks if the first touch point overlaps a Flixel object on the given camera.
	 */
	public static function touchOverlaps(obj:FlxObject, ?cam:FlxCamera):Bool
	{
		#if switch
		if (!touchPressed || obj == null || !obj.visible || !obj.exists) return false;
		final c = cam != null ? cam : FlxG.camera;
		if (c == null) return false;
		final worldX = (touchX - c.x) / c.zoom + c.scroll.x;
		final worldY = (touchY - c.y) / c.zoom + c.scroll.y;
		final pt = FlxPoint.weak(worldX, worldY);
		return obj.overlapsPoint(pt, false, c);
		#else
		return false;
		#end
	}

	/**
	 * Returns first just-pressed FlxGamepadInputID for ControlsSubState rebinding on Switch.
	 */
	public static function firstJustPressedFlxID():Int
	{
		#if switch
		if (justPressed(A)) return FlxGamepadInputID.A;
		if (justPressed(B)) return FlxGamepadInputID.B;
		if (justPressed(X)) return FlxGamepadInputID.X;
		if (justPressed(Y)) return FlxGamepadInputID.Y;
		if (justPressed(LEFT)) return FlxGamepadInputID.DPAD_LEFT;
		if (justPressed(DOWN)) return FlxGamepadInputID.DPAD_DOWN;
		if (justPressed(UP)) return FlxGamepadInputID.DPAD_UP;
		if (justPressed(RIGHT)) return FlxGamepadInputID.DPAD_RIGHT;
		if (justPressed(L)) return FlxGamepadInputID.LEFT_SHOULDER;
		if (justPressed(R)) return FlxGamepadInputID.RIGHT_SHOULDER;
		if (justPressed(ZL)) return FlxGamepadInputID.LEFT_TRIGGER;
		if (justPressed(ZR)) return FlxGamepadInputID.RIGHT_TRIGGER;
		if (justPressed(STICK_L)) return FlxGamepadInputID.LEFT_STICK_CLICK;
		if (justPressed(STICK_R)) return FlxGamepadInputID.RIGHT_STICK_CLICK;
		if (justPressed(PLUS)) return FlxGamepadInputID.START;
		if (justPressed(MINUS)) return FlxGamepadInputID.BACK;
		#end
		return -1;
	}

	// ---- HD Rumble Helpers (offloaded to background thread to avoid main-thread HID IPC stalls) ----

	#if switch
	function startRumbleThread():Void
	{
		if (_rumbleRunning || _vibration == null) return;
		_rumbleRunning = true;
		cpp.vm.Thread.create(function()
		{
			var lastTime = haxe.Timer.stamp();
			while (_rumbleRunning)
			{
				Sys.sleep(0.012);
				final now = haxe.Timer.stamp();
				var dt = now - lastTime;
				lastTime = now;
				if (dt > 0.1) dt = 0.1;

				var hasCmd = false;
				var both = false;
				var joy = 0;
				var dur = 0.0;
				var al = 0.0;
				var fl = 160.0;
				var ah = 0.0;
				var fh = 320.0;
				final hh = _rumblePendingHandheld;

				_rumbleMutex.acquire();
				if (_rumblePending)
				{
					hasCmd = true;
					both = _rumblePendingBoth;
					joy = _rumblePendingJoy;
					dur = _rumblePendingDur;
					al = _rumblePendingAL;
					fl = _rumblePendingFL;
					ah = _rumblePendingAH;
					fh = _rumblePendingFH;
					_rumblePending = false;
				}
				_rumbleMutex.release();

				final vib = _vibration;
				if (vib == null) break;
				@:privateAccess vib.updateMode(hh);
				if (hasCmd)
				{
					_rumbleWorkerData.joycon = (joy == 0) ? FlxJoyConType.LEFT : FlxJoyConType.RIGHT;
					_rumbleWorkerData.duration = dur;
					_rumbleWorkerData.amplitude_low = al;
					_rumbleWorkerData.frequency_low = fl;
					_rumbleWorkerData.amplitude_high = ah;
					_rumbleWorkerData.frequency_high = fh;
					if (both) vib.vibrateBoth(_rumbleWorkerData);
					else vib.vibrate(_rumbleWorkerData);
				}
				vib.update(dt);
			}
		});
	}

	inline function enqueueRumble(both:Bool, joy:Int, duration:Float, al:Float, fl:Float, ah:Float, fh:Float):Void
	{
		_rumbleMutex.acquire();
		_rumblePending = true;
		_rumblePendingBoth = both;
		_rumblePendingJoy = joy;
		_rumblePendingDur = duration;
		_rumblePendingAL = al;
		_rumblePendingFL = fl;
		_rumblePendingAH = ah;
		_rumblePendingFH = fh;
		_rumbleMutex.release();
	}
	#end

	public static function rumbleNoteHit(noteData:Int):Void
	{
		#if switch
		if (!ClientPrefs.switchRumble || !ClientPrefs.switchRumbleNoteHits || instance == null || instance._vibration == null) return;
		final now = haxe.Timer.stamp();
		if (now - instance._lastRumbleHitTime < 0.08) return;
		instance._lastRumbleHitTime = now;
		final str = FlxMath.bound(ClientPrefs.switchRumbleStrength, 0.2, 1.0);
		instance.enqueueRumble(false, (noteData <= 1) ? 0 : 1, 0.035, 0.14 * str, 160.0, 0.22 * str, 320.0);
		#end
	}

	public static function rumbleNoteMiss():Void
	{
		#if switch
		if (!ClientPrefs.switchRumble || !ClientPrefs.switchRumbleMisses || instance == null || instance._vibration == null) return;
		final str = FlxMath.bound(ClientPrefs.switchRumbleStrength, 0.2, 1.0);
		instance.enqueueRumble(true, 0, 0.12, 0.45 * str, 110.0, 0.25 * str, 220.0);
		#end
	}

	public static function rumbleImpact(strength:Float = 0.65, duration:Float = 0.2):Void
	{
		#if switch
		if (!ClientPrefs.switchRumble || !ClientPrefs.switchRumbleMisses || instance == null || instance._vibration == null) return;
		final str = FlxMath.bound(ClientPrefs.switchRumbleStrength, 0.2, 1.0);
		final amp = FlxMath.bound(strength * str, 0.05, 1.0);
		instance.enqueueRumble(true, 0, duration, amp, 120.0, amp * 0.6, 280.0);
		#end
	}

	override public function destroy():Void
	{
		#if switch
		_rumbleRunning = false;
		if (_vibration != null)
		{
			_vibration.destroy();
			_vibration = null;
		}
		#end
		if (instance == this) instance = null;
		super.destroy();
	}
}
