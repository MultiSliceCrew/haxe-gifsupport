1.3.0 (11/30/2026)
------------------

* Added `gifsupport.tools.GifTransform` with `pingPong`, `concat`, `withDelay`, `withDuration`, `removeDuplicates`, `trim`, `pad`, `scale`, `fitInside`, `flipX`, `flipY`, `rotate` and `mapFrames`
* Added smooth (bilinear, alpha aware) resizing with `resize(width, height, true)`
* Added `gifsupport.tools.GifEffects` with `grayscale`, `invert`, `tint`, `adjust`, `opacity`, `fade`, `replaceColor`, `chromaKey`, `dominantColor` and `mapPixels`
* Added `gifsupport.openfl.GifRecorder` to record display objects or the stage into a GIF
* Moved the editing code out of `Gif` into `GifTransform`; the `Gif` methods still work
* Added `Gif.withFrames()`
