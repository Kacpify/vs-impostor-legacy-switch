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

		// ---- PERFORMANCE & LOADING ----
		var option = new Option(Lang.str('opt_switch_cpuboost', 'Fast Loading CPU Boost'),
			Lang.str('opt_switch_cpuboost_desc', 'Temporarily boosts CPU clock while loading songs for near-instant load times.'), 'switchCpuBoost',
			'bool', true);
		addOption(option);

		var option = new Option('Streamed Song Audio',
			'Streams song OGGs directly from RomFS for instant loading and low RAM usage.', 'streamedMusic', 'bool', true);
		addOption(option);

		var option = new Option('Score HUD Refresh',
			'Instant (60Hz), Balanced (5Hz, recommended for locked 60 FPS), or Ultra (3Hz).', 'switchHudThrottle', 'string', 'Balanced',
			['Instant', 'Balanced', 'Ultra']);
		addOption(option);

		var option = new Option('Note Spawn Window',
			'Compact (1.6s, fastest on dense charts), Balanced (2.1s), or Wide (3.0s).', 'switchSpawnWindow', 'string', 'Balanced',
			['Compact', 'Balanced', 'Wide']);
		addOption(option);

		var option = new Option('Audio Sync Tolerance',
			'How much audio drift is allowed before resyncing: Tight (40ms), Balanced (60ms), Relaxed (90ms).', 'switchAudioSync', 'string', 'Balanced',
			['Tight', 'Balanced', 'Relaxed']);
		addOption(option);

		var option = new Option('Auto Low Quality (Handheld)',
			'Automatically enables Low Quality backgrounds when playing undocked in handheld mode.', 'switchAutoHandheldLowQ', 'bool', false);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_lowquality', 'Low Quality Mode'),
			Lang.str('opt_switch_lowquality_desc', 'Reduces background details and effects to improve performance.'), 'lowQuality', 'bool', false);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_shaders', 'Shaders'),
			Lang.str('opt_switch_shaders_desc', 'Enable shader effects. Disabling shaders may improve performance.'), 'shaders', 'bool', true);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_antialiasing', 'Anti-Aliasing'),
			Lang.str('opt_switch_antialiasing_desc', 'Smooths sprite edges. Disabling it may improve performance.'), 'globalAntialiasing', 'bool', true);
		option.onChange = onChangeAntiAliasing;
		addOption(option);

		var option = new Option(Lang.str('opt_switch_gpucaching', 'GPU Caching'),
			Lang.str('opt_switch_gpucaching_desc', 'Upload decoded textures straight to GPU to reduce RAM and loading stalls.'), 'gpuCaching', 'bool', true);
		addOption(option);

		// ---- CONTROLS & INPUT ----
		var option = new Option(Lang.str('opt_switch_controlpreset', 'Gameplay Control Layout'),
			Lang.str('opt_switch_controlpreset_desc', 'Choose note buttons explicitly; Joy-Con style does not override your selected layout.'), 'switchControlPreset', 'string', 'Split Classic',
			[
				Lang.str('opt_switch_preset_split', 'Split Classic'),
				Lang.str('opt_switch_preset_shoulder', 'Shoulder Pro'),
				Lang.str('opt_switch_preset_single', 'Single Joy-Con')
			],
			['Split Classic', 'Shoulder Pro', 'Single Joy-Con']);
		option.onChange = () -> NXControllerManager.applyPreset(ClientPrefs.switchControlPreset);
		addOption(option);

		var option = new Option('Analog Stick Deadzone',
			'Adjusts Left/Right stick deadzone sensitivity to prevent Joy-Con drift.', 'switchStickDeadzone', 'percent', 0.18);
		option.minValue = 0.05;
		option.maxValue = 0.45;
		option.changeValue = 0.05;
		option.scrollSpeed = 0.5;
		option.decimals = 2;
		addOption(option);

		var option = new Option('Analog Stick Plays Notes',
			'Allows tilting the Left Analog Stick to hit Left/Down/Up/Right notes in gameplay.', 'switchStickNotes', 'bool', false);
		option.onChange = () -> NXControllerManager.invalidateButtonCache();
		addOption(option);

		var option = new Option(Lang.str('opt_switch_touch', 'Touchscreen Gameplay Lanes'),
			Lang.str('opt_switch_touch_desc', 'Tap the 4 vertical lanes on the touchscreen to hit notes in handheld mode.'), 'switchTouchControls', 'bool', true);
		addOption(option);

		var option = new Option('Touchscreen Menu Taps',
			'Allow tapping menu buttons directly on the touchscreen.', 'switchTouchMenus', 'bool', true);
		addOption(option);

		// ---- HD RUMBLE ----
		var option = new Option(Lang.str('opt_switch_rumble', 'HD Rumble (Master)'),
			Lang.str('opt_switch_rumble_desc', 'Master toggle for Joy-Con and Pro Controller HD Rumble (runs off-thread for zero lag).'), 'switchRumble', 'bool', true);
		addOption(option);

		var option = new Option('HD Rumble Intensity',
			'Scales Joy-Con and Pro Controller vibration strength.', 'switchRumbleStrength', 'percent', 0.7);
		option.minValue = 0.25;
		option.maxValue = 1.0;
		option.changeValue = 0.05;
		option.scrollSpeed = 0.6;
		option.decimals = 2;
		addOption(option);

		var option = new Option('Rumble on Note Hits',
			'Subtle HD Rumble pulse when hitting notes (off by default for cleaner feel).', 'switchRumbleNoteHits', 'bool', false);
		addOption(option);

		var option = new Option('Rumble on Misses & Events',
			'Stronger HD Rumble feedback when missing notes or during dramatic stage impacts.', 'switchRumbleMisses', 'bool', true);
		addOption(option);

		// ---- OVERLAY, BATTERY & SYSTEM ----
		var option = new Option('Performance Overlay',
			'Show a draggable FPS graph and 1% lows panel. Logs to SD only while enabled.', 'switchPerfOverlay', 'bool', false);
		addOption(option);

		var option = new Option('Compact FPS Overlay',
			'Shrinks the Performance Overlay into a sleek single-line FPS & 1% low bar.', 'switchOverlayCompact', 'bool', false);
		addOption(option);

		var option = new Option('Battery % HUD Badge',
			'Shows live Switch battery percentage and charging status in the top-right corner.', 'switchShowBattery', 'bool', false);
		addOption(option);

		var option = new Option(Lang.str('opt_switch_autopause', 'Auto-Pause on Suspend'),
			Lang.str('opt_switch_autopause_desc', 'Pause the game when suspending or returning to the Switch HOME menu.'), 'autoPause', 'bool', true);
		option.onChange = () -> FlxG.autoPause = ClientPrefs.autoPause;
		addOption(option);

		var option = new Option('Skip Song (Debug)',
			'Enable ZL + ZR + X (and overlay button) to immediately skip the current song.', 'switchSkipSong', 'bool', false);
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
