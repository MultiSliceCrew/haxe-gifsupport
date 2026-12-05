package gifsupport;

class GifStreamPlayer
{
	public var stream(default, null):GifStream;
	public var playing(default, null):Bool = false;
	public var finished(default, null):Bool = false;
	public var speed:Float = 1;
	public var minDelay:Int = 10;
	public var loops(default, null):Int = 0;
	public var maxSkippedFrames:Int = 8;
	public var onFrame:Null<Int->Void> = null;
	public var onLoop:Null<Void->Void> = null;
	public var onComplete:Null<Void->Void> = null;

	var timer:Float = 0;

	public function new(stream:GifStream)
	{
		this.stream = stream;
	}

	public function play(restart:Bool = false):Void
	{
		if (restart || finished)
		{
			stream.seek(0);
			timer = 0;
			loops = 0;
			finished = false;
		}
		playing = stream.numFrames > 1;
	}

	public function pause():Void
	{
		playing = false;
	}

	public function stop():Void
	{
		playing = false;
		finished = false;
		loops = 0;
		timer = 0;
		stream.seek(0);
	}

	public function goto(index:Int):Void
	{
		timer = 0;
		stream.seek(index);
	}

	public function update(elapsedMs:Float):Bool
	{
		if (!playing || speed <= 0)
			return false;
		timer += elapsedMs * speed;
		var changed = false;
		var skipped = 0;
		var delay = stream.delayOf(stream.frame, minDelay);
		while (timer >= delay && playing)
		{
			timer -= delay;
			var last = stream.frame == stream.numFrames - 1;
			if (last)
			{
				loops++;
				var plays = stream.playCount;
				if (plays > 0 && loops >= plays)
				{
					playing = false;
					finished = true;
					timer = 0;
					if (onComplete != null)
						onComplete();
					break;
				}
				if (onLoop != null)
					onLoop();
			}
			stream.next();
			changed = true;
			if (++skipped >= maxSkippedFrames)
			{
				timer = 0;
				break;
			}
			delay = stream.delayOf(stream.frame, minDelay);
		}
		if (changed && onFrame != null)
			onFrame(stream.frame);
		return changed;
	}
}
