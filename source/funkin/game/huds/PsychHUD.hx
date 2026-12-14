package funkin.game.huds;

import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxObject;
import flixel.util.FlxStringUtil;

import funkin.objects.Bar;
import funkin.objects.HealthIcon;

// if the hud resembles psych u can just extend this instead of base
@:access(funkin.states.PlayState)
class PsychHUD extends BaseHUD
{
	var ratingGraphic:FlxSprite;
	var ratingNumGroup:FlxTypedGroup<FlxSprite>;
	
	var healthBar:Bar;
	var healthLerp:Float = 1;
	var iconP1:HealthIcon;
	var iconP2:HealthIcon;
	var scoreTxt:FlxText;
	
	var timeTxt:FlxText;
	var timeBar:Bar;
	
	var ratingPrefix:String = "";
	var ratingSuffix:String = '';
	var textDivider = '|';
	var showRating:Bool = true;
	var showRatingNum:Bool = true;
	var showCombo:Bool = true;
	var updateIconPos:Bool = true;
	var updateIconScale:Bool = true;
	var updateIconAnimation:Bool = true;
	
	var pixelZoom:Float = 6;
	
	public var minCombos:Int = 3;
	public var ratingPop:Float = (.785 / .7); // tuff numbers bro
	public var combosPop:Float = (.6 / .5);
	public var ratingScale:Float = .7;
	public var combosScale:Float = .5;
	
	var scoreNames:Array<String> = [];
	
	var rankStyle:String = 'Both';
	
	override function init()
	{
		name = 'PSYCH';
		scoreNames = [Lang.str('score'), Lang.str('misses'), Lang.str('accuracy'), Lang.str('rank')];
		rankStyle = ClientPrefs.hudRankDisplay;
		
		healthBar = new Bar(0, FlxG.height * (!ClientPrefs.downScroll ? 0.89 : 0.11), 'healthBar', function() return healthLerp, parent.healthBounds.min, parent.healthBounds.max);
		healthBar.screenCenter(X);
		healthBar.leftToRight = false;
		healthBar.visible = !ClientPrefs.hideHud;
		healthBar.alpha = ClientPrefs.healthBarAlpha;
		reloadHealthBarColors();
		add(healthBar);
		
		iconP1 = new HealthIcon(parent.boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.hideHud;
		iconP1.alpha = ClientPrefs.healthBarAlpha;
		add(iconP1);
		
		iconP2 = new HealthIcon(parent.dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.hideHud;
		iconP2.alpha = ClientPrefs.healthBarAlpha;
		add(iconP2);
		
		#if switch
		scoreTxt = new FlxText(0, healthBar.y + 40, 920, "", 20);
		scoreTxt.screenCenter(X);
		scoreTxt.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
		#else
		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		#end
		scoreTxt.borderSize = #if switch 2 #else 1.25 #end;
		scoreTxt.visible = !ClientPrefs.hideHud;
		add(scoreTxt);
		
		var showTime:Bool = (ClientPrefs.timeBarType != 'Disabled');
		#if switch
		timeTxt = new FlxText(0, 19, 360, "", 32);
		timeTxt.screenCenter(X);
		timeTxt.setFormat(Paths.DEFAULT_FONT, 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
		#else
		timeTxt = new FlxText(0, 19, FlxG.width, "", 32);
		timeTxt.setFormat(Paths.DEFAULT_FONT, 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		#end
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = parent.updateTime = showTime;
		if (ClientPrefs.downScroll) timeTxt.y = FlxG.height - 44;
		if (ClientPrefs.timeBarType == 'Song Name') timeTxt.text = PlayState.SONG.song.toUpperCase();
		
		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return parent.songPercent, 0, 1);
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		add(timeBar);
		add(timeTxt);
		
		if (PlayState.localVersusMode && !ClientPrefs.hideHud)
		{
			final badgeY:Float = ClientPrefs.downScroll ? (FlxG.height - 206) : 14;
			final p2Tag = funkin.states.LocalVersusLobbyState.versusCpuMode ? 'CPU  (LEFT)' : 'P2  (LEFT)';
			var p2Badge = new FlxText(76, badgeY, 440, p2Tag, 20);
			p2Badge.setFormat(Paths.font('vcr.ttf'), 20, 0xFFFF6B7A, LEFT, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
			p2Badge.borderSize = 2;
			add(p2Badge);

			var p1Badge = new FlxText(FlxG.width - 516, badgeY, 440, 'P1  (RIGHT)', 20);
			p1Badge.setFormat(Paths.font('vcr.ttf'), 20, 0xFF38E4FF, RIGHT, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
			p1Badge.borderSize = 2;
			add(p1Badge);
		}
		
		ratingGraphic = new FlxSprite();
		ratingGraphic.alpha = 0;
		add(ratingGraphic);
		
		ratingNumGroup = new FlxTypedGroup();
		add(ratingNumGroup);
		
		onUpdateScore(0, 0, 0);
		
		parent.scripts.set('healthBar', healthBar);
		parent.scripts.set('iconP1', iconP1);
		parent.scripts.set('iconP2', iconP2);
		parent.scripts.set('scoreTxt', scoreTxt);
		parent.scripts.set('timeBar', timeBar);
		parent.scripts.set('timeTxt', timeTxt);
		parent.scripts.set('ratingPrefix', ratingPrefix);
		parent.scripts.set('ratingSuffix', ratingSuffix);
		parent.scripts.set('ratingGraphic', ratingGraphic);
		parent.scripts.set('ratingNumGroup', ratingNumGroup);
		parent.scripts.set('healthLerp', healthLerp);
		
		if (PlayState.isPixelStage)
		{
			ratingPrefix = 'pixelUI/';
			ratingSuffix = '-pixel';
			
			ratingScale = combosScale = pixelZoom;
		}
		
		underlayOrder = switch (ClientPrefs.laneUnderlayStyle)
		{
			default: members.length;
			case 'B': members.indexOf(scoreTxt);
			case 'C': members.indexOf(healthBar);
		}
	}
	
	override function onSongStart()
	{
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
	}
	
	override function onUpdateScore(score:Int = 0, accuracy:Float = 0, misses:Int = 0, missed:Bool = false)
	{
		if (PlayState.localVersusMode)
		{
			final p1s = Std.int(parent.versusScore[0]);
			final p2s = Std.int(parent.versusScore[1]);
			final p1Tot = parent.versusHits[0] + parent.versusMisses[0];
			final p2Tot = parent.versusHits[1] + parent.versusMisses[1];
			final p1Acc = p1Tot > 0 ? Math.round((parent.versusRatingSum[0] / p1Tot) * 1000) / 10 : 100.0;
			final p2Acc = p2Tot > 0 ? Math.round((parent.versusRatingSum[1] / p2Tot) * 1000) / 10 : 100.0;
			final p2Lbl = funkin.states.LocalVersusLobbyState.versusCpuMode ? 'CPU' : 'P2';
			final diff = p1s - p2s;
			final lead = diff > 0 ? 'P1 +$diff' : (diff < 0 ? '$p2Lbl +${-diff}' : 'TIED');
			final vsLine = '$p2Lbl: $p2s (${p2Acc}%, ${parent.versusCombo[1]}x)   |   $lead   |   P1: $p1s (${p1Acc}%, ${parent.versusCombo[0]}x)\n';
			if (!missed) doScoreBop();
			#if switch
			_pendingScoreText = vsLine;
			final throttle = getHudThrottleInterval();
			if (missed || (p1Tot + p2Tot) <= 1 || throttle <= 0 || _scoreFlushCooldown <= 0)
			{
				scoreTxt.text = _pendingScoreText;
				_pendingScoreText = null;
				_scoreFlushCooldown = throttle;
			}
			#else
			scoreTxt.text = vsLine;
			#end
			return;
		}
		var rankText:String = getLetterRank(accuracy, misses);
		var endEntry:String;
		
		switch (rankStyle)
		{
			case 'Accuracy':
				endEntry = formatScoreField(scoreNames[2], (parent.totalPlayed != 0) ? '$accuracy% - ${parent.ratingFC}' : 'N/A');
			case 'Rank':
				endEntry = formatScoreField(scoreNames[3], (parent.totalPlayed != 0) ? rankText : 'N/A');
			default: // replace both with default
				endEntry = formatScoreField(scoreNames[2], (parent.totalPlayed != 0) ? '$accuracy%' : 'N/A')
					+ ' $textDivider '
					+ formatScoreField(scoreNames[3], (parent.totalPlayed != 0) ? rankText : 'N/A');
		}
		
		var missText = '${misses}' + (PlayState.missLimit ? '/${PlayState.totalMisses}' : '');
		final tempScore:String = formatScoreField(scoreNames[0], FlxStringUtil.formatMoney(score, false))
			+ (!parent.instakillOnMiss ? ' $textDivider ' + formatScoreField(scoreNames[1], missText) : "")
			+ ' $textDivider $endEntry';
			
		if (!missed && !parent.cpuControlled) doScoreBop();
		
		#if switch
		_pendingScoreText = '${tempScore}\n';
		final throttle = getHudThrottleInterval();
		if (missed || parent.totalPlayed <= 1 || throttle <= 0 || _scoreFlushCooldown <= 0)
		{
			scoreTxt.text = _pendingScoreText;
			_pendingScoreText = null;
			_scoreFlushCooldown = throttle;
		}
		#else
		scoreTxt.text = '${tempScore}\n';
		#end
	}
	
	static inline function formatScoreField(label:String, value:String):String
	{
		return Lang.hasSpecial('rightToLeft') ? '$value :$label' : '$label: $value';
	}
	
	function getLetterRank(acc:Float, misses:Int = 0):String
	{
		return Highscore.getLetterRank(acc, misses);
	}
	
	public function doScoreBop():Void
	{
		if (!ClientPrefs.scoreZoom) return;
		
		#if switch
		_scoreBopTimer = 0.2;
		scoreTxt.scale.set(1.075, 1.075);
		#else
		FlxTween.cancelTweensOf(scoreTxt.scale);
		scoreTxt.scale.set(1.075, 1.075);
		FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2);
		#end
	}
	
	public function updateIconsPosition()
	{
		if (!updateIconPos) return;
		
		final iconOffset:Int = 26;
		if (!healthBar.leftToRight)
		{
			iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
			iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
		}
		else
		{
			iconP1.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
			iconP2.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		}
	}
	
	public function updateIconsScale(elapsed:Float)
	{
		if (!updateIconScale) return;
		
		final mult:Float = MathUtil.decayLerp(iconP1.scale.x, 1, 9, elapsed);
		iconP1.scale.set(mult, mult);
		iconP1.updateHitbox();
		
		final mult:Float = MathUtil.decayLerp(iconP2.scale.x, 1, 9, elapsed);
		iconP2.scale.set(mult, mult);
		iconP2.updateHitbox();
	}
	
	public function updateIconsAnimation()
	{
		if (!updateIconAnimation) return;
		
		iconP1.updateIconAnim(healthBar.percent * 0.01);
		iconP2.updateIconAnim((100 - healthBar.percent) * 0.01);
	}
	
	public function reloadHealthBarColors()
	{
		var dad = parent.dad;
		var boyfriend = parent.boyfriend;
		if (!healthBar.leftToRight)
		{
			healthBar.setColors(dad.healthColour, boyfriend.healthColour);
		}
		else
		{
			healthBar.setColors(boyfriend.healthColour, dad.healthColour);
		}
	}
	
	public function flipBar()
	{
		healthBar.leftToRight = !healthBar.leftToRight;
		iconP1.flipX = !iconP1.flipX;
		iconP2.flipX = !iconP2.flipX;
	}
	
	private var lastDisplayedSecond:Int = -1;
	private var _ratingGraphicCache:Map<String, flixel.graphics.FlxGraphic> = [];
	private var _numGraphicCache:Array<Null<flixel.graphics.FlxGraphic>> = [for (_ in 0...10) null];
	private var _separatedScore:Array<Int> = [];
	#if switch
	static inline function getHudThrottleInterval():Float
	{
		return switch (ClientPrefs.switchHudThrottle)
		{
			case 'Instant': 0.0;
			case 'Ultra': 0.33;
			default: 0.20;
		};
	}

	private var _pendingScoreText:Null<String> = null;
	private var _scoreFlushCooldown:Float = 0;
	private var _scoreBopTimer:Float = 0;
	private var _ratingAnimTime:Float = -1;
	private var _ratingAlphaDelay:Float = 0;
	private var _numAnimTime:Float = -1;
	private var _numAlphaDelay:Float = 0;
	#end

	override function update(elapsed:Float)
	{
		healthLerp = FlxMath.lerp(healthLerp, parent.health, 0.15);
		
		updateIconsPosition();
		updateIconsScale(elapsed);
		updateIconsAnimation();
		
		#if switch
		if (_scoreFlushCooldown > 0) _scoreFlushCooldown -= elapsed;
		if (_pendingScoreText != null && _scoreFlushCooldown <= 0)
		{
			scoreTxt.text = _pendingScoreText;
			_pendingScoreText = null;
			_scoreFlushCooldown = getHudThrottleInterval();
		}
		if (_scoreBopTimer > 0)
		{
			_scoreBopTimer -= elapsed;
			if (_scoreBopTimer <= 0)
			{
				_scoreBopTimer = 0;
				scoreTxt.scale.set(1, 1);
			}
			else
			{
				final s = 1.0 + 0.075 * (_scoreBopTimer / 0.2);
				scoreTxt.scale.set(s, s);
			}
		}
		if (_ratingAnimTime >= 0)
		{
			_ratingAnimTime += elapsed;
			final scaleT = _ratingAnimTime < 0.5 ? FlxEase.expoOut(_ratingAnimTime / 0.5) : 1.0;
			final curScale = ratingScale * (ratingPop + (1.0 - ratingPop) * scaleT);
			ratingGraphic.scale.set(curScale, curScale);
			if (_ratingAnimTime >= _ratingAlphaDelay)
			{
				final aElapsed = _ratingAnimTime - _ratingAlphaDelay;
				if (aElapsed >= 0.5)
				{
					ratingGraphic.alpha = 0;
					_ratingAnimTime = -1;
				}
				else
				{
					ratingGraphic.alpha = 1.0 - FlxEase.expoOut(aElapsed / 0.5);
				}
			}
		}
		if (_numAnimTime >= 0)
		{
			_numAnimTime += elapsed;
			final scaleT = _numAnimTime < 0.5 ? FlxEase.expoOut(_numAnimTime / 0.5) : 1.0;
			final curScale = combosScale * (combosPop + (1.0 - combosPop) * scaleT);
			var curAlpha:Float = 1.0;
			var finished = false;
			if (_numAnimTime >= _numAlphaDelay)
			{
				final aElapsed = _numAnimTime - _numAlphaDelay;
				if (aElapsed >= 0.5)
				{
					curAlpha = 0;
					finished = true;
				}
				else
				{
					curAlpha = 1.0 - FlxEase.expoOut(aElapsed / 0.5);
				}
			}
			for (spr in ratingNumGroup.members)
			{
				if (spr == null || !spr.alive) continue;
				spr.scale.set(curScale, curScale);
				spr.alpha = curAlpha;
			}
			if (finished) _numAnimTime = -1;
		}
		#end
		
		final curTime:Float = FlxMath.bound(parent.getSongTime() - ClientPrefs.noteOffset, 0, parent.songLength);
		parent.songPercent = (curTime / parent.songLength);
		
		var songCalc:Float = (ClientPrefs.timeBarType == 'Time Left' ? (parent.songLength - curTime) : curTime);
		
		if (ClientPrefs.timeBarType != 'Song Name')
		{
			final second = Math.floor(songCalc / 1000);
			if (second != lastDisplayedSecond)
			{
				lastDisplayedSecond = second;
				timeTxt.text = FlxStringUtil.formatTime(second, false);
			}
		}
		
		super.update(elapsed);
	}
	
	override function beatHit()
	{
		if (!updateIconScale) return;
		
		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);
		
		iconP1.updateHitbox();
		iconP2.updateHitbox();
	}
	
	override function onCharacterChange()
	{
		reloadHealthBarColors();
		iconP1.changeIcon(parent.boyfriend.healthIcon);
		iconP2.changeIcon(parent.dad.healthIcon);
	}
	
	override function onHealthChange(health:Float)
	{
		final newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);
	}
	
	override function popUpScore(ratingImage:String,
			combo:Int) // only uses daRating.image for the moment, ill change this later since I imagine ppl will want to use other parts of the rating im just lazy and wanna get a poc out - Orbyy
	{
		if (ClientPrefs.hideHud) return;
		
		final posX = FlxG.width * 0.35;
		
		if (showRating)
		{
			ratingGraphic.alpha = 1;
			var graphic = _ratingGraphicCache.get(ratingImage);
			if (graphic == null)
			{
				graphic = Paths.image(ratingPrefix + ratingImage + ratingSuffix);
				_ratingGraphicCache.set(ratingImage, graphic);
			}
			if (ratingGraphic.graphic != graphic) ratingGraphic.loadGraphic(graphic);
			ratingGraphic.screenCenter();
			ratingGraphic.x = posX - 40;
			ratingGraphic.y -= 60;
			
			if (PlayState.isPixelStage) ratingGraphic.antialiasing = false;
			
			ratingGraphic.scale.set(ratingScale * ratingPop, ratingScale * ratingPop);
			ratingGraphic.updateHitbox();
			
			#if switch
			_ratingAnimTime = 0;
			_ratingAlphaDelay = Conductor.stepCrotchet * 0.01;
			#else
			FlxTween.cancelTweensOf(ratingGraphic, ['alpha']);
			FlxTween.cancelTweensOf(ratingGraphic.scale);
			FlxTween.tween(ratingGraphic.scale, {x: ratingScale, y: ratingScale}, 0.5, {ease: FlxEase.expoOut});
			FlxTween.tween(ratingGraphic, {alpha: 0}, 0.5, {startDelay: Conductor.stepCrotchet * 0.01, ease: FlxEase.expoOut});
			#end
		}
		
		if (showRatingNum)
		{
			ratingNumGroup.killMembers();
			
			_separatedScore.resize(0);
			var n:Int = combo;
			while (n > 0)
			{
				_separatedScore.unshift(n % 10);
				n = Math.floor(n / 10);
			}
			while (_separatedScore.length < minCombos)
				_separatedScore.unshift(0);
				
			for (i => d in _separatedScore)
			{
				var numScore:FlxSprite = ratingNumGroup.recycle(FlxSprite);
				var numGraphic = (d >= 0 && d < 10) ? _numGraphicCache[d] : null;
				if (numGraphic == null)
				{
					numGraphic = Paths.image(ratingPrefix + 'num' + d + ratingSuffix);
					if (d >= 0 && d < 10) _numGraphicCache[d] = numGraphic;
				}
				if (numScore.graphic != numGraphic) numScore.loadGraphic(numGraphic);
				numScore.alpha = 1;
				numScore.screenCenter();
				numScore.x = posX + (43 * i) - 90;
				numScore.y += 80;
				numScore.revive();
				
				if (PlayState.isPixelStage) numScore.antialiasing = false;
				
				numScore.scale.set(combosScale * combosPop, combosScale * combosPop);
				numScore.updateHitbox();
				
				#if !switch
				FlxTween.cancelTweensOf(numScore, ['alpha']);
				FlxTween.cancelTweensOf(numScore.scale);
				FlxTween.tween(numScore.scale, {x: combosScale, y: combosScale}, 0.5, {ease: FlxEase.expoOut});
				FlxTween.tween(numScore, {alpha: 0}, 0.5, {startDelay: Conductor.stepCrotchet * 0.01, ease: FlxEase.expoOut});
				ratingNumGroup.add(numScore);
				#end
			}
			#if switch
			_numAnimTime = 0;
			_numAlphaDelay = Conductor.stepCrotchet * 0.01;
			#end
		}
	}
	
	override function cachePopUpScore()
	{
		_ratingGraphicCache.clear();
		var ratings = ["sick", "good", "bad", "shit"];
		if (ClientPrefs.useEpicRankings) ratings.push('epic');
		
		for (rating in ratings)
		{
			final g = Paths.image('$ratingPrefix$rating$ratingSuffix');
			_ratingGraphicCache.set(rating, g);
			ratingGraphic.loadGraphic(g);
		}
		
		for (i in 0...10)
		{
			_numGraphicCache[i] = Paths.image('${ratingPrefix}num$i$ratingSuffix');
		}
		#if switch
		if (ratingNumGroup.length < 4)
		{
			final zeroG = _numGraphicCache[0];
			for (_ in ratingNumGroup.length...4)
			{
				var spr = new FlxSprite();
				if (zeroG != null) spr.loadGraphic(zeroG);
				spr.kill();
				ratingNumGroup.add(spr);
			}
		}
		#end
	}
}
