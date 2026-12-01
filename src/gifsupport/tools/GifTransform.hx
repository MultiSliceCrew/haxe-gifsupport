package gifsupport.tools;

import gifsupport.Gif;
import gifsupport.GifException;
import gifsupport.GifFrame;
import haxe.io.Bytes;

class GifTransform
{
	public static inline var MIN_DELAY:Int = 20;

	public static function slice(gif:Gif, start:Int, ?end:Int):Gif
	{
		var selected = gif.frames.slice(start, end == null ? gif.frames.length : end);
		if (selected.length == 0)
			throw new GifException("Slice contains no frames");
		return gif.withFrames(gif.width, gif.height, selected);
	}

	public static function reverse(gif:Gif):Gif
	{
		var reversed = gif.frames.copy();
		reversed.reverse();
		return gif.withFrames(gif.width, gif.height, reversed);
	}

	public static function pingPong(gif:Gif):Gif
	{
		if (gif.frames.length < 3)
			return gif.withFrames(gif.width, gif.height, gif.frames.copy());

		var back = gif.frames.slice(1, gif.frames.length - 1);
		back.reverse();
		return gif.withFrames(gif.width, gif.height, gif.frames.concat(back));
	}

	public static function concat(gif:Gif, other:Gif):Gif
	{
		var next = other.width == gif.width && other.height == gif.height ? other : resize(other, gif.width, gif.height);
		return gif.withFrames(gif.width, gif.height, gif.frames.concat(next.frames));
	}

	public static function withSpeed(gif:Gif, speed:Float):Gif
	{
		if (speed <= 0)
			throw new GifException('Invalid speed $speed');

		return gif.withFrames(gif.width, gif.height, [
			for (frame in gif.frames)
			{
				var delay = Math.round(frame.delay / speed);
				frame.withDelay(delay < MIN_DELAY ? MIN_DELAY : delay);
			}
		]);
	}

	public static function withDelay(gif:Gif, delay:Int):Gif
	{
		if (delay < 0)
			throw new GifException('Invalid delay $delay');
		return gif.withFrames(gif.width, gif.height, [for (frame in gif.frames) frame.withDelay(delay)]);
	}

	public static function withDuration(gif:Gif, milliseconds:Int):Gif
	{
		var total = gif.duration;
		if (milliseconds <= 0 || total <= 0)
			throw new GifException('Invalid duration $milliseconds');
		return withSpeed(gif, total / milliseconds);
	}

	public static function removeDuplicates(gif:Gif):Gif
	{
		var result = new Array<GifFrame>();
		for (frame in gif.frames)
		{
			var last = result.length > 0 ? result[result.length - 1] : null;
			if (last != null && last.pixels.compare(frame.pixels) == 0)
				result[result.length - 1] = last.withDelay(last.delay + frame.delay);
			else
				result.push(frame);
		}
		return gif.withFrames(gif.width, gif.height, result);
	}

	public static function crop(gif:Gif, x:Int, y:Int, cropWidth:Int, cropHeight:Int):Gif
	{
		if (x < 0 || y < 0 || cropWidth <= 0 || cropHeight <= 0 || x + cropWidth > gif.width || y + cropHeight > gif.height)
			throw new GifException('Invalid crop rectangle $x,$y ${cropWidth}x$cropHeight');

		return mapFrames(gif, cropWidth, cropHeight, function(source:Bytes):Bytes
		{
			var pixels = Bytes.alloc(cropWidth * cropHeight * 4);
			for (row in 0...cropHeight)
				pixels.blit(row * cropWidth * 4, source, ((y + row) * gif.width + x) * 4, cropWidth * 4);
			return pixels;
		});
	}

	public static function trim(gif:Gif):Gif
	{
		var minX = gif.width;
		var minY = gif.height;
		var maxX = -1;
		var maxY = -1;

		for (frame in gif.frames)
		{
			var pixels = frame.pixels;
			for (y in 0...gif.height)
			{
				for (x in 0...gif.width)
				{
					if (pixels.get((y * gif.width + x) * 4 + 3) == 0)
						continue;
					if (x < minX) minX = x;
					if (y < minY) minY = y;
					if (x > maxX) maxX = x;
					if (y > maxY) maxY = y;
				}
			}
		}

		if (maxX < 0)
			return gif.withFrames(gif.width, gif.height, gif.frames.copy());
		return crop(gif, minX, minY, maxX - minX + 1, maxY - minY + 1);
	}

	public static function resize(gif:Gif, newWidth:Int, newHeight:Int, smooth:Bool = false):Gif
	{
		checkSize(newWidth, newHeight);
		return mapFrames(gif, newWidth, newHeight, function(source:Bytes):Bytes
		{
			return smooth ? scaleBilinear(source, gif.width, gif.height, newWidth, newHeight) : scaleNearest(source, gif.width, gif.height, newWidth, newHeight);
		});
	}

	public static function scale(gif:Gif, factor:Float, smooth:Bool = false):Gif
	{
		if (factor <= 0)
			throw new GifException('Invalid scale $factor');
		return resize(gif, clampSize(Math.round(gif.width * factor)), clampSize(Math.round(gif.height * factor)), smooth);
	}

	public static function fitInside(gif:Gif, maxWidth:Int, maxHeight:Int, smooth:Bool = true):Gif
	{
		if (gif.width <= maxWidth && gif.height <= maxHeight)
			return gif.withFrames(gif.width, gif.height, gif.frames.copy());
		return scale(gif, Math.min(maxWidth / gif.width, maxHeight / gif.height), smooth);
	}

	public static function pad(gif:Gif, newWidth:Int, newHeight:Int, color:Int = 0):Gif
	{
		checkSize(newWidth, newHeight);
		var offsetX = Std.int((newWidth - gif.width) / 2);
		var offsetY = Std.int((newHeight - gif.height) / 2);
		var fill = colorBytes(color);

		return mapFrames(gif, newWidth, newHeight, function(source:Bytes):Bytes
		{
			var pixels = Bytes.alloc(newWidth * newHeight * 4);
			var position = 0;
			while (position < pixels.length)
			{
				pixels.blit(position, fill, 0, 4);
				position += 4;
			}
			for (y in 0...gif.height)
			{
				var targetY = y + offsetY;
				if (targetY < 0 || targetY >= newHeight)
					continue;
				var startX = offsetX < 0 ? -offsetX : 0;
				var endX = Std.int(Math.min(gif.width, newWidth - offsetX));
				if (endX > startX)
					pixels.blit((targetY * newWidth + startX + offsetX) * 4, source, (y * gif.width + startX) * 4, (endX - startX) * 4);
			}
			return pixels;
		});
	}

	public static function flipX(gif:Gif):Gif
	{
		var w = gif.width;
		var h = gif.height;
		return mapFrames(gif, w, h, function(source:Bytes):Bytes
		{
			var pixels = Bytes.alloc(source.length);
			for (y in 0...h)
				for (x in 0...w)
					pixels.setInt32((y * w + x) * 4, source.getInt32((y * w + (w - 1 - x)) * 4));
			return pixels;
		});
	}

	public static function flipY(gif:Gif):Gif
	{
		var w = gif.width;
		var h = gif.height;
		return mapFrames(gif, w, h, function(source:Bytes):Bytes
		{
			var pixels = Bytes.alloc(source.length);
			for (y in 0...h)
				pixels.blit(y * w * 4, source, (h - 1 - y) * w * 4, w * 4);
			return pixels;
		});
	}

	public static function rotate(gif:Gif, quarterTurns:Int):Gif
	{
		var turns = ((quarterTurns % 4) + 4) % 4;
		if (turns == 0)
			return gif.withFrames(gif.width, gif.height, gif.frames.copy());
		if (turns == 2)
			return flipY(flipX(gif));

		var w = gif.width;
		var h = gif.height;
		return mapFrames(gif, h, w, function(source:Bytes):Bytes
		{
			var pixels = Bytes.alloc(source.length);
			for (y in 0...h)
			{
				for (x in 0...w)
				{
					var targetX = turns == 1 ? h - 1 - y : y;
					var targetY = turns == 1 ? x : w - 1 - x;
					pixels.setInt32((targetY * h + targetX) * 4, source.getInt32((y * w + x) * 4));
				}
			}
			return pixels;
		});
	}

	public static function mapFrames(gif:Gif, newWidth:Int, newHeight:Int, transform:Bytes->Bytes):Gif
	{
		return gif.withFrames(newWidth, newHeight, [
			for (frame in gif.frames)
				new GifFrame(transform(frame.pixels), frame.delay, frame.disposal, 0, 0, newWidth, newHeight)
		]);
	}

	public static function scaleNearest(source:Bytes, width:Int, height:Int, newWidth:Int, newHeight:Int):Bytes
	{
		var sourceX = [for (x in 0...newWidth) Std.int(x * width / newWidth)];
		var pixels = Bytes.alloc(newWidth * newHeight * 4);
		var target = 0;
		for (y in 0...newHeight)
		{
			var rowStart = Std.int(y * height / newHeight) * width;
			for (x in 0...newWidth)
			{
				pixels.setInt32(target, source.getInt32((rowStart + sourceX[x]) * 4));
				target += 4;
			}
		}
		return pixels;
	}

	public static function scaleBilinear(source:Bytes, width:Int, height:Int, newWidth:Int, newHeight:Int):Bytes
	{
		var pixels = Bytes.alloc(newWidth * newHeight * 4);
		var ratioX = width / newWidth;
		var ratioY = height / newHeight;
		var target = 0;

		for (y in 0...newHeight)
		{
			var sy = (y + 0.5) * ratioY - 0.5;
			if (sy < 0) sy = 0;
			var y0 = Std.int(sy);
			var y1 = y0 + 1 < height ? y0 + 1 : y0;
			var fy = sy - y0;

			for (x in 0...newWidth)
			{
				var sx = (x + 0.5) * ratioX - 0.5;
				if (sx < 0) sx = 0;
				var x0 = Std.int(sx);
				var x1 = x0 + 1 < width ? x0 + 1 : x0;
				var fx = sx - x0;

				var p00 = (y0 * width + x0) * 4;
				var p10 = (y0 * width + x1) * 4;
				var p01 = (y1 * width + x0) * 4;
				var p11 = (y1 * width + x1) * 4;

				var w00 = (1 - fx) * (1 - fy) * source.get(p00 + 3);
				var w10 = fx * (1 - fy) * source.get(p10 + 3);
				var w01 = (1 - fx) * fy * source.get(p01 + 3);
				var w11 = fx * fy * source.get(p11 + 3);
				var alpha = w00 + w10 + w01 + w11;

				for (channel in 0...3)
				{
					var value = alpha <= 0 ? 0.0 : (source.get(p00 + channel) * w00 + source.get(p10 + channel) * w10 + source.get(p01 + channel) * w01
						+ source.get(p11 + channel) * w11) / alpha;
					pixels.set(target + channel, Math.round(value));
				}
				pixels.set(target + 3, Math.round(alpha));
				target += 4;
			}
		}
		return pixels;
	}

	static function colorBytes(argb:Int):Bytes
	{
		var bytes = Bytes.alloc(4);
		bytes.set(0, (argb >> 16) & 0xFF);
		bytes.set(1, (argb >> 8) & 0xFF);
		bytes.set(2, argb & 0xFF);
		bytes.set(3, (argb >>> 24) & 0xFF);
		return bytes;
	}

	static function checkSize(width:Int, height:Int):Void
	{
		if (width <= 0 || height <= 0 || width > 65535 || height > 65535)
			throw new GifException('Invalid size ${width}x$height');
	}

	static function clampSize(value:Int):Int
	{
		return value < 1 ? 1 : value > 65535 ? 65535 : value;
	}
}
