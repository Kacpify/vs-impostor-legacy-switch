package funkin.video;

// sigh rework coming again soon
#if VIDEOS_ALLOWED
#if switch
import switchvideo.SwitchVideo;
import funkin.objects.FunkinCaption;
import funkin.nx.SwitchSystem;

private typedef VideoCallbackEntry =
{
	var fn:Void->Void;
	var once:Bool;
	var priority:Int;
}

/**
 * Nintendo Switch implementation of FunkinVideoSprite backed by HxSwitchVideo (libmpv).
 * Preserves the exact public API expected by PlayState, HenryState, FNAFState, Splash, and HScripts.
 */
class FunkinVideoSprite extends SwitchVideo
{
	public static final instances:Array<FunkinVideoSprite> = [];

	public static final looping:String = ':input-repeat=65535';
	public static final muted:String = ':no-audio';

	public static function init():Void
	{
		// HxSwitchVideo initializes libmpv per-video lazily; nothing needed globally.
	}

	public var tiedToGame:Bool = true;
	public var captions:FunkinCaptionGroup;

	var _endCallbacks:Array<VideoCallbackEntry> = [];
	var _startCallbacks:Array<VideoCallbackEntry> = [];
	var _formatCallbacks:Array<VideoCallbackEntry> = [];
	var _mutedRequested:Bool = false;
	var _startFired:Bool = false;
	var _endFired:Bool = false;
	var _destroyed:Bool = false;
	var _time:Float = 0;

	public var length(get, never):Float;
	public var playing(get, never):Bool;
	public var percent(get, never):Float;

	public function new(x:Float = 0, y:Float = 0, oneTimeUse:Bool = true)
	{
		super();
		setPosition(x, y);

		instances.push(this);
		captions = new FunkinCaptionGroup();

		this.onEndReached = dispatchEnd;
		this.onFormatSetup = dispatchFormat;

		if (oneTimeUse) onEnd(this.destroy, true, -10);
	}

	public function delayAndStart(delay:Float = 0):Void
	{
		if (delay <= 0)
		{
			FlxTimer.wait(0.001, () -> {
				if (exists && alive) play();
			});
		}
		else
		{
			FlxTimer.wait(delay, () -> {
				if (exists && alive) play();
			});
		}
	}

	public function onEnd(func:Void->Void, once:Bool = false, priority:Int = 0):Void
	{
		addCallback(_endCallbacks, func, once, priority);
	}

	public function onStart(func:Void->Void, once:Bool = false, priority:Int = 0):Void
	{
		addCallback(_startCallbacks, func, once, priority);
	}

	public function onFormat(func:Void->Void, once:Bool = false, priority:Int = 0):Void
	{
		addCallback(_formatCallbacks, func, once, priority);
	}

	static function addCallback(list:Array<VideoCallbackEntry>, func:Void->Void, once:Bool, priority:Int):Void
	{
		if (func == null) return;
		list.push({fn: func, once: once, priority: priority});
		list.sort((a, b) -> b.priority - a.priority);
	}

	static function runCallbacks(list:Array<VideoCallbackEntry>):Void
	{
		final snapshot = list.copy();
		for (entry in snapshot)
		{
			if (entry.once) list.remove(entry);
			try
			{
				entry.fn();
			}
			catch (e:Dynamic)
			{
				trace('FunkinVideoSprite callback error: $e');
			}
		}
	}

	function dispatchEnd():Void
	{
		if (_endFired) return;
		_endFired = true;
		runCallbacks(_endCallbacks);
	}

	public function skip():Void
	{
		if (_endFired) return;
		kill();
		dispatchEnd();
	}

	function dispatchFormat():Void
	{
		if (_mutedRequested) setVolume(0);
		runCallbacks(_formatCallbacks);
	}

	public override function load(location:String, ?options:Array<String>):Bool
	{
		captions.empty();
		_mutedRequested = false;
		_startFired = false;
		_endFired = false;
		_time = 0;

		var path:String = location;
		if (path != null)
		{
			if (!sys.FileSystem.exists(path))
			{
				final rom = SwitchSystem.toRomfsPath(path);
				if (sys.FileSystem.exists(rom)) path = rom;
			}

			final srtPath:String = '${path.withoutExtension()}.srt';
			if (FunkinAssets.exists(srtPath))
			{
				final srt:String = FunkinAssets.getContent(srtPath);
				captions.preload(FunkinCaption.parseSrt(srt));
			}
		}

		var mpvOptions:Array<String> = [];
		var wantLoop = false;
		if (options != null)
		{
			for (opt in options)
			{
				if (opt == looping || opt == 'input-repeat=65545')
				{
					wantLoop = true;
					mpvOptions.push('input-repeat=65545');
				}
				else if (opt == muted)
				{
					_mutedRequested = true;
				}
				else
				{
					mpvOptions.push(opt);
				}
			}
		}

		setLooping(wantLoop);
		final ok = super.load(path, mpvOptions);
		if (ok && _mutedRequested) setVolume(0);
		return ok;
	}

	public override function play():Bool
	{
		final ok = super.play();
		if (ok && _mutedRequested) setVolume(0);
		if (ok && !_startFired)
		{
			_startFired = true;
			runCallbacks(_startCallbacks);
		}
		return ok;
	}

	public override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (playing) _time += elapsed;
		final secs:Float = super.time / 1000.0;
		if (secs > 0 && Math.abs(secs - _time) > 0.05) _time = secs;

		if (ClientPrefs.subtitles)
		{
			captions.time = _time;
			captions.update(elapsed);
		}
	}

	public override function draw():Void
	{
		super.draw();
		if (ClientPrefs.subtitles)
		{
			captions.cameras = cameras;
			captions.draw();
		}
	}

	inline function get_length():Float
	{
		final d = duration;
		return d > 0 ? (d / 1000.0) : -1;
	}

	inline function get_playing():Bool return isPlaying;
	inline function get_percent():Float return position;

	public override function destroy():Void
	{
		if (_destroyed) return;
		_destroyed = true;
		kill();
		if (instances.contains(this)) instances.remove(this);
		_endCallbacks.resize(0);
		_startCallbacks.resize(0);
		_formatCallbacks.resize(0);
		// Keep the short deferred teardown after the current draw finishes.
		stop();
		FlxTimer.wait(0.15, finishDestroy);
	}

	function finishDestroy():Void
	{
		super.destroy();
	}

	public static function forEach(func:FunkinVideoSprite->Void):Void
	{
		for (video in instances)
			if (video != null) func(video);
	}

	public static function forEachAlive(func:FunkinVideoSprite->Void):Void
	{
		for (video in instances)
			if (video != null && video.exists && video.alive) func(video);
	}
}
#else
import hxvlc.flixel.FlxVideoSprite;
import #if (hxvlc > "2.2.6") hxvlc.openfl.Location #else hxvlc.util.Location #end;

import funkin.objects.FunkinCaption;

// with hxvlcs improvements this is less needed but still has its values

/**
 * Handles video playback as a `FlxSprite`. Has additional features for ease
 * 
 * If used in `PlayState`, will autopause when the game is paused too
 */
@:access(hxvlc.openfl.Video)
class FunkinVideoSprite extends FlxVideoSprite
{
	public static final instances:Array<FunkinVideoSprite> = [];
	public static final looping:String = ':input-repeat=65535';
	public static final muted:String = ':no-audio';
	
	public static function init()
	{
		hxvlc.util.Handle.init();
	}
	
	public var tiedToGame:Bool = true;
	public var captions:FunkinCaptionGroup;
	
	public function new(x:Float = 0, y:Float = 0, oneTimeUse:Bool = true)
	{
		super(x, y);
		
		instances.push(this);
		
		captions = new FunkinCaptionGroup();
		
		if (oneTimeUse) bitmap.onEndReached.add(this.destroy, true, -10);
	}
	
	public function delayAndStart(delay:Float = 0)
	{
		FlxTimer.wait(delay, play);
	}
	
	public function onEnd(func:Void->Void, once:Bool = false, priority:Int = 0)
	{
		bitmap.onEndReached.add(func, once, priority);
	}
	
	public function onStart(func:Void->Void, once:Bool = false, priority:Int = 0)
	{
		bitmap.onOpening.add(func, once, priority);
	}
	
	public function onFormat(func:Void->Void, once:Bool = false, priority:Int = 0)
	{
		bitmap.onFormatSetup.add(func, once, priority);
	}

	public function skip():Void
	{
		if (bitmap != null && bitmap.onEndReached != null)
		{
			kill();
			bitmap.onEndReached.dispatch();
		}
	}
	
	var _time:Float = -1;
	var _lastTime:Float = -1;
	public var time(get, set):Float;
	public var length(get, never):Float;
	public var playing(get, never):Bool;
	public var percent(get, never):Float;
	
	public override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		
		if (playing) _time += elapsed;
		
		final secs:Float = (int64ToFloat(bitmap.time) / 1000);
		
		if (Math.abs(secs - _lastTime) > 1 / 60) _time = secs;
		
		_lastTime = secs;
		
		if (ClientPrefs.subtitles)
		{
			captions.time = time;
			
			captions.update(elapsed);
		}
	}
	
	public override function draw():Void
	{
		super.draw();
		
		if (ClientPrefs.subtitles)
		{
			captions.cameras = cameras;
			captions.draw();
		}
	}
	
	inline function get_time():Float return _time;
	inline function set_time(secs:Float):Float
	{
		if (bitmap.mediaPlayer == null) return secs;
		
		bitmap.time = haxe.Int64.fromFloat(secs * 1000);
		return secs;
	}
	
	inline function get_length():Float return (bitmap.length > -1 ? (int64ToFloat(bitmap.length) / 1000) : -1);
	inline function get_playing():Bool return bitmap.isPlaying;
	inline function get_percent():Float return bitmap.position;
	
	inline function int64ToFloat(int:haxe.Int64):Float return (int.high * 4294967296. + (int.low >>> 0));
	
	public override function load(location:Location, ?options:Array<String>):Bool
	{
		captions.empty();
		
		if (location is String)
		{
			final srtPath:String = '${location.withoutExtension()}.srt';
			
			if (FunkinAssets.exists(srtPath))
			{
				final srt:String = FunkinAssets.getContent(srtPath);
				
				captions.preload(FunkinCaption.parseSrt(srt));
				
				#if VERBOSE_LOGS trace('loaded srt $srtPath'); #end
			}
		}
		
		return super.load(location, options);
	}
	
	override function destroy()
	{
		if (instances.contains(this)) instances.remove(this);
		
		if (bitmap != null)
		{
			bitmap.stop();
			
			bitmap.onEndReached.removeAll();
			bitmap.onFormatSetup.removeAll();
			bitmap.onOpening.removeAll();
			
			if (FlxG.signals.focusGained.has(bitmap.resume)) FlxG.signals.focusGained.remove(bitmap.resume);
			if (FlxG.signals.focusLost.has(bitmap.pause)) FlxG.signals.focusLost.remove(bitmap.pause);
		}
		
		super.destroy();
	}
	
	public static function forEach(func:FunkinVideoSprite->Void)
	{
		for (video in instances)
			if (video != null) func(video);
	}
	
	public static function forEachAlive(func:FunkinVideoSprite->Void)
	{
		for (video in instances)
			if (video != null && video.exists && video.alive) func(video);
	}
}
#end
#end
