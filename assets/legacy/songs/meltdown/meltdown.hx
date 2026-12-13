var video:FunkinVideoSprite;

function onLoad()
{
	videoCutscene('week1/meltdown');
}

function onCreatePost()
{
	video = new FunkinVideoSprite(0, 0, false);
	insert(0, video);
	video.onFormat(() -> {
		video.camera = camOther;
		video.setGraphicSize(0, FlxG.height);
		video.updateHitbox();
		video.screenCenter();
	});
	if (isStoryMode || !videoCheckStory || repeatedCutscenes) songEndCallback = meltEnd;
}

function onEvent(eventName, value1, value2)
{
	switch (eventName)
	{
		case 'Meltdown Video':
			if (boyfriend.curCharacter == 'bf-ghost') meltdownVid();
	}
}

function onUpdate()
{
	if (FlxG.keys.justPressed.Q && ClientPrefs.inDevMode)
	{
		setSongTime(143 * 1000);
		clearNotesBefore(Conductor.songPosition);
	}
}

function meltEnd()
{
	canPause = false;
	camOther.bgColor = FlxColor.BLACK;
	
	videoCheckStory = false;
	PlayState.seenCutscene = false;
	videoCutscene('week1/post-week1', false, true, function() {
		endSong();
	});
	PlayState.seenCutscene = true;
	
	textFade();
}

function meltdownVid()
{
	if (ClientPrefs.lowQuality) return;
	if (video.load(Paths.video(Paths.sanitize('week1/meltdownEnd')))) video.delayAndStart();
}
