package gifsupport;

enum abstract GifPlayMode(Int) from Int to Int
{
	var FORWARD = 0;
	var REVERSE = 1;
	var PING_PONG = 2;
}
