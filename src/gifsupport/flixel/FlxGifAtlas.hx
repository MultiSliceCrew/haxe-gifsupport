package gifsupport.flixel;

#if flixel
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import gifsupport.openfl.GifBitmap;
import haxe.io.Bytes;

typedef FlxGifAtlasResult =
{
	var frames:FlxAtlasFrames;
	var indices:Array<Int>;
	var frameRate:Float;
	var scale:Float;
	var frameCount:Int;
	var looped:Bool;
}

class FlxGifAtlas
{
	public static var maxTextureSize:Int = 0;
	public static var maxTimingFrames:Int = 2000;
	public static var exactTiming:Bool = true;
	public static var cacheAssets:Bool = true;

	static var cache:Map<String, FlxGifAtlasResult> = new Map();

	public static function framesFromGif(gif:Gif, prefix:String = "gif", columns:Int = 0, padding:Int = 1):FlxAtlasFrames
	{
		return build(gif, prefix, columns, padding).frames;
	}

	public static function build(gif:Gif, prefix:String = "gif", columns:Int = 0, padding:Int = 1, ?key:String):FlxGifAtlasResult
	{
		var original = gif.width;
		var fitted = fit(gif, padding);
		var sheet = fitted.toSpriteSheet(columns, padding);
		var graphic = FlxGraphic.fromBitmapData(GifBitmap.spriteSheetToBitmapData(sheet), false, key, key != null);
		var timing = timingFor(gif);

		return {
			frames: FlxAtlasFrames.fromSparrow(graphic, sheet.toSparrowXml("gif.png", prefix)),
			indices: timing.indices,
			frameRate: timing.frameRate,
			scale: fitted.width / original,
			frameCount: gif.frames.length,
			looped: gif.playCount != 1
		};
	}

	public static function loadGif(sprite:FlxSprite, gif:Gif, animationName:String = "gif", ?frameRate:Float, ?looped:Bool, autoPlay:Bool = true):FlxSprite
	{
		return apply(sprite, build(gif, animationName), animationName, frameRate, looped, autoPlay);
	}

	public static function loadGifBytes(sprite:FlxSprite, bytes:Bytes, animationName:String = "gif", ?frameRate:Float, ?looped:Bool,
			autoPlay:Bool = true):FlxSprite
	{
		return loadGif(sprite, Gif.fromBytes(bytes), animationName, frameRate, looped, autoPlay);
	}

	public static function loadGifAsset(sprite:FlxSprite, id:String, animationName:String = "gif", ?frameRate:Float, ?looped:Bool,
			autoPlay:Bool = true):FlxSprite
	{
		var key = "gifsupport:" + id + ":" + animationName;
		var result = cacheAssets ? cached(key) : null;

		if (result == null)
		{
			result = build(Gif.fromBytes(openfl.utils.Assets.getBytes(id)), animationName, 0, 1, cacheAssets ? key : null);
			if (cacheAssets)
				cache.set(key, result);
		}

		return apply(sprite, result, animationName, frameRate, looped, autoPlay);
	}

	public static function loadGifAsync(sprite:FlxSprite, bytes:Bytes, animationName:String = "gif", ?onLoaded:FlxSprite->Void, ?onError:String->Void,
			?frameRate:Float, ?looped:Bool, autoPlay:Bool = true):Void
	{
		GifLoader.load(bytes, function(gif:Gif):Void
		{
			if (sprite == null || !sprite.exists)
				return;
			loadGif(sprite, gif, animationName, frameRate, looped, autoPlay);
			if (onLoaded != null)
				onLoaded(sprite);
		}, onError);
	}

	public static function clearCache():Void
	{
		cache = new Map();
	}

	public static function fit(gif:Gif, padding:Int = 1):Gif
	{
		var limit = textureLimit();
		var current = gif;

		for (_ in 0...6)
		{
			var size = sheetSize(current, padding);
			if (size.width <= limit && size.height <= limit)
				return current;

			var factor = Math.min(limit / size.width, limit / size.height) * 0.98;
			var newWidth = Std.int(Math.max(1, Math.floor(current.width * factor)));
			var newHeight = Std.int(Math.max(1, Math.floor(current.height * factor)));
			current = gif.resize(newWidth, newHeight);
		}

		return current;
	}

	public static function timingFor(gif:Gif):{indices:Array<Int>, frameRate:Float}
	{
		var count = gif.frames.length;
		var sequential = [for (i in 0...count) i];
		var average = gif.averageFrameRate;
		var fallback = {indices: sequential, frameRate: average <= 0 ? 10.0 : average};

		if (!exactTiming || count < 2)
			return fallback;

		var delays = gif.frameDelays();
		var base = delays[0];
		for (delay in delays)
			base = gcd(base, delay);
		if (base < 10)
			base = 10;

		var total = 0;
		for (delay in delays)
			total += Std.int(Math.max(1, Math.round(delay / base)));

		if (total == count)
			return {indices: sequential, frameRate: 1000 / base};
		if (total > maxTimingFrames)
			return fallback;

		var indices = [];
		for (i in 0...count)
			for (_ in 0...Std.int(Math.max(1, Math.round(delays[i] / base))))
				indices.push(i);

		return {indices: indices, frameRate: 1000 / base};
	}

	static function apply(sprite:FlxSprite, result:FlxGifAtlasResult, animationName:String, ?frameRate:Float, ?looped:Bool, autoPlay:Bool):FlxSprite
	{
		sprite.frames = result.frames;

		if (frameRate != null)
			sprite.animation.add(animationName, [for (i in 0...result.frameCount) i], frameRate <= 0 ? 10 : frameRate, looped == null ? result.looped : looped);
		else
			sprite.animation.add(animationName, result.indices, result.frameRate, looped == null ? result.looped : looped);

		if (result.scale > 0 && result.scale < 1)
		{
			sprite.scale.set(sprite.scale.x / result.scale, sprite.scale.y / result.scale);
			sprite.updateHitbox();
		}

		if (autoPlay)
			sprite.animation.play(animationName);
		return sprite;
	}

	static function cached(key:String):Null<FlxGifAtlasResult>
	{
		var result = cache.get(key);
		if (result == null)
			return null;

		var parent = result.frames.parent;
		if (parent == null || parent.bitmap == null || FlxG.bitmap.get(key) != parent)
		{
			cache.remove(key);
			return null;
		}

		return result;
	}

	static function sheetSize(gif:Gif, padding:Int):{width:Int, height:Int}
	{
		var count = gif.frames.length;
		var columns = Math.ceil(Math.sqrt(count * gif.height / gif.width));
		if (columns > count)
			columns = count;
		if (columns < 1)
			columns = 1;
		var rows = Math.ceil(count / columns);
		return {width: columns * gif.width + (columns - 1) * padding, height: rows * gif.height + (rows - 1) * padding};
	}

	static function textureLimit():Int
	{
		if (maxTextureSize > 0)
			return maxTextureSize;
		var size = 0;
		try
		{
			size = FlxG.bitmap.maxTextureSize;
		}
		catch (e:Dynamic) {}
		return size > 0 ? size : 4096;
	}

	static function gcd(a:Int, b:Int):Int
	{
		while (b != 0)
		{
			var t = b;
			b = a % b;
			a = t;
		}
		return a;
	}
}
#end
