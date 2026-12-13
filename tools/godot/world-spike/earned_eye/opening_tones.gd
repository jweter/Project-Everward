extends RefCounted
## Original one-shot interface sounds. The editor export uses this same bank.
## Each tap is [onset in ms, length in ms, MIDI pitch, level]. No samples.
const RATE := 48000
const SCORE := {
	"eye": [[0, 125, 57, 0.70], [86, 155, 64, 0.85]],
	"grasp": [[0, 118, 54, 0.85]],
	"intake": [[0, 114, 64, 0.65], [90, 170, 71, 0.80]],
	"interrupted": [[0, 108, 58, 0.76], [74, 128, 50, 0.72]],
	"critical": [[0, 94, 74, 0.90], [132, 115, 71, 0.94]],
	"empty": [[0, 115, 62, 0.88], [94, 190, 50, 0.95]],
	"charged": [[0, 110, 62, 0.64], [84, 174, 69, 0.80]],
}

static func render(cue: String) -> AudioStreamWAV:
	var taps: Array = SCORE[cue]
	var samples := PackedFloat32Array()
	for tap in taps:
		var start := int(tap[0]) * (RATE / 1000)
		var frames := int(tap[1]) * (RATE / 1000)
		samples.resize(maxi(samples.size(), start + frames))
		var hz := 440.0 * pow(2.0, (float(tap[2]) - 69.0) / 12.0)
		for i in frames:
			var phase := TAU * hz * float(i) / RATE
			var t := float(i) / (frames - 1)
			var attack := smoothstep(0.0, 0.005, float(i) / RATE)
			var decay := (1.0 - t) * (1.0 - t)
			var bell := sin(phase) + 0.26 * decay * sin(phase * 2.01) + 0.09 * decay * sin(phase * 3.97)
			samples[start + i] += 0.48 * float(tap[3]) * attack * decay * bell
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream
