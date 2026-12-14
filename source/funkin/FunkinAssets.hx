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
		buildSwitchFsIndex();
		Logger.log('FlxAnimate loader & Switch FS index configured', NOTICE);
		#end
	}

	#if switch
	static var _romfsIndexed:Bool = false;
	static final _romfsFiles:Map<String, Bool> = [];
	static final _romfsDirs:Map<String, Array<String>> = [];

	static var _sdModsIndexed:Bool = false;
	static var _sdModsHasAnyFiles:Bool = false;
	static final _sdModFiles:Map<String, Bool> = [];
	static final _sdModDirs:Map<String, Array<String>> = [];

	static inline function normalizeFsPath(path:String):String
	{
		var p = path.replace('\\', '/');
		while (p.indexOf('//') != -1)
		{
			final idx = p.indexOf(':/');
			if (idx != -1)
			{
				final prefix = p.substr(0, idx + 2);
				final rest = p.substr(idx + 2).replace('//', '/');
				p = prefix + rest;
			}
			else
			{
				p = p.replace('//', '/');
			}
		}
		if (p.length > 1 && p.endsWith('/') && !p.endsWith(':/')) p = p.substr(0, p.length - 1);
		return p;
	}

	static function indexDirectoryRecursive(dir:String, fileMap:Map<String, Bool>, dirMap:Map<String, Array<String>>):Bool
	{
		final normDir = normalizeFsPath(dir);
		if (!FileSystem.exists(normDir) || !FileSystem.isDirectory(normDir)) return false;

		var entries:Array<String>;
		try
		{
			entries = FileSystem.readDirectory(normDir);
		}
		catch (e:Dynamic)
		{
			return false;
		}

		dirMap.set(normDir, entries);
		var anyFile:Bool = false;
		for (entry in entries)
		{
			final child = normDir.endsWith(':/') ? (normDir + entry) : ('$normDir/$entry');
			if (FileSystem.isDirectory(child))
			{
				if (indexDirectoryRecursive(child, fileMap, dirMap)) anyFile = true;
			}
			else
			{
				fileMap.set(child, true);
				anyFile = true;
			}
		}
		return anyFile;
	}

	public static function buildSwitchFsIndex():Void
	{
		if (!_romfsIndexed)
		{
			_romfsFiles.clear();
			_romfsDirs.clear();
			indexDirectoryRecursive('romfs:/assets', _romfsFiles, _romfsDirs);
			indexDirectoryRecursive('romfs:/content', _romfsFiles, _romfsDirs);
			_romfsIndexed = true;
		}
		refreshSdModIndex();
	}

	public static function refreshSdModIndex():Void
	{
		_sdModFiles.clear();
		_sdModDirs.clear();
		_sdModsHasAnyFiles = indexDirectoryRecursive(funkin.nx.SwitchSystem.SD_MODS_DIR, _sdModFiles, _sdModDirs);
		_sdModsIndexed = true;
	}

	public static inline function hasSdModFiles():Bool
	{
		return !_sdModsIndexed || _sdModsHasAnyFiles;
	}

	public static function fsExistsFast(path:String):Bool
	{
		if (path == null || path.length == 0) return false;
		final norm = normalizeFsPath(path);
		if (_romfsIndexed && norm.startsWith('romfs:/'))
		{
			return _romfsFiles.exists(norm) || _romfsDirs.exists(norm);
		}
		if (_sdModsIndexed && (norm == funkin.nx.SwitchSystem.SD_MODS_DIR || norm.startsWith(funkin.nx.SwitchSystem.SD_MODS_DIR + '/')))
		{
			if (!_sdModsHasAnyFiles) return norm == funkin.nx.SwitchSystem.SD_MODS_DIR && _sdModDirs.exists(norm);
			return _sdModFiles.exists(norm) || _sdModDirs.exists(norm);
		}
		return FileSystem.exists(norm);
	}

	public static function fsIsDirectoryFast(path:String):Bool
	{
		if (path == null || path.length == 0) return false;
		final norm = normalizeFsPath(path);
		if (_romfsIndexed && norm.startsWith('romfs:/'))
		{
			return _romfsDirs.exists(norm);
		}
		if (_sdModsIndexed && (norm == funkin.nx.SwitchSystem.SD_MODS_DIR || norm.startsWith(funkin.nx.SwitchSystem.SD_MODS_DIR + '/')))
		{
			return _sdModDirs.exists(norm);
		}
		return FileSystem.exists(norm) && FileSystem.isDirectory(norm);
	}

	public static function fsReadDirectoryFast(path:String):Array<String>
	{
		if (path == null || path.length == 0) return [];
		final norm = normalizeFsPath(path);
		if (_romfsIndexed && norm.startsWith('romfs:/'))
		{
			final cached = _romfsDirs.get(norm);
			return cached != null ? cached.copy() : [];
		}
		if (_sdModsIndexed && (norm == funkin.nx.SwitchSystem.SD_MODS_DIR || norm.startsWith(funkin.nx.SwitchSystem.SD_MODS_DIR + '/')))
		{
			final cached = _sdModDirs.get(norm);
			return cached != null ? cached.copy() : [];
		}
		return FileSystem.exists(norm) && FileSystem.isDirectory(norm) ? FileSystem.readDirectory(norm) : [];
	}

	/**
	 * Decodes and premultiplies multiple PNG files in parallel across the Nintendo Switch's
	 * 3 application CPU cores, then uploads them to OpenGL on the main thread.
	 */
	@:nullSafety(Off)
	public static function preloadImagesParallel(keys:Array<String>, allowGPU:Bool = true):Void
	{
		if (keys == null || keys.length == 0) return;

		final pendingKeys:Array<String> = [];
		final pendingPaths:Array<String> = [];
		final seen:Map<String, Bool> = [];

		for (key in keys)
		{
			if (key == null || key.length == 0 || seen.exists(key)) continue;
			seen.set(key, true);
			if (cache.currentTrackedGraphics.exists(key))
			{
				cache.markTracked(key);
				continue;
			}
			final resolved = resolvePath(key);
			if (fsExistsFast(resolved))
			{
				pendingKeys.push(key);
				pendingPaths.push(resolved);
			}
		}

		final total = pendingKeys.length;
		if (total == 0) return;

		// For a single image, decode directly without thread spawn overhead.
		if (total == 1)
		{
			getGraphicUnsafe(pendingKeys[0], true, allowGPU);
			return;
		}

		final decoded:Array<Null<lime.graphics.Image>> = [for (_ in 0...total) null];
		final nextIndexMutex = new sys.thread.Mutex();
		final doneLock = new sys.thread.Lock();
		var nextIndex:Int = 0;

		final workerCount:Int = total < 3 ? total : 3;
		for (_ in 0...workerCount)
		{
			sys.thread.Thread.create(() -> {
				while (true)
				{
					nextIndexMutex.acquire();
					final idx = nextIndex++;
					nextIndexMutex.release();
					if (idx >= total) break;

					try
					{
						final img = lime.graphics.Image.fromFile(pendingPaths[idx]);
						if (img != null && img.transparent && !img.premultiplied)
						{
							img.premultiplied = true;
						}
						decoded[idx] = img;
					}
					catch (e:Dynamic)
					{
						decoded[idx] = null;
					}
				}
				doneLock.release();
			});
		}

		for (_ in 0...workerCount)
		{
			doneLock.wait();
		}

		for (i in 0...total)
		{
			final img = decoded[i];
			if (img != null)
			{
				final bmp = BitmapData.fromImage(img);
				if (bmp != null)
				{
					cache.cacheBitmap(pendingKeys[i], bmp, allowGPU);
				}
			}
		}
	}

	static function switchAnimateExists(path:String, _type:animate.FlxAnimateAssets.AssetType):Bool
	{
		path = resolvePath(path);
		return fsExistsFast(path) || Assets.exists(path);
	}

	static function switchAnimateGetText(path:String):String
	{
		path = resolvePath(path);
		if (fsExistsFast(path)) return File.getContent(path);
		if (Assets.exists(path)) return Assets.getText(path);
		throw 'Could not load FlxAnimate text at [$path]';
	}

	static function switchAnimateGetBytes(path:String):Bytes
	{
		path = resolvePath(path);
		if (fsExistsFast(path)) return File.getBytes(path);
		if (Assets.exists(path)) return Assets.getBytes(path);
		throw 'Could not load FlxAnimate bytes at [$path]';
	}

	static function switchAnimateGetBitmapData(path:String):BitmapData
	{
		path = resolvePath(path);
		if (fsExistsFast(path)) return BitmapData.fromFile(path);
		if (Assets.exists(path)) return Assets.getBitmapData(path);
		throw 'Could not load FlxAnimate image at [$path]';
	}

	static function switchAnimateList(path:String, ?_type:animate.FlxAnimateAssets.AssetType, ?_library:String,
			includeSubDirectories:Bool = false):Array<String>
	{
		path = resolvePath(path);
		final result:Array<String> = [];
		if (!fsIsDirectoryFast(path)) return result;
		for (entry in fsReadDirectoryFast(path))
		{
			final entryPath = '$path/$entry';
			if (includeSubDirectories && fsIsDirectoryFast(entryPath))
			{
				for (child in switchAnimateList(entryPath, null, null, true))
					result.push('$entry/$child');
			}
			else if (!fsIsDirectoryFast(entryPath))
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
		if (path != null)
		{
			if (path.startsWith('romfs:/') || path.startsWith('sdmc:/')) return path;
			if (!fsExistsFast(path))
			{
				final romPath = funkin.nx.SwitchSystem.toRomfsPath(path);
				if (fsExistsFast(romPath)) return romPath;
			}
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
		if (#if switch fsExistsFast(path) #else FileSystem.exists(path) #end) return File.getBytes(path);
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
		if (#if switch fsExistsFast(path) #else FileSystem.exists(path) #end) return File.getContent(path);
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
		#if (MODS_ALLOWED || ASSET_REDIRECT) if (#if switch fsExistsFast(path) #else FileSystem.exists(path) #end) bitmap = BitmapData.fromFile(path);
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
		if (#if switch fsExistsFast(path) #else FileSystem.exists(path) #end) return true;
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
		return #if switch fsReadDirectoryFast(directory) #else (FileSystem.exists(directory) && FileSystem.isDirectory(directory) ? FileSystem.readDirectory(directory) : []) #end;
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
		return #if switch fsIsDirectoryFast(directory) #else (FileSystem.exists(directory) && FileSystem.isDirectory(directory)) #end;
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
			cache.markTracked(key);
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
			cache.markTracked(key);
			return cache.currentTrackedSounds.get(key);
		}
		
		var sound:Null<Sound> = null;
		final resolvedKey = resolvePath(key);
		
		#if (MODS_ALLOWED || ASSET_REDIRECT) if (#if switch fsExistsFast(resolvedKey) #else FileSystem.exists(resolvedKey) #end) sound = Sound.fromFile(resolvedKey);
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
	public static function getVorbisSound(key:String, useCache:Bool = true):Null<Sound>
	{
		if (key.extension() != 'ogg') return null;

		if (useCache && cache.currentTrackedSounds.exists(key))
		{
			cache.markTracked(key);
			return cache.currentTrackedSounds.get(key);
		}
		
		#if !lime_vorbis
		Logger.log('Vorbis streaming is unavailable for [$key]', WARN);
		return null;
		#else
		final resolved = resolvePath(key);
		if (#if switch !fsExistsFast(resolved) #else !FileSystem.exists(resolved) #end) return null;

		#if switch
		// AudioBuffer.fromFileStream opens a fresh VorbisFile per AudioSource and caches pcmTotal
		// for instant O(1) Sound.length, avoiding shared-handle bugs and full-file PCM decode.
		final buffer = lime.media.AudioBuffer.fromFileStream(resolved);
		#else
		final vorbisFile = lime.media.vorbis.VorbisFile.fromFile(resolved);
		if (vorbisFile == null)
		{
			Logger.log('Failed to open Vorbis stream [$key]', WARN);
			return null;
		}
		final buffer = lime.media.AudioBuffer.fromVorbisFile(vorbisFile);
		#end

		if (buffer == null)
		{
			Logger.log('Failed to open Vorbis stream [$key]', WARN);
			return null;
		}
		
		final sound = Sound.fromAudioBuffer(buffer);
		if (sound != null && useCache) cache.cacheSound(key, sound);
		return sound;
		#end
	}
}
