package gifsupport.flixel;

#if flixel
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import gifsupport.openfl.GifStreamBitmap;
import haxe.io.Bytes;
import openfl.display.BitmapData;

class FlxGifStreamSprite extends FlxSprite
{
	public var stream(default, null):Null<GifStream>;
	public var player(default, null):Null<GifStreamPlayer>;
	public var onGifComplete:Null<Void->Void>;
	public var onGifLoop:Null<Void->Void>;
	public var onGifFrame:Null<Int->Void>;
	public var gifFrame(get, never):Int;
	public var gifPlaying(get, never):Bool;
	public var gifSpeed(get, set):Float;

	var streamGraphic:Null<FlxGraphic>;

	public function new(x:Float = 0, y:Float = 0, ?stream:GifStream, autoPlay:Bool = true)
	{
		super(x, y);
		if (stream != null)
			loadStream(stream, autoPlay);
	}

	public function loadStream(stream:GifStream, autoPlay:Bool = true):FlxGifStreamSprite
	{
		var old = streamGraphic;
		if (this.stream != null && this.stream != stream)
			this.stream.dispose();
		this.stream = stream;

		var bitmap = new BitmapData(stream.outputWidth, stream.outputHeight, true, 0);
		GifStreamBitmap.upload(bitmap, stream);
		streamGraphic = FlxGraphic.fromBitmapData(bitmap, false, null, false);
		streamGraphic.destroyOnNoUse = false;
		loadGraphic(streamGraphic);
		if (stream.step > 1)
		{
			scale.set(stream.width / stream.outputWidth, stream.height / stream.outputHeight);
			updateHitbox();
		}
		if (old != null)
			old.destroy();

		player = new GifStreamPlayer(stream);
		player.onComplete = () -> if (onGifComplete != null) onGifComplete();
		player.onLoop = () -> if (onGifLoop != null) onGifLoop();
		player.onFrame = index -> if (onGifFrame != null) onGifFrame(index);
		if (autoPlay)
			player.play();
		return this;
	}

	public function loadStreamBytes(bytes:Bytes, maxSize:Int = 0, autoPlay:Bool = true):FlxGifStreamSprite
	{
		return loadStream(new GifStream(bytes, maxSize), autoPlay);
	}

	public function loadStreamAsset(id:String, maxSize:Int = 0, autoPlay:Bool = true):FlxGifStreamSprite
	{
		return loadStreamBytes(openfl.utils.Assets.getBytes(id), maxSize, autoPlay);
	}

	#if sys
	public function loadStreamFile(path:String, maxSize:Int = 0, autoPlay:Bool = true):FlxGifStreamSprite
	{
		return loadStream(GifStream.fromFile(path, maxSize), autoPlay);
	}
	#end

	public function playGif(restart:Bool = false):Void
	{
		if (player == null)
			return;
		player.play(restart);
		refresh();
	}

	public function pauseGif():Void
	{
		if (player != null)
			player.pause();
	}

	public function stopGif():Void
	{
		if (player == null)
			return;
		player.stop();
		refresh();
	}

	public function gotoGifFrame(index:Int):Void
	{
		if (player == null)
			return;
		player.goto(index);
		refresh();
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (player != null && player.update(elapsed * 1000))
			refresh();
	}

	override public function destroy():Void
	{
		super.destroy();
		if (streamGraphic != null)
			streamGraphic.destroy();
		streamGraphic = null;
		if (stream != null)
			stream.dispose();
		stream = null;
		player = null;
	}

	function refresh():Void
	{
		if (streamGraphic != null && stream != null)
			GifStreamBitmap.upload(streamGraphic.bitmap, stream);
	}

	function get_gifFrame():Int
	{
		return stream == null ? 0 : stream.frame;
	}

	function get_gifPlaying():Bool
	{
		return player != null && player.playing;
	}

	function get_gifSpeed():Float
	{
		return player == null ? 1 : player.speed;
	}

	function set_gifSpeed(value:Float):Float
	{
		if (player != null)
			player.speed = value;
		return value;
	}
}
#end
