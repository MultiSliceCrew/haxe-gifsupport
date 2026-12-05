package gifsupport.openfl;

#if (openfl && !flash)
import haxe.io.Bytes;
import lime.graphics.PixelFormat;
import lime.math.Rectangle;
import openfl.Lib;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.PixelSnapping;
import openfl.events.Event;

class GifStreamBitmap extends Bitmap
{
	public var stream(default, null):GifStream;
	public var player(default, null):GifStreamPlayer;

	var lastTime:Float = 0;

	public function new(stream:GifStream, autoPlay:Bool = true, smoothing:Bool = false)
	{
		this.stream = stream;
		player = new GifStreamPlayer(stream);
		player.onComplete = () -> dispatchEvent(new Event(Event.COMPLETE));
		super(new BitmapData(stream.outputWidth, stream.outputHeight, true, 0), PixelSnapping.AUTO, smoothing);
		if (stream.step > 1)
		{
			scaleX = stream.width / stream.outputWidth;
			scaleY = stream.height / stream.outputHeight;
		}
		upload(bitmapData, stream);
		addEventListener(Event.ENTER_FRAME, onEnterFrame);
		addEventListener(Event.REMOVED_FROM_STAGE, onRemoved);
		if (autoPlay)
			play();
	}

	public static function fromBytes(bytes:Bytes, maxSize:Int = 0, autoPlay:Bool = true, smoothing:Bool = false):GifStreamBitmap
	{
		return new GifStreamBitmap(new GifStream(bytes, maxSize), autoPlay, smoothing);
	}

	public static function fromAsset(id:String, maxSize:Int = 0, autoPlay:Bool = true, smoothing:Bool = false):GifStreamBitmap
	{
		return fromBytes(openfl.utils.Assets.getBytes(id), maxSize, autoPlay, smoothing);
	}

	#if sys
	public static function fromFile(path:String, maxSize:Int = 0, autoPlay:Bool = true, smoothing:Bool = false):GifStreamBitmap
	{
		return new GifStreamBitmap(GifStream.fromFile(path, maxSize), autoPlay, smoothing);
	}
	#end

	public static function upload(target:BitmapData, stream:GifStream):Void
	{
		if (target == null || target.image == null)
			return;
		target.image.setPixels(new Rectangle(0, 0, stream.outputWidth, stream.outputHeight), stream.pixels, PixelFormat.RGBA32);
	}

	public function play(restart:Bool = false):Void
	{
		lastTime = Lib.getTimer();
		player.play(restart);
		upload(bitmapData, stream);
	}

	public function pause():Void
	{
		player.pause();
	}

	public function stop():Void
	{
		player.stop();
		upload(bitmapData, stream);
	}

	public function gotoFrame(index:Int):Void
	{
		player.goto(index);
		upload(bitmapData, stream);
	}

	public function dispose():Void
	{
		removeEventListener(Event.ENTER_FRAME, onEnterFrame);
		removeEventListener(Event.REMOVED_FROM_STAGE, onRemoved);
		if (bitmapData != null)
			bitmapData.dispose();
		bitmapData = null;
		stream.dispose();
	}

	function onEnterFrame(_):Void
	{
		var now:Float = Lib.getTimer();
		var elapsed = now - lastTime;
		lastTime = now;
		if (player.update(elapsed))
			upload(bitmapData, stream);
	}

	function onRemoved(_):Void
	{
		lastTime = Lib.getTimer();
	}
}
#end
