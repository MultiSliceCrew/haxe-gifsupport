# haxe-gifsupport

A Haxe/C++ library to support GIF files for projects that use Haxe.

- Decodes static and animated GIFs (GIF87a and GIF89a) into fully composited RGBA frames
- Reads comments, background color, pixel aspect ratio and per-frame regions
- Probes GIF info without decoding pixels, or decodes only the first frames
- Encodes RGBA frames into animated GIFs, with automatic palette generation and transparency
- Frame difference optimization, Floyd-Steinberg dithering and comment writing
- Slice, reverse, ping-pong, join, crop, trim, pad, resize (nearest or smooth), flip and rotate animations
- Color effects: grayscale, invert, tint, brightness, contrast, saturation, opacity, fades and chroma key
- Record any OpenFL display object or the whole stage into a GIF
- Sprite sheet export with Sparrow XML and JSON atlases
- Native C++ backend on hxcpp targets (Windows, Linux, macOS, Android, iOS)
- Pure Haxe fallback for every other target (HTML5, HashLink, Neko, JS, interp)
- Ready-to-use OpenFL `Bitmap` and HaxeFlixel `FlxSprite` players
- Forward, reverse and ping-pong playback, frame ranges and frame events
- Background decoding on threaded targets and a memory-limited GIF cache
- Streaming playback that decodes one frame at a time for huge GIFs, with downscaling and keyframes
- Flixel animations that keep the delay of every frame and fit the GPU texture size
- No external dependencies

## Installation

```bash
haxelib git haxe-gifsupport https://github.com/MultiSliceCrew/haxe-gifsupport
```

Lime/OpenFL/Flixel projects:

```xml
<haxelib name="haxe-gifsupport" />
```

Plain Haxe projects:

```hxml
-lib haxe-gifsupport
```

## Usage

### Decoding

```haxe
import gifsupport.Gif;

var gif = Gif.fromBytes(bytes);
var gif = Gif.fromFile("assets/images/dance.gif");

var info = '${gif.width}x${gif.height}, ${gif.numFrames} frames, ${gif.duration} ms';

for (frame in gif.frames)
{
	var rgba = frame.pixels;
	var delay = frame.delay;
}
```

Every frame is a full `width * height * 4` RGBA buffer with disposal, transparency, interlacing and frame offsets already applied, so any frame can be displayed directly.

| Field | Description |
| --- | --- |
| `width`, `height` | Canvas size |
| `frames` | `Array<GifFrame>` with `pixels` (RGBA `Bytes`), `delay` (ms), `disposal`, and the raw frame region `x`, `y`, `regionWidth`, `regionHeight`, `interlaced` |
| `loopCount` | Raw NETSCAPE loop value: `-1` no extension, `0` infinite, `n` extra loops |
| `playCount` | Total plays: `0` infinite, otherwise how many times the animation runs |
| `duration` | Sum of all frame delays in ms |
| `averageFrameRate` | Frames per second based on the total duration |
| `version` | `"GIF87a"` or `"GIF89a"` |
| `comments` | Text from comment extensions |
| `backgroundColor` | ARGB background color from the global palette, `-1` when missing |
| `pixelAspectRatio` | Pixel aspect ratio, `0` when unspecified |
| `getFrameAt(time)` | Frame shown at a given time in ms, respecting the play count |

### Probing and partial decoding

```haxe
var info = Gif.probe(bytes);
var memory = info.decodedSize;

var preview = Gif.firstFrame(bytes);
var intro = Gif.fromBytes(bytes, 10);
```

`Gif.probe` reads size, frame count, loop count, duration and comments without decompressing any pixels, so it is cheap even for huge files. `Gif.fromBytes(bytes, maxFrames)` stops after `maxFrames` frames, which is useful for thumbnails and previews.

Frame delays follow browser behavior: delays of 10 ms or less are played as 100 ms.

### Encoding

```haxe
import gifsupport.GifEncoder;

var encoder = new GifEncoder(320, 240);
encoder.addFrame(frameA, 100);
encoder.addFrame(frameB, 100);
var bytes = encoder.finish();
```

`loopCount` defaults to `0` (loop forever); pass `-1` for a GIF that plays once. Frames with up to 256 colors are stored losslessly, frames with more colors are quantized with median cut.

```haxe
var encoder = new GifEncoder(320, 240, 0, {optimize: true, dither: true, alphaThreshold: 128});
encoder.addComment("Made with haxe-gifsupport");
```

| Option | Default | Description |
| --- | --- | --- |
| `optimize` | `true` | Stores only the changed rectangle of each frame and reuses unchanged pixels, which makes most animations much smaller |
| `dither` | `false` | Floyd-Steinberg dithering when a frame has more than 256 colors |
| `alphaThreshold` | `128` | Pixels with alpha below this value become transparent |

A decoded `Gif` can be re-encoded with `gif.encode(options)` or `gif.save(path, options)`, comments included.

### Editing

```haxe
var clip = gif.slice(2, 8);
var backwards = gif.reverse();
var faster = gif.withSpeed(2);
var face = gif.crop(10, 10, 64, 64);
var small = gif.resize(160, 120);
```

Every method returns a new `Gif` and keeps the loop count and comments.

More edits live in `gifsupport.tools` and read well with `using`:

```haxe
using gifsupport.tools.GifTransform;
using gifsupport.tools.GifEffects;

var mirrored = gif.flipX();
var sideways = gif.rotate(1);
var loop = gif.pingPong();
var both = gif.concat(other);
var thumb = gif.fitInside(128, 128);
var boxed = gif.pad(320, 240, 0xFF000000);
var tight = gif.trim();
var smaller = gif.removeDuplicates();
var timed = gif.withDuration(2000);

var gray = gif.grayscale();
var red = gif.tint(0xFF0000, 0.5);
var punchy = gif.adjust(0.1, 0.2, 0.3);
var ghost = gif.opacity(0.5).fade(true, true);
var keyed = gif.chromaKey(0x00FF00, 40);
var main = gif.dominantColor();
```

| `GifTransform` | `GifEffects` |
| --- | --- |
| `slice`, `reverse`, `pingPong`, `concat` | `grayscale`, `invert`, `tint` |
| `withSpeed`, `withDelay`, `withDuration`, `removeDuplicates` | `adjust` (brightness, contrast, saturation) |
| `crop`, `trim`, `pad` | `opacity`, `fade` |
| `resize` (nearest or smooth), `scale`, `fitInside` | `replaceColor`, `chromaKey` |
| `flipX`, `flipY`, `rotate` (quarter turns) | `dominantColor`, `mapPixels` |

### Sprite sheets

```haxe
var sheet = gif.toSpriteSheet(4, 1);
var xml = sheet.toSparrowXml("dance.png", "dance");
var json = sheet.toJson("dance.png", "dance");
```

`toSpriteSheet(columns, padding)` packs every frame into a single RGBA image; with `columns = 0` the grid is chosen automatically. `sheet.pixels` holds the image, `sheet.frames` the position and delay of each frame, and `sheet.frameRate` the average frame rate. The Sparrow XML works with Friday Night Funkin' style `FlxAtlasFrames.fromSparrow`, the JSON uses the TexturePacker/Aseprite array format with per-frame `duration`.

### OpenFL

```haxe
import gifsupport.openfl.GifBitmap;

var bitmap = GifBitmap.fromAsset("assets/images/dance.gif");
addChild(bitmap);

bitmap.pause();
bitmap.play();
bitmap.gotoFrame(3);
bitmap.addEventListener(Event.COMPLETE, onDone);
```

`GifBitmap.toBitmapData(gif, index)` converts a single frame to `BitmapData`, `GifBitmap.spriteSheetToBitmapData(sheet)` converts a sprite sheet and `GifBitmap.rgbaToBitmapData(pixels, width, height)` converts any RGBA buffer.

### Recording

```haxe
var recorder = new gifsupport.openfl.GifRecorder();
recorder.startStage(15, 0.5);

var gif = recorder.stop();
gif.save("capture.gif");
```

`GifRecorder` draws any `DisplayObject` (or the whole stage) at the chosen frame rate and scale, keeps the real time between frames as the delay and stops on its own after `maxFrames`.

### HaxeFlixel

```haxe
import gifsupport.flixel.FlxGifSprite;

var sprite = new FlxGifSprite(100, 100);
sprite.loadGifAsset("assets/images/dance.gif");
add(sprite);

sprite.playback.speed = 2;
sprite.onGifComplete = () -> sprite.kill();
```

Works with Flixel 5 and 6. Methods: `loadGif`, `loadGifBytes`, `loadGifAsset`, `loadGifFile`, `loadGifAsync`, `playGif`, `playGifRange`, `pauseGif`, `resumeGif`, `stopGif`, `gotoGifFrame`. Properties: `gifSpeed`, `gifMode`, `onGifFrame`.

`FlxGifSprite` keeps the exact delay of every frame and packs all frames into one texture when they fit (`usesAtlas`), falling back to one texture per frame for very large GIFs. Set `useAtlas = false` before loading to always use one texture per frame. To use a GIF as a regular Flixel animation backed by a single texture, use `FlxGifAtlas`:

```haxe
import gifsupport.flixel.FlxGifAtlas;

var sprite = new FlxSprite();
FlxGifAtlas.loadGifAsset(sprite, "assets/images/dance.gif", "dance");

var frames = FlxGifAtlas.framesFromGif(gif, "dance");
```

The animation keeps the delay of every frame by repeating frames at the shortest common delay, unless `frameRate` is passed or `FlxGifAtlas.exactTiming` is `false`. It loops unless the GIF plays only once. Sheets larger than the GPU texture limit (`FlxG.bitmap.maxTextureSize`, or `FlxGifAtlas.maxTextureSize`) are scaled down and the sprite is scaled back up, so the GIF always loads. `loadGifAsset` reuses the texture of GIFs that are already loaded (`FlxGifAtlas.cacheAssets`), and `loadGifAsync` decodes in the background.

### Playback without a framework

```haxe
var playback = new GifPlayback(gif);
playback.mode = PING_PONG;
playback.loops = 3;
playback.onFrame = index -> trace(index);
playback.play();

playback.playRange(2, 6);

if (playback.update(elapsedMs))
	draw(gif.frames[playback.frame]);
```

`mode` is `FORWARD`, `REVERSE` or `PING_PONG`, `loops` overrides the loop count of the file (`0` loops forever), a negative `speed` plays backwards and `progress` goes from 0 to 1 inside the current range.

### Background decoding and caching

```haxe
GifLoader.load(bytes, gif -> sprite.loadGif(gif), error -> trace(error));
GifLoader.loadMany([a, b, c], gifs -> start(gifs));

var gif = GifCache.fromBytes("dance", bytes);
GifCache.maxMemory = 128 * 1024 * 1024;
```

`GifLoader` decodes on another thread on targets with threads and calls back on the main thread (Lime's update loop, or `haxe.MainLoop`; call `GifLoader.poll()` yourself in other setups). On other targets it decodes right away. `GifCache` keeps decoded GIFs by key and drops the oldest ones when `maxMemory` is reached. `gif.memorySize` tells how many bytes the frames use.

### Streaming big GIFs

```haxe
var stream = GifStream.fromFile("assets/images/huge.gif", 512, 16);
stream.next();
var rgba = stream.pixels;

var bitmap = GifStreamBitmap.fromAsset("assets/images/huge.gif", 512);
var sprite = new FlxGifStreamSprite(0, 0, GifStream.fromFile(path, 512));
```

`GifStream` keeps the compressed frames and decodes one frame at a time into a single canvas, so memory stays around `width * height * 8` bytes no matter how many frames the file has. `maxSize` halves the output until it fits, and the players scale it back to the original size. `keyframeInterval` stores a canvas every N frames so `seek` going backwards does not replay from the start. `GifStreamPlayer` handles the timing, loops and play count, and `GifStreamBitmap` and `FlxGifStreamSprite` upload each new frame into one texture.

## Packages

| Package | Contents |
| --- | --- |
| `gifsupport` | `Gif`, `GifFrame`, `GifInfo`, `GifEncoder`, `GifPlayback`, `GifLoader`, `GifCache`, `GifSpriteSheet`, `GifStream`, `GifStreamPlayer` |
| `gifsupport.tools` | `GifTransform` and `GifEffects` |
| `gifsupport.openfl` | `GifBitmap`, `GifStreamBitmap` and `GifRecorder` |
| `gifsupport.flixel` | `FlxGifSprite`, `FlxGifStreamSprite` and `FlxGifAtlas` |
| `gifsupport.backend` | Native and pure Haxe decoders and encoders (internal) |
| `gifsupport.native` | hxcpp externs (internal) |

## Backends

| Target | Backend |
| --- | --- |
| hxcpp (Windows, Linux, macOS, Android, iOS) | Native C++ (`project/src`) |
| Everything else | Pure Haxe (`gifsupport.backend`) |

Define `gifsupport_pure_haxe` to force the Haxe backend on hxcpp.

The C++ sources live in `project/` and are compiled into the hxcpp build automatically through `project/Build.xml`, no extra setup or prebuilt binaries are needed.

## Limits

- Canvas size is capped at 67,108,864 pixels per frame
- `Gif` keeps all frames decoded in memory (`width * height * 4 * frames` bytes), use `GifStream` for very long or very large animations

## Tests

```bash
haxelib dev haxe-gifsupport .
haxe test/cpp.hxml && ./bin/cpp/Main
haxe test/cpp-pure.hxml && ./bin/cpp-pure/Main
haxe test/neko.hxml && neko bin/test.n
haxe test/js.hxml && node bin/test.js
haxe test/interp.hxml
```

## License

MIT
