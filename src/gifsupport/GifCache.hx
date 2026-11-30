package gifsupport;

import haxe.io.Bytes;

class GifCache
{
	public static var maxMemory:Float = 256 * 1024 * 1024;
	public static var memory(default, null):Float = 0;
	public static var count(get, never):Int;

	static var entries:Map<String, Gif> = new Map();
	static var order:Array<String> = [];

	public static function get(key:String):Null<Gif>
	{
		var gif = entries.get(key);
		if (gif != null)
			touch(key);
		return gif;
	}

	public static function has(key:String):Bool
	{
		return entries.exists(key);
	}

	public static function set(key:String, gif:Gif):Gif
	{
		remove(key);
		entries.set(key, gif);
		order.push(key);
		memory += gif.memorySize;
		trim();
		return gif;
	}

	public static function getOrLoad(key:String, loader:Void->Gif):Gif
	{
		var cached = get(key);
		return cached != null ? cached : set(key, loader());
	}

	public static function fromBytes(key:String, bytes:Bytes, maxFrames:Int = 0):Gif
	{
		return getOrLoad(key, () -> Gif.fromBytes(bytes, maxFrames));
	}

	#if sys
	public static function fromFile(path:String, maxFrames:Int = 0):Gif
	{
		return getOrLoad(path, () -> Gif.fromFile(path, maxFrames));
	}
	#end

	public static function remove(key:String):Bool
	{
		var gif = entries.get(key);
		if (gif == null)
			return false;
		entries.remove(key);
		order.remove(key);
		memory -= gif.memorySize;
		if (memory < 0)
			memory = 0;
		return true;
	}

	public static function clear():Void
	{
		entries = new Map();
		order = [];
		memory = 0;
	}

	public static function trim(?limit:Float):Void
	{
		var budget = limit == null ? maxMemory : limit;
		while (memory > budget && order.length > 1)
			remove(order[0]);
	}

	static function touch(key:String):Void
	{
		order.remove(key);
		order.push(key);
	}

	static function get_count():Int
	{
		return order.length;
	}
}
