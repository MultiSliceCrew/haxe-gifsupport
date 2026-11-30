package gifsupport;

import haxe.io.Bytes;

class GifLoader
{
	public static var threaded(get, never):Bool;

	static var pending:Array<Void->Void> = [];
	static var pumping:Bool = false;
	static var mainEvent:Null<haxe.MainLoop.MainEvent> = null;
	static var active:Int = 0;
	#if target.threaded
	static var mutex:sys.thread.Mutex = new sys.thread.Mutex();
	#end

	public static function load(bytes:Bytes, onComplete:Gif->Void, ?onError:String->Void, maxFrames:Int = 0):Void
	{
		run(() -> Gif.fromBytes(bytes, maxFrames), onComplete, onError);
	}

	public static function probe(bytes:Bytes, onComplete:GifInfo->Void, ?onError:String->Void):Void
	{
		run(() -> Gif.probe(bytes), onComplete, onError);
	}

	#if sys
	public static function loadFile(path:String, onComplete:Gif->Void, ?onError:String->Void, maxFrames:Int = 0):Void
	{
		run(() -> Gif.fromFile(path, maxFrames), onComplete, onError);
	}
	#end

	public static function loadMany(list:Array<Bytes>, onComplete:Array<Gif>->Void, ?onError:String->Void, maxFrames:Int = 0):Void
	{
		var results:Array<Gif> = [for (_ in list) null];
		var remaining = list.length;
		var failed = false;

		if (remaining == 0)
		{
			onComplete(results);
			return;
		}

		for (i in 0...list.length)
		{
			load(list[i], function(gif:Gif):Void
			{
				if (failed)
					return;
				results[i] = gif;
				remaining--;
				if (remaining == 0)
					onComplete(results);
			}, function(error:String):Void
			{
				if (failed)
					return;
				failed = true;
				if (onError != null)
					onError(error);
			}, maxFrames);
		}
	}

	public static function poll():Void
	{
		var callbacks:Array<Void->Void>;

		#if target.threaded
		mutex.acquire();
		#end
		callbacks = pending;
		pending = [];
		#if target.threaded
		mutex.release();
		#end

		for (callback in callbacks)
			callback();

		if (active <= 0 && mainEvent != null)
		{
			mainEvent.stop();
			mainEvent = null;
			pumping = false;
		}
	}

	public static function busy():Bool
	{
		return active > 0;
	}

	static function run<T>(task:Void->T, onComplete:T->Void, onError:Null<String->Void>):Void
	{
		#if target.threaded
		active++;
		pump();
		sys.thread.Thread.create(function():Void
		{
			var callback:Void->Void;

			try
			{
				var result = task();
				callback = () ->
				{
					active--;
					onComplete(result);
				};
			}
			catch (e:Dynamic)
			{
				var message = Std.string(e);
				callback = () ->
				{
					active--;
					if (onError != null)
						onError(message);
				};
			}

			mutex.acquire();
			pending.push(callback);
			mutex.release();
		});
		#else
		var result:Null<T> = null;
		var error:Null<String> = null;

		try
		{
			result = task();
		}
		catch (e:Dynamic)
		{
			error = Std.string(e);
		}

		if (error != null)
		{
			if (onError != null)
				onError(error);
		}
		else
			onComplete(result);
		#end
	}

	static function pump():Void
	{
		if (pumping)
			return;

		#if lime
		var app = lime.app.Application.current;
		if (app != null)
		{
			pumping = true;
			app.onUpdate.add(_ -> poll());
			return;
		}
		#end

		pumping = true;
		mainEvent = haxe.MainLoop.add(poll);
	}

	static function get_threaded():Bool
	{
		#if target.threaded
		return true;
		#else
		return false;
		#end
	}
}
