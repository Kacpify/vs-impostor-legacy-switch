package;

import funkin.FunkinAssets;

import flixel.FlxState;
import flixel.FlxG;
import flixel.input.keyboard.FlxKey;

/**
 * Initiation state that prepares backend classes and returns to menus when finished
 * 
 * There is no need to open this beyond the first time
 */
@:nullSafety(Strict)
class Init extends FlxState
{
	override public function create():Void
	{
		// load settings/save
		funkin.input.Controls.init();
		#if switch
		funkin.nx.NXControllerManager.init();
		#end
		
		ClientPrefs.load();
		#if switch
		funkin.backend.Logger.log(
			'Run settings: cpuBoostLoadOnly=${ClientPrefs.switchCpuBoost} gpuMinimumDuringFastLoad=true streamedMusicPref=${ClientPrefs.streamedMusic} streamedMusicEffective=${ClientPrefs.streamedMusic} gpuCaching=${ClientPrefs.gpuCaching} antialiasing=${ClientPrefs.globalAntialiasing} lowQuality=${ClientPrefs.lowQuality}',
			funkin.backend.Logger.Severity.NOTICE);
		funkin.nx.SwitchPerfOverlay.init();
		#end
		
		funkin.data.Highscore.load();
		
		if (FlxG.save.data.weekCompleted != null) funkin.states.StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
		
		FlxSprite.defaultAntialiasing = ClientPrefs.globalAntialiasing;
		
		#if DISCORD_ALLOWED
		DiscordClient.check();
		#end
		
		#if MODS_ALLOWED
		funkin.Mods.pushGlobalMods();
		funkin.Mods.loadTopMod();
		#end
		
		// set some flixel settings
		FlxG.fixedTimestep = false;
		FlxG.game.focusLostFramerate = 60;
		FlxG.sound.muteKeys = ClientPrefs.muteKeys;
		FlxG.sound.volumeDownKeys = ClientPrefs.volumeDownKeys;
		FlxG.sound.volumeUpKeys = ClientPrefs.volumeUpKeys;
		FlxG.keys.preventDefaultKeys = [TAB];
		FlxG.mouse.visible = false;
		FlxG.plugins.drawOnTop = true;
		
		FlxG.scaleMode = new funkin.backend.FunkinRatioScaleMode();
		FlxG.signals.preStateSwitch.add((cast FlxG.scaleMode : funkin.backend.FunkinRatioScaleMode).resetSize);
		
		FlxG.sound.music = new extensions.flixel.FlxSoundEx();
		FlxG.sound.music.persist = true;
		
		// ready backends
		funkin.data.Lang.reloadLangFile();
		
		funkin.backend.plugins.HotReloadPlugin.init();
		
		funkin.backend.plugins.DebugTextPlugin.init();
		
		#if !switch
		funkin.backend.plugins.FullScreenPlugin.init();
		#end
		
		funkin.scripts.FunkinScript.init();
		
		#if VIDEOS_ALLOWED
		funkin.video.FunkinVideoSprite.init();
		#end
		
		#if FEATURE_DEBUG_TRACY
		funkin.utils.WindowUtil.initTracy();
		#end
		
		funkin.scripting.PluginsManager.prepareSignals();
		funkin.scripting.PluginsManager.populate();
		
		FunkinAssets.cache.currentTrackedSounds.addPermanentKey(Paths.getPath('music/freakyMenu.ogg'));
		#if switch
		// Keep frequently reused UI and gameplay sounds/graphics resident so songs and menus never re-decode them.
		for (snd in ['scrollMenu', 'confirmMenu', 'cancelMenu', 'missnote1', 'missnote2', 'missnote3', 'hitsound', 'intro3', 'intro2', 'intro1', 'introGo'])
		{
			final p = Paths.findFileWithExts('sounds/$snd', ['ogg', 'wav']);
			if (FunkinAssets.exists(p)) FunkinAssets.cache.currentTrackedSounds.addPermanentKey(p);
		}
		for (img in ['healthBar', 'timeBar', 'NOTE_assets', 'noteSplashes', 'holdCover', 'epic', 'sick', 'good', 'bad', 'shit', 'ready', 'set', 'go', 'num0', 'num1', 'num2', 'num3', 'num4', 'num5', 'num6', 'num7', 'num8', 'num9'])
		{
			final p = Paths.getPath('images/$img.png');
			if (FunkinAssets.exists(p)) FunkinAssets.cache.currentTrackedGraphics.addPermanentKey(p);
		}
		#end
		
		super.create();
		
		final nextState:Class<FlxState> = Main.startMeta.skipSplash || !ClientPrefs.toggleSplashScreen ? Main.startMeta.initialState : Splash;
		#if switch
		if (funkin.nx.SwitchSystem.isRunningAsApplet())
		{
			FlxG.switchState(() -> new funkin.nx.AppletGuardState(nextState));
			return;
		}
		#end
		FlxG.switchState(() -> Type.createInstance(nextState, []));
	}
}
