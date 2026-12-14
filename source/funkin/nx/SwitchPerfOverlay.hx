package funkin.nx;

#if switch
import flixel.FlxG;
import funkin.data.ClientPrefs;
import funkin.states.PlayState;
import funkin.nx.NXControllerManager.NXButton;
import funkin.nx.NXControllerManager.NXTouchPoint;
import haxe.Timer;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import sys.io.File;
import haxe.io.Output;

/** Small, movable performance panel and buffered per-run FPS trace. */
@:headerCode('
#include <switch.h>
')
class SwitchPerfOverlay extends Sprite
{
	static inline final WIDTH:Int = 292;
	static inline final HEIGHT_FULL:Int = 142;
	static inline final HEIGHT_NO_SKIP:Int = 108;
	static inline final HEIGHT_COMPACT:Int = 28;
	static inline final GRAPH_X:Int = 9;
	static inline final GRAPH_Y:Int = 54;
	static inline final GRAPH_W:Int = 274;
	static inline final GRAPH_H:Int = 48;
	static inline final SAMPLE_CAP:Int = 600;

	public static var instance(default, null):Null<SwitchPerfOverlay>;
	public static var logPath(default, null):Null<String>;

	var curHeight:Int = HEIGHT_NO_SKIP;
	var lastCompact:Bool = false;
	var lastSkipSong:Bool = false;
	var batteryBadge:Sprite;
	var batteryLabel:TextField;
	var nextBatteryPoll:Float = 0;
	var psmReady:Bool = false;

	var title:TextField;
	var stats:TextField;
	var skipLabel:TextField;
	var graph:Sprite;
	var samples:Array<Float> = [];
	var sampleIndex:Int = 0;
	var sampleCount:Int = 0;
	var lastStamp:Float = 0;
	var windowStart:Float = 0;
	var sessionStart:Float = 0;
	var lastStateName:String = '';
	var lastStateRef:Null<flixel.FlxState> = null;
	var windowFrames:Int = 0;
	var worstMs:Float = 0;
	var lastWorstMs:Float = 0;
	var currentFps:Float = 0;
	var onePercentLow:Float = 0;
	var nextDraw:Float = 0;
	var nextLogFlush:Float = 0;
	var output:Null<Output>;
	var pending:Array<String> = [];
	var logChars:Int = 0;
	var touchWasDown:Bool = false;
	var dragging:Bool = false;
	var dragFinger:Int = -1;
	var dragOffsetX:Float = 0;
	var dragOffsetY:Float = 0;
	var positionDirty:Bool = false;
	var savePositionAt:Float = 0;

	public static function init():Void
	{
		if (instance != null)
		{
			// Main may create the panel before Init loads the saved preferences.
			instance.x = ClientPrefs.switchOverlayX;
			instance.y = ClientPrefs.switchOverlayY;
			instance.visible = ClientPrefs.switchPerfOverlay;
			return;
		}
		if (FlxG.game?.parent == null) return;
		instance = new SwitchPerfOverlay();
		FlxG.game.parent.addChild(instance);
		FlxG.signals.postUpdate.add(instance.sample);
		FlxG.signals.focusLost.add(instance.onFocusLost);
	}

	public static function containsPoint(px:Float, py:Float):Bool
	{
		final panel = instance;
		return panel != null && ClientPrefs.switchPerfOverlay && px >= panel.x && px < panel.x + WIDTH
			&& py >= panel.y && py < panel.y + panel.curHeight;
	}

	public static function close():Void
	{
		if (instance == null) return;
		instance.capturePosition();
		instance.flushLog();
		if (instance.output != null)
		{
			try instance.output.close() catch (e:Dynamic) {}
			instance.output = null;
		}
		if (instance.psmReady)
		{
			untyped __cpp__('psmExit()');
			instance.psmReady = false;
		}
	}

	function new()
	{
		super();
		mouseEnabled = false;
		mouseChildren = false;
		x = ClientPrefs.switchOverlayX;
		y = ClientPrefs.switchOverlayY;
		visible = ClientPrefs.switchPerfOverlay || ClientPrefs.switchShowBattery;

		title = makeText('PERFORMANCE  |  DRAG HERE', 12, 0xFFFFFF, 8, 3, WIDTH - 16, 20);
		stats = makeText('FPS --  |  1% LOW --  |  MAX -- ms', 12, 0xFFFFFF, 8, 30, WIDTH - 16, 20);
		graph = new Sprite();
		addChild(graph);
		skipLabel = makeText('SKIP SONG  (ZL + ZR + X)', 13, 0xFFFFFF, 8, 113, WIDTH - 16, 22);

		batteryBadge = new Sprite();
		batteryBadge.graphics.beginFill(0x101018, 0.86);
		batteryBadge.graphics.drawRoundRect(0, 0, 102, 26, 6, 6);
		batteryBadge.graphics.endFill();
		batteryBadge.visible = false;
		addChild(batteryBadge);

		batteryLabel = new TextField();
		batteryLabel.defaultTextFormat = new TextFormat('_sans', 13, 0x74E39A, true);
		batteryLabel.text = 'BAT --%';
		batteryLabel.x = 8;
		batteryLabel.y = 3;
		batteryLabel.width = 90;
		batteryLabel.height = 20;
		batteryLabel.selectable = false;
		batteryLabel.mouseEnabled = false;
		batteryBadge.addChild(batteryLabel);

		redrawChrome(true);
		if (ClientPrefs.switchPerfOverlay) openLog();
	}

	function redrawChrome(force:Bool = false):Void
	{
		final compact = ClientPrefs.switchOverlayCompact;
		final showSkip = ClientPrefs.switchSkipSong && !compact;
		final wantPerf = ClientPrefs.switchPerfOverlay;
		if (!force && compact == lastCompact && showSkip == lastSkipSong) return;
		lastCompact = compact;
		lastSkipSong = showSkip;
		curHeight = compact ? HEIGHT_COMPACT : (showSkip ? HEIGHT_FULL : HEIGHT_NO_SKIP);

		graphics.clear();
		if (wantPerf)
		{
			graphics.beginFill(0x101018, 0.88);
			graphics.drawRoundRect(0, 0, WIDTH, curHeight, 7, 7);
			graphics.endFill();
			if (!compact)
			{
				graphics.beginFill(0x30374A, 0.95);
				graphics.drawRect(0, 0, WIDTH, 25);
				graphics.endFill();
			}
		}
		title.visible = wantPerf && !compact;
		stats.visible = wantPerf;
		stats.y = compact ? 4 : 30;
		graph.visible = wantPerf && !compact;
		skipLabel.visible = wantPerf && showSkip;
	}

	function updateBatteryBadge(now:Float):Void
	{
		final wantBat = ClientPrefs.switchShowBattery;
		batteryBadge.visible = wantBat;
		if (!wantBat) return;
		batteryBadge.x = (FlxG.width - 112) - x;
		batteryBadge.y = 10 - y;
		if (now < nextBatteryPoll) return;
		nextBatteryPoll = now + 5.0;
		if (!psmReady)
		{
			var ok:Bool = false;
			untyped __cpp__('{0} = R_SUCCEEDED(psmInitialize())', ok);
			psmReady = ok;
		}
		if (psmReady)
		{
			var pct:Int = 0;
			var charger:Int = 0;
			untyped __cpp__('u32 p = 0; PsmChargerType ct = PsmChargerType_Unconnected; if (R_SUCCEEDED(psmGetBatteryChargePercentage(&p))) {0} = (int)p; if (R_SUCCEEDED(psmGetChargerType(&ct))) {1} = (int)ct;', pct, charger);
			batteryLabel.text = (charger != 0 ? 'BAT $pct% +' : 'BAT $pct%');
			batteryLabel.textColor = (pct <= 15) ? 0xFF5D5D : (pct <= 30 ? 0xFFD25D : 0x74E39A);
		}
	}

	function makeText(value:String, size:Int, color:Int, tx:Float, ty:Float, tw:Float, th:Float):TextField
	{
		final field = new TextField();
		field.defaultTextFormat = new TextFormat('_sans', size, color, true);
		field.text = value;
		field.x = tx;
		field.y = ty;
		field.width = tw;
		field.height = th;
		field.selectable = false;
		field.mouseEnabled = false;
		addChild(field);
		return field;
	}

	function openLog():Void
	{
		final directory = SwitchSystem.ROOT_DIR + '/logs';
		SwitchSystem.ensureDir(directory);
		logPath = '$directory/fps_${Date.now().getTime()}.txt';
		try
		{
			output = File.write(logPath);
			output.writeString('# 1% low is calculated from the slowest 1% of the last 600 frame times.\n');
			output.writeString('event\tseconds\tfps\t1pct_low\tworst_frame_ms\tstate\n');
			output.flush();
		}
		catch (e:Dynamic)
		{
			output = null;
			funkin.backend.Logger.log('FPS log could not be opened: $e', funkin.backend.Logger.Severity.ERROR);
		}
	}

	function sample():Void
	{
		final wantPerf = ClientPrefs.switchPerfOverlay;
		final wantBat = ClientPrefs.switchShowBattery;
		visible = wantPerf || wantBat;
		final now = Timer.stamp();
		updateBatteryBadge(now);
		if (!wantPerf)
		{
			redrawChrome(true);
			if (ClientPrefs.switchSkipSong && NXControllerManager.pressed(NXButton.ZL) && NXControllerManager.pressed(NXButton.ZR)
				&& NXControllerManager.justPressed(NXButton.X)) skipSong();
			lastStamp = 0;
			return;
		}
		redrawChrome(false);
		if (output == null && logPath == null) openLog();

		handleTouch(now);
		if (positionDirty && !dragging && now >= savePositionAt)
		{
			positionDirty = false;
			ClientPrefs.switchOverlayX = x;
			ClientPrefs.switchOverlayY = y;
			ClientPrefs.flushSave();
		}

		if (lastStamp <= 0)
		{
			lastStamp = windowStart = sessionStart = now;
			lastStateRef = FlxG.state;
			lastStateName = stateName();
			nextDraw = now;
			nextLogFlush = now + 10;
			return;
		}

		final frameMs = (now - lastStamp) * 1000;
		lastStamp = now;
		if (FlxG.state != lastStateRef)
		{
			lastStateRef = FlxG.state;
			final currentStateName = stateName();
			queueLog('load\t${round1(now - sessionStart)}\t\t\t${round1(frameMs)}\t$currentStateName\n');
			lastStateName = currentStateName;
			sampleIndex = 0;
			sampleCount = 0;
			windowFrames = 0;
			windowStart = now;
			worstMs = 0;
			lastWorstMs = 0;
			currentFps = 0;
			onePercentLow = 0;
			refreshPanel();
			flushLog();
			return;
		}
		if (frameMs > 0 && frameMs < 10000)
		{
			samples[sampleIndex] = frameMs;
			sampleIndex = (sampleIndex + 1) % SAMPLE_CAP;
			if (sampleCount < SAMPLE_CAP) sampleCount++;
			windowFrames++;
			if (frameMs > worstMs) worstMs = frameMs;
		}

		final elapsed = now - windowStart;
		if (elapsed >= 1)
		{
			currentFps = windowFrames / elapsed;
			calculateOnePercentLow();
			lastWorstMs = worstMs;
			queueLog('summary\t${round1(now - sessionStart)}\t${round1(currentFps)}\t${round1(onePercentLow)}\t${round1(lastWorstMs)}\t$lastStateName\n');
			windowStart = now;
			windowFrames = 0;
			worstMs = 0;
		}
		if (now >= nextDraw)
		{
			refreshPanel();
			nextDraw = now + 1;
		}
	}

	function calculateOnePercentLow():Void
	{
		if (sampleCount == 0) return;
		final slowCount = Std.int(Math.max(1, Math.ceil(sampleCount * 0.01)));
		var sum = 0.0;
		var ceiling = Math.POSITIVE_INFINITY;
		var equalRemaining = 0;
		for (rank in 0...slowCount)
		{
			if (equalRemaining == 0)
			{
				var worst = Math.NEGATIVE_INFINITY;
				for (i in 0...sampleCount)
					if (samples[i] < ceiling && samples[i] > worst) worst = samples[i];
				ceiling = worst;
				for (i in 0...sampleCount)
					if (samples[i] == ceiling) equalRemaining++;
			}
			sum += ceiling;
			equalRemaining--;
		}
		onePercentLow = 1000 / (sum / slowCount);
	}

	function refreshPanel():Void
	{
		stats.text = 'FPS ${round1(currentFps)}  |  1% LOW ${round1(onePercentLow)}  |  MAX ${round1(lastWorstMs)} ms';
		if (ClientPrefs.switchOverlayCompact) return;
		final showSkip = ClientPrefs.switchSkipSong;
		final canSkip = showSkip && FlxG.state is PlayState && PlayState.instance != null
			&& !PlayState.instance.paused && !PlayState.instance.endingSong;
		final skipColor = canSkip ? 0xFFFFFF : 0x888888;
		if (skipLabel.textColor != skipColor) skipLabel.textColor = skipColor;
		graph.graphics.clear();
		if (showSkip)
		{
			graph.graphics.beginFill(canSkip ? 0x8B2735 : 0x3A3A46, 0.95);
			graph.graphics.drawRoundRect(8, 110, WIDTH - 16, 26, 5, 5);
			graph.graphics.endFill();
		}
		graph.graphics.lineStyle(1, 0x5C6478, 0.7);
		graph.graphics.moveTo(GRAPH_X, GRAPH_Y + GRAPH_H / 2);
		graph.graphics.lineTo(GRAPH_X + GRAPH_W, GRAPH_Y + GRAPH_H / 2);
		final count = Std.int(Math.min(sampleCount, 60));
		if (count < 2) return;
		graph.graphics.lineStyle(2, currentFps < 30 ? 0xFF5D5D : (currentFps < 50 ? 0xFFD25D : 0x74E39A));
		for (i in 0...count)
		{
			final index = (sampleIndex - count + i + SAMPLE_CAP) % SAMPLE_CAP;
			final fps = 1000 / samples[index];
			final px = GRAPH_X + i * GRAPH_W / (count - 1);
			final py = GRAPH_Y + GRAPH_H * (1 - Math.min(60, fps) / 60);
			if (i == 0) graph.graphics.moveTo(px, py) else graph.graphics.lineTo(px, py);
		}
	}

	function handleTouch(now:Float):Void
	{
		if (!visible)
		{
			dragging = false;
			touchWasDown = false;
			return;
		}
		var touch:NXTouchPoint = null;
		if (dragging)
		{
			for (item in NXControllerManager.touches)
				if (item.id == dragFinger) { touch = item; break; }
		}
		else if (NXControllerManager.touches.length > 0) touch = NXControllerManager.touches[0];
		final down = touch != null;
		if (down && !touchWasDown && containsPoint(touch.x, touch.y))
		{
			if (ClientPrefs.switchSkipSong && touch.y >= y + 110)
			{
				skipSong();
			}
			else if (touch.y < y + 25)
			{
				dragging = true;
				dragFinger = touch.id;
				dragOffsetX = touch.x - x;
				dragOffsetY = touch.y - y;
			}
		}
		if (dragging && down)
		{
			x = Math.max(0, Math.min(FlxG.width - WIDTH, touch.x - dragOffsetX));
			y = Math.max(0, Math.min(FlxG.height - curHeight, touch.y - dragOffsetY));
			positionDirty = true;
		}
		if (dragging && !down)
		{
			dragging = false;
			savePositionAt = now + 1;
		}
		touchWasDown = down;
		if (ClientPrefs.switchSkipSong && NXControllerManager.pressed(NXButton.ZL) && NXControllerManager.pressed(NXButton.ZR)
			&& NXControllerManager.justPressed(NXButton.X)) skipSong();
	}

	function skipSong():Void
	{
		if (!(FlxG.state is PlayState)) return;
		final play = PlayState.instance;
		if (play == null || play.paused || play.endingSong) return;
		funkin.backend.Logger.log('Debug skip song: ${PlayState.SONG?.song ?? "unknown"}', funkin.backend.Logger.Severity.NOTICE);
		queueLog('skip\t${round1(Timer.stamp() - sessionStart)}\t\t\t\t${stateName()}\n');
		flushLog();
		funkin.backend.Logger.flushRunLog();
		play.debugSkipSong();
	}

	function queueLog(line:String):Void
	{
		if (output == null || logChars > 8 * 1024 * 1024) return;
		pending.push(line);
		logChars += line.length;
	}

	function flushLog():Void
	{
		if (output == null || pending.length == 0) return;
		try
		{
			output.writeString(pending.join(''));
			output.flush();
			pending.resize(0);
		}
		catch (e:Dynamic)
		{
			pending.resize(0);
			funkin.backend.Logger.log('FPS log write failed: $e', funkin.backend.Logger.Severity.ERROR);
			try output.close() catch (closeError:Dynamic) {}
			output = null;
		}
	}

	function onFocusLost():Void
	{
		capturePosition();
		flushLog();
		ClientPrefs.flushSave();
		lastStamp = 0;
		windowFrames = 0;
		worstMs = 0;
	}

	function capturePosition():Void
	{
		if (!positionDirty) return;
		ClientPrefs.switchOverlayX = x;
		ClientPrefs.switchOverlayY = y;
		positionDirty = false;
	}

	static inline function round1(value:Float):Float return Math.round(value * 10) / 10;
	static function stateName():String return FlxG.state == null ? 'none' : Type.getClassName(Type.getClass(FlxG.state));
}
#end
