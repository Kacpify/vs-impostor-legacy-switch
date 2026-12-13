package funkin;

import haxe.io.Bytes;

import openfl.media.Sound;
import openfl.utils.AssetType;
import openfl.display.BitmapData;
import openfl.Assets;

import flixel.graphics.FlxGraphic;
import flixel.system.FlxAssets;

import funkin.backend.FunkinCache;

/**
 * backend for retrieving and caching assets
 */
@:nullSafety(Strict)
class FunkinAssets
{
	/**
	 * Handles the caching of assets collected through `Paths` 
	 */
	public static final cache:FunkinCache = new FunkinCache();

	public static function configureSwitchAssetLoading():Void
	{
		#if switch
		animate.FlxAnimateAssets.exists = switchAnimateExists;
		animate.FlxAnimateAssets.getText = switchAnimateGetText;
		animate.FlxAnimateAssets.getBytes = switchAnimateGetBytes;
		animate.FlxAnimateAssets.getBitmapData = switchAnimateGetBitmapData;
		animate.FlxAnimateAssets.list = switchAnimateList;
		Logger.log('FlxAnimate loader configured for Switch RomFS assets', NOTICE);
		#end
	}

	#if switch
	static function switchAnimateExists(path:String, _type:animate.FlxAnimateAssets.AssetType):Bool
	{
		path = resolvePath(path);
		return FileSystem.exists(path) || Assets.exists(path);
	}

	static function switchAnimateGetText(path:String):String
	{
		path = resolvePath(path);
		if (FileSystem.exists(path)) return File.getContent(path);
		if (Assets.exists(path)) return Assets.getText(path);
		throw 'Could not load FlxAnimate text at [$path]';
	}

	static function switchAnimateGetBytes(path:String):Bytes
	{
		path = resolvePath(path);
		if (FileSystem.exists(path)) return File.getBytes(path);
		if (Assets.exists(path)) return Assets.getBytes(path);
		throw 'Could not load FlxAnimate bytes at [$path]';
	}

	static function switchAnimateGetBitmapData(path:String):BitmapData
	{
		path = resolvePath(path);
		if (FileSystem.exists(path)) return BitmapData.fromFile(path);
		if (Assets.exists(path)) return Assets.getBitmapData(path);
		throw 'Could not load FlxAnimate image at [$path]';
	}

	static function switchAnimateList(path:String, ?_type:animate.FlxAnimateAssets.AssetType, ?_library:String,
			includeSubDirectories:Bool = false):Array<String>
	{
		path = resolvePath(path);
		final result:Array<String> = [];
		if (!FileSystem.exists(path) || !FileSystem.isDirectory(path)) return result;
		for (entry in FileSystem.readDirectory(path))
		{
			final entryPath = '$path/$entry';
			if (includeSubDirectories && isDirectory(entryPath))
			{
				for (child in switchAnimateList(entryPath, null, null, true))
					result.push('$entry/$child');
			}
			else if (!FileSystem.isDirectory(entryPath))
			{
				result.push(entry);
			}
		}
		return result;
	}
	#end
	
	/**
	 * Safer alternative to directly using `haxe.Json.parse`
	 */
	public static function parseJson(content:String, ?pos:haxe.PosInfos):Null<Any>
	{
		try
		{
			return haxe.Json.parse(content);
		}
		catch (e)
		{
			Logger.log('failed to parse content\nException: ${e.message}', WARN, false, pos);
			return null;
		}
	}
	
	/**
	 * Parses a json using the json5 format.
	 */
	public static function parseJson5(content:String, ?pos:haxe.PosInfos):Null<Any>
	{
		try
		{
			#if json5hx
			return haxe.Json5.parse(content);
			#else
			return haxe.Json.parse(content);
			#end
		}
		catch (e)
		{
			Logger.log('failed to parse content\nException: ${e.message}', WARN, false, pos);
			return null;
		}
	}
	
	static function resolvePath(path:String):String
	{
		#if switch
		if (path != null && !FileSystem.exists(path))
		{
			final romPath = funkin.nx.SwitchSystem.toRomfsPath(path);
			if (FileSystem.exists(romPath)) return romPath;
		}
		#end
		return path;
	}

	/**
	 * Retrieves the Bytes of a given file from its path
	 */
	public static function getBytes(path:String):Bytes
	{
		path = resolvePath(path);
		#if (MODS_ALLOWED || ASSET_REDIRECT)
		if (FileSystem.exists(path)) return File.getBytes(path);
		#end
		if (Assets.exists(path)) return Assets.getBytes(path);
		else
		{
			throw 'Couldnt find file at path [$path]';
		}
	}
	
	/**
	 * Retrieves the content of a given file from its path
	 */
	public static function getContent(path:String):String
	{
		path = resolvePath(path);
		#if (MODS_ALLOWED || ASSET_REDIRECT)
		if (FileSystem.exists(path)) return File.getContent(path);
		else
		#end
		if (Assets.exists(path)) return Assets.getText(path);
		else
		{
			throw 'Couldnt find file at path [$path]';
		}
	}
	
	/**
	 * Retrives a bitmap instance from path.
	 * 
	 * Will return null in the case it cannot be found.
	 */
	public static function getBitmapData(path:String, useCache:Bool = true):Null<BitmapData>
	{
		path = resolvePath(path);
		var bitmap:Null<BitmapData> = null;
		#if (MODS_ALLOWED || ASSET_REDIRECT) if (FileSystem.exists(path)) bitmap = BitmapData.fromFile(path);
		else #end if (Assets.exists(path, IMAGE)) bitmap = Assets.getBitmapData(path, useCache);
		
		return bitmap;
	}
	
	/**
	 *	Returns whether a given path exists.
	 */
	public static function exists(path:String, ?type:AssetType):Bool
	{
		path = resolvePath(path);
		#if (MODS_ALLOWED || ASSET_REDIRECT)
		if (FileSystem.exists(path)) return true;
		else
		#end
		if (Assets.exists(path, type)) return true;
		else return false;
	}
	
	/**
	 * Reads a given directory and returns all file names inside.
	 * 
	 * if it could not be found, an empty array will be returned.
	 */
	public static function readDirectory(directory:String):Array<String>
	{
		directory = resolvePath(directory);
		#if (MODS_ALLOWED || ASSET_REDIRECT)
		return FileSystem.exists(directory) && FileSystem.isDirectory(directory) ? FileSystem.readDirectory(directory) : [];
		#else
		if (directory.trim().length == 0) return [];
		var dir = Assets.list().filter(string -> string.contains(directory));
		return dir.map(string -> string.replace(directory, '').replace('/', ''));
		#end
	}
	
	public static function isDirectory(directory:String):Bool
	{
		directory = resolvePath(directory);
		#if (MODS_ALLOWED || ASSET_REDIRECT)
		return FileSystem.exists(directory) && FileSystem.isDirectory(directory);
		#else
		// this method is a bit chopped...
		if (directory.trim().length == 0) return false;
		return Assets.list().filter(path -> return path != directory && path.startsWith(directory)).length != 0;
		#end
	}
	
	/**
	 * retrieves a flxgraphic instance from key.
	 * 
	 * @param useCache Retrieves from the cache if possible. Otherwise, it will be cached
	 * @param allowGPU If true and is enabled in settings, the graphic will be cached on in video memory
	 */
	public static function getGraphicUnsafe(key:String, useCache:Bool = true, allowGPU:Bool = true):Null<FlxGraphic>
	{
		if (useCache && cache.currentTrackedGraphics.exists(key))
		{
			cache.localTrackedAssets.push(key);
			return cache.currentTrackedGraphics.get(key);
		}
		
		var bitmap:Null<BitmapData> = getBitmapData(key);
		
		if (bitmap != null)
		{
			return cache.cacheBitmap(key, bitmap, allowGPU);
		}
		
		return null;
	}
	
	/**
	 * retrieves a flxgraphic instance from key.
	 * 
	 * @param useCache Retrieves from the cache if possible. Otherwise, it will be cached
	 * @param allowGPU If true and is enabled in settings, the graphic will be cached on in video memory
	 */
	public static function getGraphic(key:String, useCache:Bool = true, allowGPU:Bool = true):FlxGraphic
	{
		final graphic:Null<FlxGraphic> = getGraphicUnsafe(key, useCache, allowGPU);
		
		if (graphic != null)
		{
			return graphic;
		}
		
		Logger.log('graphic ($key) was not found. Returning flixel-logo instead', WARN);
		
		return FlxG.bitmap.add('flixel/images/logo/default.png');
	}
	
	/**
	 * Retrives a Sound instance from key.
	 * 
	 * If the sound could not be found, a beep sound will be given in place.
	 * 
	 * @param useCache Retrieves from the cache if possible. Otherwise, it will be cached
	 */
	public static function getSound(key:String, useCache:Bool = true):Sound
	{
		final sound:Null<Sound> = getSoundUnsafe(key, useCache);
		
		if (sound != null)
		{
			return sound;
		}
		
		Logger.log('sound ($key) was not found. Returning beep instead', WARN);
		
		return FlxAssets.getSoundAddExtension('flixel/sounds/beep');
	}
	
	/**
	 * Retrives a Sound instance from key.
	 * 
	 * If the sound could not be found, null will be returned.
	 * 
	 * @param useCache Retrieves from the cache if possible. Otherwise, it will be cached
	 */
	public static function getSoundUnsafe(key:String, useCache:Bool = true):Null<Sound>
	{
		if (useCache && cache.currentTrackedSounds.exists(key))
		{
			cache.localTrackedAssets.push(key);
			return cache.currentTrackedSounds.get(key);
		}
		
		var sound:Null<Sound> = null;
		final resolvedKey = resolvePath(key);
		
		#if (MODS_ALLOWED || ASSET_REDIRECT) if (FileSystem.exists(resolvedKey)) sound = Sound.fromFile(resolvedKey);
		else #end if (Assets.exists(key, SOUND)) sound = Assets.getSound(key, true);
		
		if (sound != null)
		{
			cache.cacheSound(key, sound);
		}
		else
		{
			Logger.log('Failed to load sound [$resolvedKey]', WARN);
		}
		
		return sound;
	}
	
	/**
	 * Constructs a Sound instance out of a `OGG Vorbis` file providing dramatically faster load times on larger files.
	 * 
	 * These do not support `.wav` and should be using sparingly
	 */
	public static function getVorbisSound(key:String):Null<Sound>
	{
		if (key.extension() != 'ogg') return null;
		
		#if !lime_vorbis
		Logger.log('Vorbis streaming is unavailable for [$key]', WARN);
		return null;
		#else
		final vorbisFile = lime.media.vorbis.VorbisFile.fromFile(resolvePath(key));
		
		if (vorbisFile == null)
		{
			Logger.log('Failed to open Vorbis stream [$key]', WARN);
			return null;
		}
		
		final buffer = lime.media.AudioBuffer.fromVorbisFile(vorbisFile);
		if (buffer == null)
		{
			Logger.log('Failed to decode Vorbis stream [$key]', WARN);
			return null;
		}
		
		return Sound.fromAudioBuffer(buffer);
		#end
	}
}
