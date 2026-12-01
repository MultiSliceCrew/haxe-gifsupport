package gifsupport.openfl;

#if (openfl && !flash)
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.display.IBitmapDrawable;
import openfl.events.Event;
import openfl.geom.Matrix;

class GifRecorder
{
	public var recording(default, null):Bool = false;
	public var frames(default, null):Array<GifFrame> = [];
	public var width(default, null):Int = 0;
	public var height(default, null):Int = 0;
	public var frameRate(default, null):Float = 15;
	public var scale(default, null):Float = 1;
	public var maxFrames:Int = 600;
	public var onFrame:Null<Int->Void> = null;

	var target:Null<IBitmapDrawable> = null;
	var ticker:Null<openfl.display.Shape> = null;
	var canvas:Null<BitmapData> = null;
	var lastCapture:Float = 0;
	var lastFrameTime:Float = 0;

	public function new() {}

	public function start(target:IBitmapDrawable, width:Int, height:Int, frameRate:Float = 15, scale:Float = 1):Void
	{
		stop();

		this.target = target;
		this.frameRate = frameRate <= 0 ? 15 : frameRate;
		this.scale = scale <= 0 ? 1 : scale;
		this.width = Std.int(Math.max(1, Math.round(width * this.scale)));
		this.height = Std.int(Math.max(1, Math.round(height * this.scale)));

		frames = [];
		canvas = new BitmapData(this.width, this.height, true, 0);
		recording = true;
		lastCapture = -1;
		lastFrameTime = haxe.Timer.stamp();

		ticker = new openfl.display.Shape();
		ticker.addEventListener(Event.ENTER_FRAME, onEnterFrame);
		capture();
	}

	public function startStage(frameRate:Float = 15, scale:Float = 0.5):Void
	{
		var stage = openfl.Lib.current.stage;
		start(stage, stage.stageWidth, stage.stageHeight, frameRate, scale);
	}

	public function capture():Void
	{
		if (target == null || canvas == null || frames.length >= maxFrames)
			return;

		var now = haxe.Timer.stamp();
		if (frames.length > 0)
		{
			var previous = frames[frames.length - 1];
			frames[frames.length - 1] = previous.withDelay(Std.int(Math.max(20, Math.round((now - lastFrameTime) * 1000))));
		}
		lastFrameTime = now;

		canvas.fillRect(canvas.rect, 0);
		var matrix = new Matrix();
		matrix.scale(scale, scale);
		canvas.draw(target, matrix, null, null, null, true);

		frames.push(new GifFrame(toRGBA(canvas), Math.round(1000 / frameRate)));
		lastCapture = now;

		if (onFrame != null)
			onFrame(frames.length);

		if (frames.length >= maxFrames)
			stopTicker();
	}

	public function stop():Null<Gif>
	{
		stopTicker();
		recording = false;
		target = null;

		if (canvas != null)
		{
			canvas.dispose();
			canvas = null;
		}

		if (frames.length == 0)
			return null;

		return Gif.fromFrames(width, height, frames);
	}

	public function clear():Void
	{
		frames = [];
	}

	function onEnterFrame(_:Event):Void
	{
		if (!recording)
			return;

		var now = haxe.Timer.stamp();
		if (lastCapture < 0 || now - lastCapture >= 1 / frameRate)
			capture();
	}

	function stopTicker():Void
	{
		if (ticker != null)
		{
			ticker.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
			ticker = null;
		}
	}

	static function toRGBA(bitmap:BitmapData):Bytes
	{
		var argb = bitmap.getPixels(bitmap.rect);
		var length = bitmap.width * bitmap.height * 4;
		var pixels = Bytes.alloc(length);
		argb.position = 0;
		var position = 0;
		while (position < length)
		{
			var a = argb.readUnsignedByte();
			pixels.set(position, argb.readUnsignedByte());
			pixels.set(position + 1, argb.readUnsignedByte());
			pixels.set(position + 2, argb.readUnsignedByte());
			pixels.set(position + 3, a);
			position += 4;
		}
		return pixels;
	}
}
#end
