package gifsupport.flixel;

#if flixel
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxImageFrame;
import gifsupport.openfl.GifBitmap;
import haxe.io.Bytes;

class FlxGifSprite extends FlxSprite
{
	public var gif(default, null):Gif;
	public var playback(default, null):GifPlayback;
	public var gifFrame(get, never):Int;
	public var gifPlaying(get, never):Bool;
	public var onGifComplete:Void->Void;
	public var onGifLoop:Void->Void;
	public var onGifFrame:Int->Void;
	public var gifSpeed(get, set):Float;
	public var gifMode(get, set):GifPlayMode;
	public var usesAtlas(default, null):Bool = false;
	public var useAtlas:Bool = true;

	var gifGraphics:Array<FlxGraphic> = [];
	var gifImageFrames:Array<FlxImageFrame> = [];
	var gifAtlasFrames:Array<FlxFrame> = [];

	public function new(x:Float = 0, y:Float = 0, ?gif:Gif, autoPlay:Bool = true)
	{
		super(x, y);
		if (gif != null)
			loadGif(gif, autoPlay);
	}

	public function loadGif(gif:Gif, autoPlay:Bool = true):FlxGifSprite
	{
		var oldGraphics = gifGraphics;

		this.gif = gif;
		gifGraphics = [];
		gifImageFrames = [];
		gifAtlasFrames = [];
		usesAtlas = false;

		if (useAtlas && gif.frames.length > 1 && FlxGifAtlas.fit(gif) == gif)
		{
			var sheet = gif.toSpriteSheet(0, 1);
			var graphic = FlxGraphic.fromBitmapData(GifBitmap.spriteSheetToBitmapData(sheet), false, null, false);
			graphic.destroyOnNoUse = false;
			gifGraphics.push(graphic);
			var atlas = FlxAtlasFrames.fromSparrow(graphic, sheet.toSparrowXml("gif.png", "gif"));
			gifAtlasFrames = atlas.frames.copy();
			frames = atlas;
			usesAtlas = true;
		}
		else
		{
			for (i in 0...gif.frames.length)
			{
				var graphic = FlxGraphic.fromBitmapData(GifBitmap.toBitmapData(gif, i), false, null, false);
				graphic.destroyOnNoUse = false;
				gifGraphics.push(graphic);
				gifImageFrames.push(FlxImageFrame.fromGraphic(graphic));
			}

			frames = gifImageFrames[0];
		}

		for (graphic in oldGraphics)
			graphic.destroy();

		playback = new GifPlayback(gif);
		playback.onComplete = function()
		{
			if (onGifComplete != null)
				onGifComplete();
		};
		playback.onLoop = function()
		{
			if (onGifLoop != null)
				onGifLoop();
		};
		playback.onFrame = function(index:Int)
		{
			if (onGifFrame != null)
				onGifFrame(index);
		};

		if (autoPlay)
			playback.play();

		return this;
	}

	public function loadGifAsync(bytes:Bytes, autoPlay:Bool = true, ?onLoaded:FlxGifSprite->Void, ?onError:String->Void):Void
	{
		GifLoader.load(bytes, function(gif:Gif):Void
		{
			if (!exists)
				return;
			loadGif(gif, autoPlay);
			if (onLoaded != null)
				onLoaded(this);
		}, onError);
	}

	public function playGifRange(start:Int, end:Int = -1):Void
	{
		if (playback == null)
			return;
		playback.playRange(start, end);
		showGifFrame(playback.frame);
	}

	public function resumeGif():Void
	{
		if (playback != null)
			playback.resume();
	}

	public function loadGifBytes(bytes:Bytes, autoPlay:Bool = true):FlxGifSprite
	{
		return loadGif(Gif.fromBytes(bytes), autoPlay);
	}

	public function loadGifAsset(id:String, autoPlay:Bool = true):FlxGifSprite
	{
		return loadGifBytes(openfl.utils.Assets.getBytes(id), autoPlay);
	}

	#if sys
	public function loadGifFile(path:String, autoPlay:Bool = true):FlxGifSprite
	{
		return loadGif(Gif.fromFile(path), autoPlay);
	}
	#end

	public function playGif(restart:Bool = false):Void
	{
		if (playback == null)
			return;
		playback.play(restart);
		showGifFrame(playback.frame);
	}

	public function pauseGif():Void
	{
		if (playback != null)
			playback.pause();
	}

	public function stopGif():Void
	{
		if (playback == null)
			return;
		playback.stop();
		showGifFrame(0);
	}

	public function gotoGifFrame(index:Int):Void
	{
		if (playback == null)
			return;
		playback.goto(index);
		showGifFrame(playback.frame);
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (playback != null && playback.update(elapsed * 1000))
			showGifFrame(playback.frame);
	}

	override public function destroy():Void
	{
		super.destroy();

		for (graphic in gifGraphics)
			graphic.destroy();

		gifGraphics = [];
		gifImageFrames = [];
		gifAtlasFrames = [];
		playback = null;
		gif = null;
	}

	function showGifFrame(index:Int):Void
	{
		if (usesAtlas)
		{
			if (index >= 0 && index < gifAtlasFrames.length)
				frame = gifAtlasFrames[index];
			return;
		}

		if (index < 0 || index >= gifImageFrames.length)
			return;

		var imageFrame = gifImageFrames[index];
		graphic = imageFrame.parent;
		frame = imageFrame.frame;
	}

	function get_gifFrame():Int
	{
		return playback == null ? 0 : playback.frame;
	}

	function get_gifSpeed():Float
	{
		return playback == null ? 1 : playback.speed;
	}

	function set_gifSpeed(value:Float):Float
	{
		if (playback != null)
			playback.speed = value;
		return value;
	}

	function get_gifMode():GifPlayMode
	{
		return playback == null ? FORWARD : playback.mode;
	}

	function set_gifMode(value:GifPlayMode):GifPlayMode
	{
		if (playback != null)
			playback.mode = value;
		return value;
	}

	function get_gifPlaying():Bool
	{
		return playback != null && playback.playing;
	}
}
#end
