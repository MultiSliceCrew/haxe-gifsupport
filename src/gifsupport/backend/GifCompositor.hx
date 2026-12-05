package gifsupport.backend;

import gifsupport.backend.GifParser;
import haxe.io.Bytes;

class GifCompositor
{
	public var width(default, null):Int;
	public var height(default, null):Int;
	public var canvas(default, null):Bytes;

	var saved:Bytes = null;
	var indices:Bytes = null;

	public function new(width:Int, height:Int)
	{
		this.width = width;
		this.height = height;
		canvas = Bytes.alloc(width * height * 4);
		clear();
	}

	public function clear():Void
	{
		canvas.fill(0, canvas.length, 0);
		saved = null;
	}

	public function draw(raw:ParsedFrame):Void
	{
		if (raw.disposal == 3)
		{
			if (saved == null || saved.length != canvas.length)
				saved = Bytes.alloc(canvas.length);
			saved.blit(0, canvas, 0, canvas.length);
		}

		var framePixels:Float = raw.width * 1.0 * raw.height;
		if (framePixels <= 0 || framePixels > GifParser.MAX_CANVAS_PIXELS)
			return;

		var count = raw.width * raw.height;
		if (indices == null || indices.length < count)
			indices = Bytes.alloc(count);
		var view = indices.length == count ? indices : indices.sub(0, count);
		var decoded = HaxeDecoder.decompress(raw, view);
		var rowMap = HaxeDecoder.buildRowMap(raw.height, raw.interlaced);
		var palette = raw.palette;
		var paletteSize = palette == null ? 0 : Std.int(palette.length / 3);

		for (n in 0...decoded)
		{
			var index = view.get(n);
			if (index == raw.transparentIndex || index >= paletteSize)
				continue;

			var x = raw.left + n % raw.width;
			var y = raw.top + rowMap[Std.int(n / raw.width)];
			if (x >= width || y >= height)
				continue;

			var target = (y * width + x) * 4;
			var color = index * 3;
			canvas.set(target, palette.get(color));
			canvas.set(target + 1, palette.get(color + 1));
			canvas.set(target + 2, palette.get(color + 2));
			canvas.set(target + 3, 255);
		}
	}

	public function dispose(raw:ParsedFrame):Void
	{
		if (raw.disposal == 2)
		{
			var right = raw.left + raw.width < width ? raw.left + raw.width : width;
			var bottom = raw.top + raw.height < height ? raw.top + raw.height : height;
			if (right > raw.left)
				for (y in raw.top...bottom)
					canvas.fill((y * width + raw.left) * 4, (right - raw.left) * 4, 0);
		}
		else if (raw.disposal == 3 && saved != null)
		{
			canvas.blit(0, saved, 0, saved.length);
		}
	}

	public function snapshot():Bytes
	{
		return canvas.sub(0, canvas.length);
	}

	public function restore(pixels:Bytes):Void
	{
		canvas.blit(0, pixels, 0, canvas.length);
		saved = null;
	}
}
