package gifsupport;

class GifPlayback
{
	public var gif(default, null):Gif;
	public var frame(default, null):Int = 0;
	public var playing(default, null):Bool = false;
	public var finished(default, null):Bool = false;
	public var completedLoops(default, null):Int = 0;
	public var speed:Float = 1;
	public var mode:GifPlayMode = FORWARD;
	public var loops:Int = -1;
	public var startFrame(default, null):Int = 0;
	public var endFrame(default, null):Int = -1;
	public var progress(get, never):Float;
	public var onComplete:Void->Void;
	public var onLoop:Void->Void;
	public var onFrame:Int->Void;

	var time:Float = 0;
	var direction:Int = 1;

	public function new(gif:Gif)
	{
		this.gif = gif;
	}

	public function play(restart:Bool = false):Void
	{
		if (restart || finished)
			reset();
		playing = true;
	}

	public function pause():Void
	{
		playing = false;
	}

	public function resume():Void
	{
		if (!finished)
			playing = true;
	}

	public function stop():Void
	{
		playing = false;
		reset();
	}

	public function goto(index:Int):Void
	{
		if (gif.frames.length == 0)
			return;
		frame = clampFrame(index);
		time = 0;
	}

	public function setRange(start:Int, end:Int = -1):Void
	{
		var last = gif.frames.length - 1;
		startFrame = start < 0 ? 0 : (start > last ? last : start);
		endFrame = end < 0 || end > last ? -1 : (end < startFrame ? startFrame : end);
		if (frame < startFrame || frame > lastFrame())
			frame = firstFrame();
		time = 0;
	}

	public function playRange(start:Int, end:Int = -1, restart:Bool = true):Void
	{
		setRange(start, end);
		play(restart);
	}

	public function clearRange():Void
	{
		setRange(0, -1);
	}

	public function update(elapsed:Float):Bool
	{
		if (!playing || finished || gif.frames.length < 2 || lastFrame() <= startFrame)
			return false;

		time += elapsed * (speed < 0 ? -speed : speed);
		var changed = false;

		while (playing)
		{
			var delay = gif.frames[frame].delay;
			if (delay < 10)
				delay = 10;
			if (time < delay)
				break;

			time -= delay;

			if (!advance())
				return changed;

			changed = true;
			if (onFrame != null)
				onFrame(frame);
		}

		return changed;
	}

	function advance():Bool
	{
		var step = currentDirection();
		var next = frame + step;

		if (next >= startFrame && next <= lastFrame())
		{
			frame = next;
			return true;
		}

		if (mode == PING_PONG)
		{
			direction = -direction;
			var bounced = frame + currentDirection();

			if (frame == firstFrame() || bounced < startFrame || bounced > lastFrame())
			{
				if (!finishLoop())
					return false;
				bounced = frame + currentDirection();
			}

			frame = bounced < startFrame ? startFrame : (bounced > lastFrame() ? lastFrame() : bounced);
			return true;
		}

		if (!finishLoop())
			return false;

		frame = firstFrame();
		return true;
	}

	function finishLoop():Bool
	{
		completedLoops++;
		var plays = loops >= 0 ? loops : gif.playCount;

		if (plays > 0 && completedLoops >= plays)
		{
			finished = true;
			playing = false;
			time = 0;
			if (onComplete != null)
				onComplete();
			return false;
		}

		if (onLoop != null)
			onLoop();
		return true;
	}

	function currentDirection():Int
	{
		var base = mode == REVERSE ? -1 : 1;
		if (speed < 0)
			base = -base;
		return mode == PING_PONG ? base * direction : base;
	}

	function firstFrame():Int
	{
		return currentDirection() < 0 && mode != PING_PONG ? lastFrame() : startFrame;
	}

	function lastFrame():Int
	{
		var last = gif.frames.length - 1;
		return endFrame < 0 || endFrame > last ? last : endFrame;
	}

	function clampFrame(index:Int):Int
	{
		return index < 0 ? 0 : (index >= gif.frames.length ? gif.frames.length - 1 : index);
	}

	function reset():Void
	{
		direction = 1;
		frame = gif.frames.length == 0 ? 0 : firstFrame();
		time = 0;
		completedLoops = 0;
		finished = false;
	}

	function get_progress():Float
	{
		var range = lastFrame() - startFrame;
		if (range <= 0)
			return 1;
		return (frame - startFrame) / range;
	}
}
