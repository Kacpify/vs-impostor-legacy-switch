package funkin.states.transitions;

import flixel.util.FlxGradient;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;

import funkin.backend.BaseTransitionState;

// the regular swipe transition used in fnf
class SwipeTransition extends BaseTransitionState
{
	var gradientFill:FlxSprite;
	var gradient:FlxSprite;
	var tipText:FlxText;
	
	public override function update(elapsed:Float)
	{
		if (gradientFill != null && gradient != null)
		{
			switch (status)
			{
				case IN:
					gradientFill.y = gradient.y - gradient.height;
				case OUT:
					gradientFill.y = gradient.y + gradient.height;
				default:
			}
		}
		super.update(elapsed);
	}
	
	static var _cachedGradIn:Null<flixel.graphics.FlxGraphic> = null;
	static var _cachedGradOut:Null<flixel.graphics.FlxGraphic> = null;

	override function create()
	{
		camera = CameraUtil.lastCamera;
		
		final duration:Float = #if switch (status == OUT ? 0.18 : 0.14) #else (status == OUT ? 0.6 : 0.48) #end;
		final angle:Int = status == OUT ? 270 : 90;
		
		final yStart:Float = -camera.viewHeight;
		final yEnd:Float = camera.viewHeight;
		
		final gradH:Int = Math.round(camera.viewHeight);
		var cachedGrad = status == OUT ? _cachedGradOut : _cachedGradIn;
		if (cachedGrad == null || cachedGrad.height != gradH || cachedGrad.bitmap == null)
		{
			final bmp = FlxGradient.createGradientBitmapData(1, gradH, [FlxColor.BLACK, FlxColor.TRANSPARENT], 1, angle);
			cachedGrad = flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, 'swipe_grad_${angle}_$gradH');
			cachedGrad.persist = true;
			cachedGrad.destroyOnNoUse = false;
			if (status == OUT) _cachedGradOut = cachedGrad else _cachedGradIn = cachedGrad;
		}
		gradient = new FlxSprite().loadGraphic(cachedGrad);
		gradient.scale.x = camera.viewWidth + 5;
		gradient.scrollFactor.set();
		gradient.screenCenter(X);
		gradient.y = yStart;
		
		gradientFill = new FlxSprite().makeScaledGraphic(camera.viewWidth + 5, camera.viewHeight, FlxColor.BLACK);
		gradientFill.screenCenter(X);
		gradientFill.scrollFactor.set();
		add(gradientFill);
		add(gradient);
		
		// This would work a lot better but for some reason it creates twice??? weird
		// and dont work on freeplya for some fuckin reason
		// tipText = new FlxText(0, FlxG.height, FlxG.width, FlxG.random.getObject(TitleState.funFacts));
		// tipText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		// tipText.y -= tipText.height;
		// add(tipText);
		
		FlxTween.tween(gradient, {y: yEnd}, duration, {onComplete: Void -> dispatchFinish()});
		
		super.create();
	}
}
