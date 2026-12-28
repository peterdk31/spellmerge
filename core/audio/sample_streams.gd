class_name SampleStreams
extends RefCounted
## What a voice is given to play where the browser plays the game's sounds itself (the web's samples), so a sound
## starts for nearly nothing (2026-12-28).
##
## Godot 4.7 sets up a stream's decoder on every play, a sample's too, though the browser plays its own decoded copy
## and the decoder is never asked for a note. For an `.ogg` that is most of what a start costs: 0.9 of its 1.2 ms in
## Chrome, about once a frame with four players fighting.
##
## The browser keeps the copy by the stream object. So a sound is readied (`ready`, behind the loading screen:
## `sound_warmup.gd`) through a stand-in: an `AudioStreamOggVorbis` that holds the sound's packets while it is
## decoded, and from then on `nothing()`: the smallest Ogg Vorbis there is, a moment's silence, set up in microseconds.
## A voice asks for it as it plays (`of`). The sound itself stays as it was, for its length and for whoever streams it.
##
## Whoever plays an effect plays `of` it: the sound itself is not readied, and would be decoded as it is first heard.
## A sound the browser has already (a menu's click, heard before the loading screen) is left as it is.
##
## Off the web nothing is readied, so `of` is the sound itself.

## The three headers of an Ogg Vorbis file of silence (the Vorbis I specification, section 4.2): one
## channel at 44,100 Hz in blocks of 64; no comments; one codebook of two entries, one floor, one residue, one mapping
## and one mode, each as empty as it may be.
const HEADERS: PackedStringArray = [
	"01766f726269730000000001" + "44ac0000" + "000000000000000000000000" + "6601",
	"03766f72626973" + "0000000000000000" + "01",
	"05766f72626973004243560100020000000000000010000028000000000000000000000000000000000000000000000000000001",
]
const RATE: float = 44100.0
## Its packets of silence (one zero byte: the only mode, its floor unused), 32 frames each but the first. A few, and not
## none: Godot decodes the first 128 frames as a playback starts, and complains when there are none.
const SILENT_PACKETS: int = 17
const PACKET_FRAMES: int = 32

## The stand-in of each sound readied, for the session (as the browser keeps its copy).
static var _stands: Dictionary[AudioStream, AudioStream] = {}
## The silence's packets, made once.
static var _nothing: OggPacketSequence = null


## Has the browser decode and keep `sound`, unless it has it. Whether it was decoded now.
static func ready(sound: AudioStream) -> bool:
	if sound == null or _stands.has(sound) or not sound.can_be_sampled() or AudioServer.is_stream_registered_as_sample(sound):
		return false
	var ogg := sound as AudioStreamOggVorbis
	if ogg == null:
		# Any other kind plays as it is.
		AudioServer.register_stream_as_sample(sound)
		return true
	var stand := AudioStreamOggVorbis.new()
	stand.packet_sequence = ogg.packet_sequence
	# (A loop is the copy's: told as it is decoded.)
	stand.loop = ogg.loop
	stand.loop_offset = ogg.loop_offset
	AudioServer.register_stream_as_sample(stand)
	stand.packet_sequence = nothing()
	_stands[sound] = stand
	return true


## What a voice plays for `sound`: its stand-in, or itself when it has none.
static func of(sound: AudioStream) -> AudioStream:
	return _stands.get(sound, sound)


## The packets of a moment's silence.
static func nothing() -> OggPacketSequence:
	if _nothing == null:
		_nothing = OggPacketSequence.new()
		var silence: Array[PackedByteArray] = []
		for i in SILENT_PACKETS:
			silence.append(PackedByteArray([0]))
		_nothing.packet_data = [[HEADERS[0].hex_decode()], [HEADERS[1].hex_decode(), HEADERS[2].hex_decode()], silence]
		_nothing.granule_positions = PackedInt64Array([0, 0, (SILENT_PACKETS - 1) * PACKET_FRAMES])
		_nothing.sampling_rate = RATE
	return _nothing


## Every stand-in is let go (tests).
static func forget() -> void:
	_stands.clear()
