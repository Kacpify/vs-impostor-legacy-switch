package funkin.states.options;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.FlxG;

import funkin.data.ClientPrefs;
import funkin.nx.NXControllerManager;

class SwitchSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'switch';
		rpcTitle = 'Nintendo Switch Settings';

		var option = new Option(Lang.str('opt_switch_lowquality', 'Low Quality Mode'),
			Lang.str('opt_switch_lowquality_desc', 'Reduces background details and effects to improve performance.'), 'lowQuality', 'bool', false);
		addOption(option);

		var option = new Option('Skip Song (Debug)', 'Enable the touchscreen and ZL + ZR + X song skip controls.', 'switchSkipSong', 'bool', false);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_shaders', 'Shaders'),
			Lang.str('opt_switch_shaders_desc', 'Enable shader effects. Disabling shaders may improve performance.'), 'shaders', 'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_antialiasing', 'Anti-Aliasing'),
			Lang.str('opt_switch_antialiasing_desc', 'Smooths sprite edges. Disabling it may improve performance.'), 'globalAntialiasing', 'bool', true);
		option.onChange = onChangeAntiAliasing;
		addOption(option);

		var option = new Option(Lang.str('opt_switch_gpucaching', 'GPU Caching'),
			Lang.str('opt_switch_gpucaching_desc', 'Cache graphics to reduce repeated loading.'), 'gpuCaching', 'bool', true);
		addOption(option);

		var option = new Option('Performance Overlay',
			'Show a draggable FPS graph and 1% lows. FPS is logged to the SD card even when hidden.', 'switchPerfOverlay', 'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_touch', 'Touchscreen Input'),
			Lang.str('opt_switch_touch_desc', 'Enable touchscreen input for menus and gameplay lanes.'), 'switchTouchControls', 'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_controlpreset', 'Gameplay Control Layout'),
			Lang.str('opt_switch_controlpreset_desc', 'Choose note buttons explicitly; Joy-Con style does not change the selected layout.'), 'switchControlPreset', 'string', 'Split Classic',
			[
				Lang.str('opt_switch_preset_split', 'Split Classic'),
				Lang.str('opt_switch_preset_shoulder', 'Shoulder Pro'),
				Lang.str('opt_switch_preset_single', 'Single Joy-Con')
			],
			['Split Classic', 'Shoulder Pro', 'Single Joy-Con']);
		option.onChange = () -> NXControllerManager.applyPreset(ClientPrefs.switchControlPreset);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_rumble', 'HD Rumble'),
			Lang.str('opt_switch_rumble_desc', 'Enable Joy-Con and controller vibration during gameplay.'), 'switchRumble', 'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_cpuboost', 'Fast Loading CPU Boost'),
			Lang.str('opt_switch_cpuboost_desc', 'Temporarily boosts CPU speed while loading a song. Normal GPU performance is restored before gameplay.'), 'switchCpuBoost',
			'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_autopause', 'Auto-Pause on Suspend'),
			Lang.str('opt_switch_autopause_desc', 'Pause the game when it loses focus, such as when suspending the console.'), 'autoPause', 'bool', true);
		option.onChange = () -> FlxG.autoPause = ClientPrefs.autoPause;
		addOption(option);

		var option = new Option(Lang.str('opt_switch_debugunlock', 'Debug Mode: Unlock All Levels'),
			Lang.str('opt_switch_debugunlock_desc', 'Unlocks every story week and Freeplay song without marking them completed.'), 'forceUnlock', 'bool', false);
		addOption(option);

		super();
	}

	function onChangeAntiAliasing():Void
	{
		for (sprite in members)
		{
			if (sprite != null && sprite is FlxSprite && !(sprite is FlxText))
			{
				(cast sprite : FlxSprite).antialiasing = ClientPrefs.globalAntialiasing;
			}
		}

		FlxSprite.defaultAntialiasing = ClientPrefs.globalAntialiasing;
	}
}
