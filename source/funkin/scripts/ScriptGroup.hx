package funkin.scripts;

import extensions.hscript.Sharables;
import extensions.hscript.InterpEx;

import flixel.util.FlxDestroyUtil;
import flixel.util.FlxDestroyUtil.IFlxDestroyable;

/**
 * Container of `FunkinScript` instances
 * 
 * idea from friens static fyr thanks
 */
@:nullSafety(Strict)
class ScriptGroup implements IFlxDestroyable
{
	public var scriptShareables:Sharables = new Sharables();
	
	/**
	 * Global interp parent applied to all scripts in the group
	 */
	public var parent(default, set):Dynamic;
	
	function set_parent(value:Dynamic)
	{
		parent = value;
		@:privateAccess
		for (i in members)
		{
			final interp:InterpEx = cast i.interp;
			if (interp.parent != parent)
			{
				interp.parent = parent;
				interp.sharedFields = scriptShareables;
			}
		}
		
		return parent;
	}
	
	/**
	 * array of all `FunkinScript` instances
	 */
	public var members:Array<FunkinScript> = [];
	var _eventCache:Map<String, Array<FunkinScript>> = [];
	
	public function new(?parent:Dynamic)
	{
		@:privateAccess
		if (FlxG.game != null)
		{
			parent ??= FlxG.state;
		}
		
		@:bypassAccessor this.parent = parent;
	}
	
	/**
	 * Adds a new script to the group
	 * @param script 
	 */
	public function addScript(script:Null<FunkinScript>, allowDupeNames:Bool = false):Bool
	{
		if (script == null || (!allowDupeNames && exists(script.name))) return false;
		
		@:privateAccess
		final interp:InterpEx = cast script.interp;
		if (interp.parent != parent) interp.parent = parent;
		interp.sharedFields = scriptShareables;
		members.push(script);
		_eventCache.clear();
		return true;
	}
	
	@:inheritDoc(funkin.scripts.FunkinScript.set)
	public function set(varName:String, arg:Dynamic)
	{
		for (i in members)
		{
			i.set(varName, arg);
		}
	}
	
	public inline function hasEvent(event:String):Bool
	{
		return _getListeners(event).length > 0;
	}

	function _getListeners(event:String):Array<FunkinScript>
	{
		var list = _eventCache.get(event);
		if (list == null)
		{
			list = [];
			for (i in members)
			{
				if (i != null && i.exists(event)) list.push(i);
			}
			_eventCache.set(event, list);
		}
		return list;
	}

	@:inheritDoc(funkin.scripts.FunkinScript.call)
			public function call(event:String, ?args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>):Dynamic
	{
		final list = _getListeners(event);
		if (list.length == 0) return ScriptConstants.CONTINUE_FUNC;
		
		var returnVal:Dynamic = ScriptConstants.CONTINUE_FUNC;
		
		for (i in list)
		{
			if (exclusions != null && exclusions.contains(i.name)) continue;
			
			var ret:Dynamic = i.callValue(event, args);
			
			if (ret != null)
			{
				if (ScriptConstants.halting(ret) && !ignoreStops) return ret;
				
				if (ret != ScriptConstants.CONTINUE_FUNC) returnVal = ret;
			}
		}
		
		return returnVal;
	}
	
	/**
	 * returns a script by name. returns `null` if it cannot be found
	 */
	public function getScript(name:String):Null<FunkinScript>
	{
		for (script in members)
			if (script.name == name) return script;
			
		return null;
	}
	
	/**
	 * Is true if a script with the given name exists
	 */
	public function exists(name:String):Bool
	{
		for (script in members)
			if (script.name == name) return true;
		return false;
	}
	
	/**
	 * Destroys all members
	 */
	public function destroy()
	{
		scriptShareables.clear();
		@:nullSafety(Off)
		scriptShareables = null;
		members = FlxDestroyUtil.destroyArray(members);
		_eventCache.clear();
		@:bypassAccessor parent = null;
	}
	
	public function clear(callOnDestroy:Bool = true)
	{
		if (callOnDestroy) call('onDestroy', null, true);
		for (i in 0...members.length)
		{
			var script = members[0];
			members.remove(script);
			script.destroy();
		}
		_eventCache.clear();
	}
}
