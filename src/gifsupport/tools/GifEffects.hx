package gifsupport.tools;

import gifsupport.Gif;
import gifsupport.GifException;
import gifsupport.GifFrame;
import haxe.io.Bytes;

class GifEffects
{
	public static function grayscale(gif:Gif):Gif
	{
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int
		{
			var value = Math.round(r * 0.299 + g * 0.587 + b * 0.114);
			return pack(value, value, value, a);
		});
	}

	public static function invert(gif:Gif):Gif
	{
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int return pack(255 - r, 255 - g, 255 - b, a));
	}

	public static function tint(gif:Gif, color:Int, amount:Float = 1):Gif
	{
		var amountClamped = clamp01(amount);
		var tr = (color >> 16) & 0xFF;
		var tg = (color >> 8) & 0xFF;
		var tb = color & 0xFF;
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int
		{
			return pack(Math.round(r + (r * tr / 255 - r) * amountClamped), Math.round(g + (g * tg / 255 - g) * amountClamped),
				Math.round(b + (b * tb / 255 - b) * amountClamped), a);
		});
	}

	public static function adjust(gif:Gif, brightness:Float = 0, contrast:Float = 0, saturation:Float = 0):Gif
	{
		var offset = brightness * 255;
		var factor = contrast >= 0 ? 1 + contrast * 3 : 1 + contrast;
		var saturate = 1 + saturation;
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int
		{
			var gray = r * 0.299 + g * 0.587 + b * 0.114;
			var nr = gray + (r - gray) * saturate;
			var ng = gray + (g - gray) * saturate;
			var nb = gray + (b - gray) * saturate;
			nr = (nr - 128) * factor + 128 + offset;
			ng = (ng - 128) * factor + 128 + offset;
			nb = (nb - 128) * factor + 128 + offset;
			return pack(byte(nr), byte(ng), byte(nb), a);
		});
	}

	public static function opacity(gif:Gif, alpha:Float):Gif
	{
		var value = clamp01(alpha);
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int return pack(r, g, b, Math.round(a * value)));
	}

	public static function fade(gif:Gif, fadeIn:Bool = true, fadeOut:Bool = true):Gif
	{
		var count = gif.frames.length;
		if (count < 2)
			return gif.withFrames(gif.width, gif.height, gif.frames.copy());

		return gif.withFrames(gif.width, gif.height, [
			for (i in 0...count)
			{
				var position = i / (count - 1);
				var alpha = 1.0;
				if (fadeIn && fadeOut)
					alpha = 1 - Math.abs(position * 2 - 1);
				else if (fadeIn)
					alpha = position;
				else if (fadeOut)
					alpha = 1 - position;
				var frame = gif.frames[i];
				new GifFrame(scaleAlpha(frame.pixels, alpha), frame.delay, frame.disposal, frame.x, frame.y, frame.regionWidth, frame.regionHeight);
			}
		]);
	}

	public static function replaceColor(gif:Gif, from:Int, to:Int, tolerance:Int = 0):Gif
	{
		var fr = (from >> 16) & 0xFF;
		var fg = (from >> 8) & 0xFF;
		var fb = from & 0xFF;
		var toAlpha = (to >>> 24) & 0xFF;
		var keepAlpha = (to >>> 24) == 0 && (to & 0xFFFFFF) != 0;
		return mapPixels(gif, function(r:Int, g:Int, b:Int, a:Int):Int
		{
			if (Math.abs(r - fr) > tolerance || Math.abs(g - fg) > tolerance || Math.abs(b - fb) > tolerance)
				return pack(r, g, b, a);
			return pack((to >> 16) & 0xFF, (to >> 8) & 0xFF, to & 0xFF, keepAlpha ? a : toAlpha);
		});
	}

	public static function chromaKey(gif:Gif, color:Int, tolerance:Int = 40):Gif
	{
		return replaceColor(gif, color, 0x00000000, tolerance);
	}

	public static function dominantColor(gif:Gif, frame:Int = 0):Int
	{
		var counts = new Map<Int, Int>();
		var best = 0;
		var bestCount = 0;
		var pixels = gif.frames[frame < 0 ? 0 : frame >= gif.frames.length ? gif.frames.length - 1 : frame].pixels;
		var position = 0;
		while (position < pixels.length)
		{
			if (pixels.get(position + 3) >= 128)
			{
				var key = ((pixels.get(position) >> 3) << 10) | ((pixels.get(position + 1) >> 3) << 5) | (pixels.get(position + 2) >> 3);
				var count = (counts.exists(key) ? counts.get(key) : 0) + 1;
				counts.set(key, count);
				if (count > bestCount)
				{
					bestCount = count;
					best = key;
				}
			}
			position += 4;
		}
		if (bestCount == 0)
			return 0;
		return 0xFF000000 | (((best >> 10) & 31) << 19) | (((best >> 5) & 31) << 11) | ((best & 31) << 3);
	}

	public static function mapPixels(gif:Gif, transform:(Int, Int, Int, Int) -> Int):Gif
	{
		return gif.withFrames(gif.width, gif.height, [
			for (frame in gif.frames)
			{
				var source = frame.pixels;
				var pixels = Bytes.alloc(source.length);
				var position = 0;
				while (position < source.length)
				{
					var color = transform(source.get(position), source.get(position + 1), source.get(position + 2), source.get(position + 3));
					pixels.set(position, (color >> 16) & 0xFF);
					pixels.set(position + 1, (color >> 8) & 0xFF);
					pixels.set(position + 2, color & 0xFF);
					pixels.set(position + 3, (color >>> 24) & 0xFF);
					position += 4;
				}
				new GifFrame(pixels, frame.delay, frame.disposal, frame.x, frame.y, frame.regionWidth, frame.regionHeight);
			}
		]);
	}

	static function scaleAlpha(source:Bytes, alpha:Float):Bytes
	{
		var pixels = source.sub(0, source.length);
		var position = 3;
		while (position < pixels.length)
		{
			pixels.set(position, Math.round(pixels.get(position) * alpha));
			position += 4;
		}
		return pixels;
	}

	static inline function pack(r:Int, g:Int, b:Int, a:Int):Int
	{
		return (a << 24) | (byte(r) << 16) | (byte(g) << 8) | byte(b);
	}

	static inline function byte(value:Float):Int
	{
		return value < 0 ? 0 : value > 255 ? 255 : Std.int(value);
	}

	static inline function clamp01(value:Float):Float
	{
		return value < 0 ? 0 : value > 1 ? 1 : value;
	}
}
