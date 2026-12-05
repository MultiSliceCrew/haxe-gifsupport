package gifsupport;

import gifsupport.backend.GifCompositor;
import gifsupport.backend.GifParser;
import haxe.io.Bytes;

class GifStream
{
	public var width(default, null):Int;
	public var height(default, null):Int;
	public var outputWidth(default, null):Int;
	public var outputHeight(default, null):Int;
	public var step(default, null):Int = 1;
	public var numFrames(get, never):Int;
	public var loopCount(default, null):Int;
	public var playCount(get, never):Int;
	public var duration(default, null):Int = 0;
	public var frame(default, null):Int = -1;
	public var version(default, null):String;
	public var comments(default, null):Array<String>;
	public var keyframeInterval(default, null):Int;
	public var pixels(get, never):Bytes;
	public var memorySize(get, never):Float;

	var parsed:ParsedGif;
	var compositor:GifCompositor;
	var output:Null<Bytes> = null;
	var outputFrame:Int = -1;
	var keyframes:Map<Int, Bytes> = [];

	public function new(bytes:Bytes, maxSize:Int = 0, keyframeInterval:Int = 0)
	{
		if (!Gif.isGif(bytes))
			throw new GifException("Not a GIF file");
		parsed = GifParser.parse(bytes, true, 0);
		if (parsed.frames.length == 0)
			throw new GifException("The GIF has no frames");
		width = parsed.width;
		height = parsed.height;
		loopCount = parsed.loopCount;
		version = parsed.version;
		comments = parsed.comments;
		this.keyframeInterval = keyframeInterval < 0 ? 0 : keyframeInterval;
		for (raw in parsed.frames)
			duration += raw.delay;

		if (maxSize > 0)
			while (Math.ceil(width / step) > maxSize || Math.ceil(height / step) > maxSize)
				step *= 2;
		outputWidth = Std.int(Math.ceil(width / step));
		outputHeight = Std.int(Math.ceil(height / step));

		compositor = new GifCompositor(width, height);
		next();
	}

	#if sys
	public static function fromFile(path:String, maxSize:Int = 0, keyframeInterval:Int = 0):GifStream
	{
		return new GifStream(sys.io.File.getBytes(path), maxSize, keyframeInterval);
	}
	#end

	public function delayOf(index:Int, minDelay:Int = 10):Int
	{
		if (index < 0 || index >= parsed.frames.length)
			return 0;
		var delay = parsed.frames[index].delay;
		return delay < minDelay ? minDelay : delay;
	}

	public function reset():Void
	{
		compositor.clear();
		frame = -1;
		outputFrame = -1;
	}

	public function next():Int
	{
		var target = frame + 1;
		if (target >= parsed.frames.length)
		{
			reset();
			target = 0;
		}
		if (frame >= 0)
			compositor.dispose(parsed.frames[frame]);
		compositor.draw(parsed.frames[target]);
		frame = target;
		if (keyframeInterval > 0 && frame % keyframeInterval == 0 && parsed.frames[frame].disposal != 3 && !keyframes.exists(frame))
			keyframes.set(frame, compositor.snapshot());
		return frame;
	}

	public function seek(index:Int):Int
	{
		var count = parsed.frames.length;
		index = ((index % count) + count) % count;
		if (index == frame)
			return frame;
		if (index < frame || frame < 0)
		{
			var start = -1;
			if (keyframeInterval > 0)
			{
				var key = index - index % keyframeInterval;
				while (key >= 0 && !keyframes.exists(key))
					key -= keyframeInterval;
				start = key;
			}
			if (start >= 0)
			{
				compositor.restore(keyframes.get(start));
				frame = start;
				outputFrame = -1;
			}
			else
			{
				reset();
			}
		}
		while (frame < index)
			next();
		return frame;
	}

	public function getFrameIndexAt(time:Float):Int
	{
		if (duration <= 0)
			return 0;
		var plays = playCount;
		if (plays > 0 && time >= duration * plays)
			return parsed.frames.length - 1;
		var local = time % duration;
		var elapsed = 0;
		for (i in 0...parsed.frames.length)
		{
			elapsed += parsed.frames[i].delay;
			if (local < elapsed)
				return i;
		}
		return parsed.frames.length - 1;
	}

	public function copyTo(target:Bytes, offset:Int = 0):Void
	{
		var source = pixels;
		target.blit(offset, source, 0, source.length);
	}

	public function info():GifInfo
	{
		return new GifInfo(version, width, height, parsed.frames.length, loopCount, duration, parsed.backgroundColor,
			GifParser.aspectRatioToFloat(parsed.aspectRatio), comments);
	}

	public function dispose():Void
	{
		keyframes.clear();
		output = null;
		parsed.frames = [];
	}

	function get_pixels():Bytes
	{
		if (step == 1)
			return compositor.canvas;
		if (outputFrame != frame || output == null)
		{
			if (output == null)
				output = Bytes.alloc(outputWidth * outputHeight * 4);
			downscale(compositor.canvas, output);
			outputFrame = frame;
		}
		return output;
	}

	function downscale(source:Bytes, target:Bytes):Void
	{
		for (y in 0...outputHeight)
		{
			var top = y * step;
			var bottom = top + step < height ? top + step : height;
			for (x in 0...outputWidth)
			{
				var left = x * step;
				var right = left + step < width ? left + step : width;
				var r = 0, g = 0, b = 0, a = 0, count = 0;
				for (sy in top...bottom)
				{
					var position = (sy * width + left) * 4;
					for (sx in left...right)
					{
						var alpha = source.get(position + 3);
						r += source.get(position) * alpha;
						g += source.get(position + 1) * alpha;
						b += source.get(position + 2) * alpha;
						a += alpha;
						count++;
						position += 4;
					}
				}
				var out = (y * outputWidth + x) * 4;
				if (a == 0)
				{
					target.setInt32(out, 0);
					continue;
				}
				target.set(out, Std.int(r / a));
				target.set(out + 1, Std.int(g / a));
				target.set(out + 2, Std.int(b / a));
				target.set(out + 3, Std.int(a / count));
			}
		}
	}

	function get_numFrames():Int
	{
		return parsed.frames.length;
	}

	function get_playCount():Int
	{
		if (loopCount < 0)
			return 1;
		if (loopCount == 0)
			return 0;
		return loopCount + 1;
	}

	function get_memorySize():Float
	{
		var total:Float = compositor.canvas.length * 2.0;
		if (output != null)
			total += output.length;
		for (key in keyframes)
			total += key.length;
		for (raw in parsed.frames)
			total += (raw.data == null ? 0 : raw.data.length) + (raw.palette == null ? 0 : raw.palette.length);
		return total;
	}
}
