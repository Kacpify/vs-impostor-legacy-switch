package funkin.nx;

#if switch
import flixel.nx.FlxSwitch;
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

/**
 * Core Nintendo Switch runtime integration:
 * - SD card writable directories (saves, optional mods, crash dumps, temp cache)
 * - RomFS path normalization (for all-in-one single-file .nro assets)
 * - Temporary fast-load CPU boost; libnx throttles the GPU to minimum in this mode
 * - Applet mode detection & native Switch software keyboard (swkbd)
 */
#if switch
@:headerCode('
#include <switch.h>
')
#end
class SwitchSystem
{
	public static inline final ROOT_DIR:String = 'sdmc:/switch/ImpostorLegacy';
	public static inline final SAVES_DIR:String = 'sdmc:/switch/ImpostorLegacy/saves';
	public static inline final SD_MODS_DIR:String = 'sdmc:/switch/ImpostorLegacy/content';
	public static inline final CRASH_DIR:String = 'sdmc:/switch/ImpostorLegacy/crash_dump';
	public static inline final CACHE_DIR:String = 'sdmc:/switch/ImpostorLegacy/cache';
	public static inline final ROMFS_ROOT:String = 'romfs:/';

	public static var initialized(default, null):Bool = false;
	static var _boostActive:Bool = false;

	public static function init():Void
	{
		if (initialized) return;
		initialized = true;

		#if switch
		ensureDir(ROOT_DIR);
		ensureDir(SAVES_DIR);
		ensureDir(SD_MODS_DIR);
		ensureDir(CRASH_DIR);
		ensureDir(CACHE_DIR);
		#end
	}

	/** FlxSave walks three parents up from Lime's storage directory. Keep that
	 * legacy calculation inside our writable SD save folder. */
	public static function configureSaveStorage():Void
	{
		#if switch
		final compatibilityPath = SAVES_DIR + '/.flixel/a/b';
		ensureDir(compatibilityPath);
		@:privateAccess lime.system.System.__applicationStorageDirectory = compatibilityPath;
		#end
	}

	/** Preserve saves written by the earlier build before application metadata was ready. */
	public static function migrateLegacySave():Void
	{
		#if switch
		final oldPath = SAVES_DIR + '/HaxeFlixel/null/funkin.sol';
		final newPath = SAVES_DIR + '/MotorFrog/ImpostorLegacy/funkin.sol';
		if (FileSystem.exists(newPath) || !FileSystem.exists(oldPath)) return;
		ensureDir(SAVES_DIR + '/MotorFrog/ImpostorLegacy');
		try
		{
			File.copy(oldPath, newPath);
			funkin.backend.Logger.log('Migrated previous Switch save to $newPath', funkin.backend.Logger.Severity.NOTICE);
		}
		catch (e:Dynamic)
		{
			funkin.backend.Logger.log('Switch save migration failed: $e', funkin.backend.Logger.Severity.ERROR);
		}
		#end
	}

	public static function ensureDir(path:String):Void
	{
		#if switch
		if (path == null || path.length == 0) return;
		var normalized = path.replace('\\', '/');
		if (normalized.endsWith('/')) normalized = normalized.substr(0, normalized.length - 1);
		if (FileSystem.exists(normalized)) return;

		var prefix = '';
		var rest = normalized;
		var colonIdx = normalized.indexOf(':/');
		if (colonIdx != -1)
		{
			prefix = normalized.substr(0, colonIdx + 2);
			rest = normalized.substr(colonIdx + 2);
		}

		var parts = rest.split('/');
		var current = prefix;
		for (part in parts)
		{
			if (part == '') continue;
			current = (current.endsWith('/') || current == '') ? (current + part) : (current + '/' + part);
			try
			{
				if (!FileSystem.exists(current)) FileSystem.createDirectory(current);
			}
			catch (e:Dynamic) {}
		}
		#end
	}

	/**
	 * Converts relative asset paths to Switch romfs:/ paths when appropriate.
	 */
	public static inline function toRomfsPath(path:String):String
	{
		#if switch
		if (path == null) return '';
		if (path.startsWith('romfs:/') || path.startsWith('sdmc:/')) return path;
		var clean = path.startsWith('./') ? path.substr(2) : path;
		if (clean.startsWith('/')) clean = clean.substr(1);
		return ROMFS_ROOT + clean;
		#else
		return path;
		#end
	}

	public static inline function isRunningAsApplet():Bool
	{
		#if switch
		var isLimitedApplet:Bool = false;
		untyped __cpp__('
			AppletType at = appletGetAppletType();
			{0} = (at == AppletType_LibraryApplet || at == AppletType_OverlayApplet);
		', isLimitedApplet);
		return isLimitedApplet;
		#else
		return false;
		#end
	}

	public static inline function isConsoleDocked():Bool
	{
		#if switch
		return FlxSwitch.isConsoleDocked;
		#else
		return false;
		#end
	}

	/**
	 * Toggle Horizon OS fast-load CPU mode (1785 MHz vs 1020 MHz stock). libnx documents
	 * that this mode also throttles the GPU to minimum, so callers should disable it before rendering.
	 * Safe no-op on emulators (Ryujinx) or non-Switch targets.
	 */
	public static function setCpuBoost(enabled:Bool):Void
	{
		#if switch
		if (_boostActive == enabled) return;
		_boostActive = enabled;
		untyped __cpp__('appletSetCpuBoostMode({0} ? ApmCpuBoostMode_FastLoad : ApmCpuBoostMode_Normal)', enabled);
		funkin.backend.Logger.log(enabled
			? 'Switch fast-load CPU mode enabled; GPU is throttled to minimum'
			: 'Switch fast-load CPU mode disabled; normal GPU performance restored',
			funkin.backend.Logger.Severity.NOTICE);
		#end
	}

	/**
	 * Opens Nintendo Switch native Software Keyboard applet (for secret codes, etc.).
	 * Returns entered string or null if cancelled / unavailable.
	 */
	public static function showSoftwareKeyboard(initialText:String = '', headerText:String = 'Enter text', maxLength:Int = 32):Null<String>
	{
		#if switch
		var outText:String = null;
		var initStr:String = initialText != null ? initialText : '';
		var hdrStr:String = headerText != null ? headerText : '';
		var maxLen:Int = maxLength > 0 ? maxLength : 32;
		untyped __cpp__('
			SwkbdConfig kbd;
			char tmpoutstr[256] = {};
			Result rc = swkbdCreate(&kbd, 0);
			if (R_SUCCEEDED(rc)) {
				swkbdConfigMakePresetDefault(&kbd);
				swkbdConfigSetHeaderText(&kbd, {0}.c_str());
				swkbdConfigSetInitialText(&kbd, {1}.c_str());
				swkbdConfigSetStringLenMax(&kbd, {2} < 255 ? {2} : 255);
				rc = swkbdShow(&kbd, tmpoutstr, sizeof(tmpoutstr));
				if (R_SUCCEEDED(rc)) {
					{3} = ::String(tmpoutstr);
				}
				swkbdClose(&kbd);
			}
		', hdrStr, initStr, maxLen, outText);
		return outText;
		#else
		return null;
		#end
	}
}
