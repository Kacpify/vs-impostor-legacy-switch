package funkin.game.modchart;

import funkin.game.modchart.events.ModEvent;
import funkin.game.modchart.events.BaseEvent;

class EventTimeline
{
	public var modEvents:Map<String, Array<ModEvent>> = [];
	public var events:Array<BaseEvent> = [];
	private var activeModNames:Array<String> = [];
	private var finishedModEvents:Array<ModEvent> = [];
	private var finishedEvents:Array<BaseEvent> = [];
	private var updateDepth:Int = 0;
	
	public function new() {}
	
	public function addMod(modName:String) modEvents.set(modName, []);
	
	public function addEvent(event:BaseEvent)
	{
		if ((event is ModEvent))
		{
			var modEvent:ModEvent = cast event;
			var name = modEvent.modName;
			if (!modEvents.exists(name)) addMod(name);
			
			final schedule = modEvents.get(name);
			if (!schedule.contains(modEvent)) schedule.push(modEvent);
			if (!activeModNames.contains(name)) activeModNames.push(name);
			
			schedule.sort((a, b) -> Std.int(a.executionStep - b.executionStep));
		}
		else if (!events.contains(event))
		{
			events.push(event);
			events.sort((a, b) -> Std.int(a.executionStep - b.executionStep));
		}
	}
	
	public function update(step:Float)
	{
		if (activeModNames.length == 0 && events.length == 0) return;

		// A callback may update this timeline recursively. Keep that uncommon
		// case independent while reusing the buffers on normal frames.
		final modGarbage:Array<ModEvent> = updateDepth == 0 ? finishedModEvents : [];
		final eventGarbage:Array<BaseEvent> = updateDepth == 0 ? finishedEvents : [];
		updateDepth++;
		var idx:Int = 0;
		while (idx < activeModNames.length)
		{
			final modName = activeModNames[idx];
			modGarbage.resize(0);
			var schedule = modEvents.get(modName);
			if (schedule == null || schedule.length == 0)
			{
				activeModNames.splice(idx, 1);
				continue;
			}
			for (event in schedule)
			{
				if (event.finished) modGarbage.push(event);
				if (event.ignoreExecution || event.finished) continue;
				if (step >= event.executionStep) event.run(step);
				else break;
				if (event.finished) modGarbage.push(event);
			}
			for (trash in modGarbage)
				schedule.remove(trash);
			if (schedule.length == 0) activeModNames.splice(idx, 1);
			else idx++;
		}
		
		eventGarbage.resize(0);
		for (event in events)
		{
			if (event.finished) eventGarbage.push(event);
			if (event.ignoreExecution || event.finished) continue;
			if (step >= event.executionStep) event.run(step);
			else break;
			if (event.finished) eventGarbage.push(event);
		}
		for (trash in eventGarbage)
			events.remove(trash);
		updateDepth--;
	}
}
