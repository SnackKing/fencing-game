extends RefCounted
## Deterministic 60 fps replay video + synchronized audio exporter.
## Uses macOS AVFoundation (.mp4), Windows ffmpeg or built-in QuickTime (.mov)
## fallback, and HTML5 MediaRecorder on WebGL2—zero user installs required.
const World = preload("res://simulation/world.gd")
const TouchReplay = preload("res://replay/touch_replay.gd")
const Steel = preload("res://audio/steel.gd")

enum Target { SAVE_ONLY, TIKTOK, INSTAGRAM, YOUTUBE, PHONE_QR }
const TIKTOK_UPLOAD_URL := "https://www.tiktok.com/tiktokstudio/upload"
const INSTAGRAM_URL := "https://www.instagram.com/"
const YOUTUBE_UPLOAD_URL := "https://www.youtube.com/upload"
const GAME_SHARE_URL := "https://snackking.itch.io/double-touch"
const FPS := 60
const AUDIO_RATE := 48000
const MAX_EXPORT_FRAMES := 540 # 9.0 s ceiling

var exporting := false
var progress := 0.0
var status_text := ""
var last_export_path := ""
var last_copied_caption := ""
var last_qr_url := ""
var custom_output_dir := ""
var _cached_key := ""
var _cached_path := ""
var _fallback_bank := {}

func _audio_bank(app) -> Dictionary:
	if app and app.sound and not app.sound.clips.is_empty():
		return app.sound.clips
	if _fallback_bank.is_empty():
		_fallback_bank = Steel.bank()
		_fallback_bank["tip"] = app.sound.synth(2950,0.04,0.6)
		_fallback_bank["box"] = app.sound.synth(510,0.53,0.01)
		_fallback_bank["crowd"] = app.sound.synth(54,3.4,1.0)
	return _fallback_bank

static func crop_rect_for_9_16(img_size: Vector2i) -> Rect2i:
	var scale := minf(float(img_size.x)/1920.,float(img_size.y)/1080.)
	var ox := (float(img_size.x)-1920.*scale)*.5
	var oy := (float(img_size.y)-1080.*scale)*.5
	var x := clampi(roundi(ox+656.*scale),0,maxi(0,img_size.x-2))
	var y := clampi(roundi(oy),0,maxi(0,img_size.y-2))
	var w := maxi(2,mini(img_size.x-x,roundi(608.*scale)) & ~1)
	var h := maxi(2,mini(img_size.y-y,roundi(1080.*scale)) & ~1)
	return Rect2i(x,y,w,h)

static func crop_rect_for_16_9(img_size: Vector2i) -> Rect2i:
	var scale := minf(float(img_size.x)/1920.,float(img_size.y)/1080.)
	var ox := (float(img_size.x)-1920.*scale)*.5
	var oy := (float(img_size.y)-1080.*scale)*.5
	var x := clampi(roundi(ox),0,maxi(0,img_size.x-2))
	var y := clampi(roundi(oy),0,maxi(0,img_size.y-2))
	var w := maxi(2,mini(img_size.x-x,roundi(1920.*scale)) & ~1)
	var h := maxi(2,mini(img_size.y-y,roundi(1080.*scale)) & ~1)
	return Rect2i(x,y,w,h)

static func build_share_caption(clip,seat: int,target: int,is_vertical: bool) -> String:
	var action := "Double touch" if (clip.touches[0] and clip.touches[1]) else ("Touch scored" if clip.touches[seat] else "Exchange")
	if clip.touches[seat] and not clip.touches[1-seat]:
		action = clip.touches[seat].region+" touch"
	var tags := "#DoubleTouch #Fencing #Epee #IndieGame"
	if target==Target.YOUTUBE and is_vertical:
		tags += " #Shorts"
	return "%s in Double Touch — realistic 1st-person épée fencing sim. Play free: %s %s"%[action,GAME_SHARE_URL,tags]

static func _mac_encoder_path() -> String:
	var bundled := OS.get_executable_path().get_base_dir().path_join("epee-encode")
	if FileAccess.file_exists(bundled): return bundled
	var local := ProjectSettings.globalize_path("res://.tools/epee-encode")
	if FileAccess.file_exists(local): return local
	return ""

func _resolve_output_dir() -> String:
	if not custom_output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(custom_output_dir)
		return custom_output_dir
	for sys_dir in [OS.SYSTEM_DIR_DOWNLOADS,OS.SYSTEM_DIR_MOVIES,OS.SYSTEM_DIR_DESKTOP]:
		var candidate := OS.get_system_dir(sys_dir)
		if not candidate.is_empty() and DirAccess.dir_exists_absolute(candidate):
			return candidate
	var fallback := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(fallback)
	return fallback

static func mix_pcm_s16(events: Array,frame_count: int,bank: Dictionary) -> PackedByteArray:
	var total_samples := maxi(1,roundi(float(frame_count)/float(FPS)*AUDIO_RATE))
	var mix := PackedFloat32Array()
	mix.resize(total_samples)
	if bank.has("crowd"):
		var crowd: AudioStreamWAV = bank["crowd"]
		var cbytes := crowd.data
		var ccount := maxi(1,cbytes.size()/2)
		var crate := float(crowd.mix_rate)/float(AUDIO_RATE)
		var cgain := db_to_linear(-27.)
		for i in total_samples:
			var src_idx := int(i*crate)%ccount
			mix[i] += (float(cbytes.decode_s16(src_idx*2))/32768.)*cgain
	for ev in events:
		var t_sec: float = ev[0]
		var key: String = ev[1]
		var db: float = ev[2]
		var pitch: float = ev[3]
		if not bank.has(key): continue
		var stream: AudioStreamWAV = bank[key]
		var sbytes := stream.data
		var scount := sbytes.size()/2
		if scount<2: continue
		var start_sample := clampi(roundi(t_sec*AUDIO_RATE),0,total_samples-1)
		var step := (float(stream.mix_rate)/float(AUDIO_RATE))*maxf(0.25,pitch)
		var gain := db_to_linear(db)
		var cursor := 0.0
		var out_i := start_sample
		while out_i<total_samples:
			var idx := int(cursor)
			if idx>=scount-1: break
			var frac := cursor-float(idx)
			var s0 := float(sbytes.decode_s16(idx*2))/32768.
			var s1 := float(sbytes.decode_s16((idx+1)*2))/32768.
			mix[out_i] += lerpf(s0,s1,frac)*gain
			cursor += step
			out_i += 1
	var fade_in := mini(total_samples,int(0.015*AUDIO_RATE))
	var fade_out := mini(total_samples,int(0.030*AUDIO_RATE))
	var pcm := PackedByteArray()
	pcm.resize(total_samples*2)
	for i in total_samples:
		var env := 1.0
		if fade_in>0 and i<fade_in: env = float(i)/float(fade_in)
		if fade_out>0 and total_samples-1-i<fade_out:
			env = minf(env,float(total_samples-1-i)/float(fade_out))
		var sample := clampf(mix[i]*env,-0.98,0.98)
		pcm.encode_s16(i*2,roundi(sample*32767.))
	return pcm

static func build_wav(pcm: PackedByteArray) -> PackedByteArray:
	var header := StreamPeerBuffer.new()
	header.big_endian = false
	header.put_data("RIFF".to_ascii_buffer())
	header.put_u32(36+pcm.size())
	header.put_data("WAVEfmt ".to_ascii_buffer())
	header.put_u32(16)
	header.put_u16(1) # PCM
	header.put_u16(1) # Mono
	header.put_u32(AUDIO_RATE)
	header.put_u32(AUDIO_RATE*2)
	header.put_u16(2)
	header.put_u16(16)
	header.put_data("data".to_ascii_buffer())
	header.put_u32(pcm.size())
	var out := header.data_array
	out.append_array(pcm)
	return out

static func _atom(tag: String,payload: PackedByteArray) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u32(8+payload.size())
	b.put_data(tag.to_ascii_buffer())
	b.put_data(payload)
	return b.data_array

static func _be_buf() -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	return b

static func _put_matrix(b: StreamPeerBuffer) -> void:
	for v in [0x00010000,0,0,0,0x00010000,0,0,0,0x40000000]:
		b.put_32(v)

static func write_quicktime_mov(path: String,jpegs: Array[PackedByteArray],width: int,height: int,pcm: PackedByteArray) -> bool:
	if jpegs.is_empty(): return false
	var frame_count := jpegs.size()
	var audio_samples := pcm.size()/2

	var ftyp_b := _be_buf()
	ftyp_b.put_data("qt  ".to_ascii_buffer())
	ftyp_b.put_u32(0x20050300)
	ftyp_b.put_data("qt  ".to_ascii_buffer())
	ftyp_b.put_u32(0)
	ftyp_b.put_u32(0)
	var ftyp := _atom("ftyp",ftyp_b.data_array)

	var mdat_size := 8+pcm.size()
	for jpg in jpegs: mdat_size += jpg.size()
	var video_offsets := PackedInt32Array()
	video_offsets.resize(frame_count)
	var cursor := ftyp.size()+8
	for i in frame_count:
		video_offsets[i] = cursor
		cursor += jpegs[i].size()
	var audio_offset := cursor

	var movie_ts := 600
	var movie_dur := maxi(1,roundi(float(frame_count)*float(movie_ts)/float(FPS)))

	var mvhd := _be_buf()
	mvhd.put_u32(0)
	mvhd.put_u32(0)
	mvhd.put_u32(0)
	mvhd.put_u32(movie_ts)
	mvhd.put_u32(movie_dur)
	mvhd.put_u32(0x00010000)
	mvhd.put_u16(0x0100)
	for z in 5: mvhd.put_u16(0)
	_put_matrix(mvhd)
	for z in 6: mvhd.put_u32(0)
	mvhd.put_u32(3)

	var v_trak := _video_trak(width,height,frame_count,movie_dur,jpegs,video_offsets)
	var a_trak := _audio_trak(audio_samples,movie_dur,audio_offset)
	var moov_payload := _atom("mvhd",mvhd.data_array)
	moov_payload.append_array(v_trak)
	if audio_samples>0: moov_payload.append_array(a_trak)
	var moov := _atom("moov",moov_payload)

	var f := FileAccess.open(path,FileAccess.WRITE)
	if not f: return false
	f.store_buffer(ftyp)
	var mdat_hdr := _be_buf()
	mdat_hdr.put_u32(mdat_size)
	mdat_hdr.put_data("mdat".to_ascii_buffer())
	f.store_buffer(mdat_hdr.data_array)
	for jpg in jpegs: f.store_buffer(jpg)
	f.store_buffer(pcm)
	f.store_buffer(moov)
	f.close()
	return FileAccess.file_exists(path)

static func _dinf_atom() -> PackedByteArray:
	var url := _be_buf()
	url.put_u32(1)
	var dref := _be_buf()
	dref.put_u32(0)
	dref.put_u32(1)
	dref.put_data(_atom("url ",url.data_array))
	return _atom("dinf",_atom("dref",dref.data_array))

static func _hdlr_atom(sub: String,title: String) -> PackedByteArray:
	var h := _be_buf()
	h.put_u32(0)
	h.put_data("mhlr".to_ascii_buffer())
	h.put_data(sub.to_ascii_buffer())
	for z in 3: h.put_u32(0)
	var t := title.to_ascii_buffer()
	h.put_u8(t.size())
	h.put_data(t)
	return _atom("hdlr",h.data_array)

static func _video_trak(w: int,h: int,count: int,movie_dur: int,jpegs: Array[PackedByteArray],offsets: PackedInt32Array) -> PackedByteArray:
	var tkhd := _be_buf()
	tkhd.put_u32(0x00000007)
	tkhd.put_u32(0)
	tkhd.put_u32(0)
	tkhd.put_u32(1)
	tkhd.put_u32(0)
	tkhd.put_u32(movie_dur)
	tkhd.put_u32(0)
	tkhd.put_u32(0)
	tkhd.put_u16(0)
	tkhd.put_u16(0)
	tkhd.put_u16(0)
	tkhd.put_u16(0)
	_put_matrix(tkhd)
	tkhd.put_u32(w<<16)
	tkhd.put_u32(h<<16)

	var mdhd := _be_buf()
	mdhd.put_u32(0)
	mdhd.put_u32(0)
	mdhd.put_u32(0)
	mdhd.put_u32(FPS)
	mdhd.put_u32(count)
	mdhd.put_u16(0)
	mdhd.put_u16(0)

	var entry := _be_buf()
	for z in 6: entry.put_u8(0)
	entry.put_u16(1)
	entry.put_u16(0)
	entry.put_u16(0)
	entry.put_data("godt".to_ascii_buffer())
	entry.put_u32(0)
	entry.put_u32(512)
	entry.put_u16(w)
	entry.put_u16(h)
	entry.put_u32(0x00480000)
	entry.put_u32(0x00480000)
	entry.put_u32(0)
	entry.put_u16(1)
	var cname := "Photo - JPEG".to_ascii_buffer()
	entry.put_u8(cname.size())
	entry.put_data(cname)
	for z in 31-cname.size(): entry.put_u8(0)
	entry.put_u16(24)
	entry.put_16(-1)
	var stsd := _be_buf()
	stsd.put_u32(0)
	stsd.put_u32(1)
	stsd.put_data(_atom("jpeg",entry.data_array))

	var stts := _be_buf()
	stts.put_u32(0)
	stts.put_u32(1)
	stts.put_u32(count)
	stts.put_u32(1)

	var stsc := _be_buf()
	stsc.put_u32(0)
	stsc.put_u32(1)
	stsc.put_u32(1)
	stsc.put_u32(1)
	stsc.put_u32(1)

	var stsz := _be_buf()
	stsz.put_u32(0)
	stsz.put_u32(0)
	stsz.put_u32(count)
	for jpg in jpegs: stsz.put_u32(jpg.size())

	var stco := _be_buf()
	stco.put_u32(0)
	stco.put_u32(count)
	for off in offsets: stco.put_u32(off)

	var stbl := _atom("stsd",stsd.data_array)
	stbl.append_array(_atom("stts",stts.data_array))
	stbl.append_array(_atom("stsc",stsc.data_array))
	stbl.append_array(_atom("stsz",stsz.data_array))
	stbl.append_array(_atom("stco",stco.data_array))

	var vmhd := _be_buf()
	vmhd.put_u32(1)
	vmhd.put_u16(0)
	for z in 3: vmhd.put_u16(0)
	var minf := _atom("vmhd",vmhd.data_array)
	minf.append_array(_dinf_atom())
	minf.append_array(_atom("stbl",stbl))

	var mdia := _atom("mdhd",mdhd.data_array)
	mdia.append_array(_hdlr_atom("vide","VideoHandler"))
	mdia.append_array(_atom("minf",minf))

	var trak := _atom("tkhd",tkhd.data_array)
	trak.append_array(_atom("mdia",mdia))
	return _atom("trak",trak)

static func _audio_trak(samples: int,movie_dur: int,offset: int) -> PackedByteArray:
	var tkhd := _be_buf()
	tkhd.put_u32(0x00000007)
	tkhd.put_u32(0)
	tkhd.put_u32(0)
	tkhd.put_u32(2)
	tkhd.put_u32(0)
	tkhd.put_u32(movie_dur)
	tkhd.put_u32(0)
	tkhd.put_u32(0)
	tkhd.put_u16(0)
	tkhd.put_u16(0)
	tkhd.put_u16(0x0100)
	tkhd.put_u16(0)
	_put_matrix(tkhd)
	tkhd.put_u32(0)
	tkhd.put_u32(0)

	var mdhd := _be_buf()
	mdhd.put_u32(0)
	mdhd.put_u32(0)
	mdhd.put_u32(0)
	mdhd.put_u32(AUDIO_RATE)
	mdhd.put_u32(samples)
	mdhd.put_u16(0)
	mdhd.put_u16(0)

	var entry := _be_buf()
	for z in 6: entry.put_u8(0)
	entry.put_u16(1)
	entry.put_u16(0)
	entry.put_u16(0)
	entry.put_u32(0)
	entry.put_u16(1) # mono
	entry.put_u16(16) # 16-bit
	entry.put_u16(0)
	entry.put_u16(0)
	entry.put_u32(AUDIO_RATE<<16)
	var stsd := _be_buf()
	stsd.put_u32(0)
	stsd.put_u32(1)
	stsd.put_data(_atom("sowt",entry.data_array))

	var stts := _be_buf()
	stts.put_u32(0)
	stts.put_u32(1)
	stts.put_u32(samples)
	stts.put_u32(1)

	var stsc := _be_buf()
	stsc.put_u32(0)
	stsc.put_u32(1)
	stsc.put_u32(1)
	stsc.put_u32(samples)
	stsc.put_u32(1)

	var stsz := _be_buf()
	stsz.put_u32(0)
	stsz.put_u32(2)
	stsz.put_u32(samples)

	var stco := _be_buf()
	stco.put_u32(0)
	stco.put_u32(1)
	stco.put_u32(offset)

	var stbl := _atom("stsd",stsd.data_array)
	stbl.append_array(_atom("stts",stts.data_array))
	stbl.append_array(_atom("stsc",stsc.data_array))
	stbl.append_array(_atom("stsz",stsz.data_array))
	stbl.append_array(_atom("stco",stco.data_array))

	var smhd := _be_buf()
	smhd.put_u32(0)
	smhd.put_u16(0)
	smhd.put_u16(0)
	var minf := _atom("smhd",smhd.data_array)
	minf.append_array(_dinf_atom())
	minf.append_array(_atom("stbl",stbl))

	var mdia := _atom("mdhd",mdhd.data_array)
	mdia.append_array(_hdlr_atom("soun","SoundHandler"))
	mdia.append_array(_atom("minf",minf))

	var trak := _atom("tkhd",tkhd.data_array)
	trak.append_array(_atom("mdia",mdia))
	return _atom("trak",trak)

func _start_web_export_capture(stem: String,out_w: int,out_h: int) -> bool:
	if not OS.has_feature("web"): return false
	var js := """
	(function() {
		if (typeof MediaRecorder === 'undefined') return false;
		const out = document.createElement('canvas');
		out.width = %d; out.height = %d;
		const ctx = out.getContext('2d');
		const types = ['video/mp4;codecs=avc1', 'video/mp4', 'video/webm;codecs=vp9', 'video/webm'];
		let mime = '';
		for (const t of types) { if (MediaRecorder.isTypeSupported(t)) { mime = t; break; } }
		const stream = out.captureStream(60);
		const rec = mime ? new MediaRecorder(stream, {mimeType: mime, videoBitsPerSecond: 4500000}) : new MediaRecorder(stream);
		const chunks = [];
		rec.ondataavailable = e => { if (e.data && e.data.size > 0) chunks.push(e.data); };
		rec.onstop = () => {
			const ext = (rec.mimeType || '').includes('mp4') ? '.mp4' : '.webm';
			const blob = new Blob(chunks, {type: rec.mimeType || 'video/webm'});
			const url = URL.createObjectURL(blob);
			const a = document.createElement('a');
			a.href = url; a.download = '%s' + ext;
			document.body.appendChild(a); a.click(); a.remove();
			setTimeout(() => URL.revokeObjectURL(url), 15000);
		};
		rec.start();
		window.__dtRec = {
			pushRgba: (b64, w, h) => {
				const bin = atob(b64);
				const arr = new Uint8ClampedArray(bin.length);
				for (let i = 0; i < bin.length; i++) arr[i] = bin.charCodeAt(i);
				ctx.putImageData(new ImageData(arr, w, h), 0, 0);
			},
			stop: () => { if (rec.state !== 'inactive') rec.stop(); window.__dtRec = null; }
		};
		return true;
	})();
	""" % [out_w,out_h,stem]
	return JavaScriptBridge.eval(js,true)==true

class EncodeJob:
	var mtx := Mutex.new()
	var sem := Semaphore.new()
	var queue: Array = []
	var tmp_dir := ""
	var out_dir := ""
	var stem := ""
	var out_w := 720
	var out_h := 1280
	var force_mov := false
	var helper_path := ""
	var events: Array = []
	var frame_count := 0
	var bank := {}
	var result_path := ""
	var finished := false

func _encode_worker(job: EncodeJob) -> void:
	var use_raw_mac := not job.force_mov and OS.get_name()=="macOS" and not job.helper_path.is_empty()
	var raw_path := job.tmp_dir.path_join("frames.rgba")
	var raw_file: FileAccess = FileAccess.open(raw_path,FileAccess.WRITE) if use_raw_mac else null
	var raw_images: Array[Image] = []
	var jpegs: Array[PackedByteArray] = []
	var last_size := Vector2i(job.out_w,job.out_h)
	while true:
		job.sem.wait()
		job.mtx.lock()
		var item = job.queue.pop_front()
		job.mtx.unlock()
		if item==null:
			break
		var idx: int = item[0]
		var img: Image = item[1]
		last_size = img.get_size()
		if raw_file:
			if img.get_format()!=Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			raw_file.store_buffer(img.get_data())
			raw_images.append(img)
		else:
			var jpg := img.save_jpg_to_buffer(0.93)
			jpegs.append(jpg)
			var f := FileAccess.open(job.tmp_dir.path_join("f_%04d.jpg"%idx),FileAccess.WRITE)
			if f:
				f.store_buffer(jpg)
				f.close()
	if raw_file:
		raw_file.close()

	var pcm := mix_pcm_s16(job.events,job.frame_count,job.bank)
	var wav_path := job.tmp_dir.path_join("audio.wav")
	var wf := FileAccess.open(wav_path,FileAccess.WRITE)
	if wf:
		wf.store_buffer(build_wav(pcm))
		wf.close()

	var mp4_path := job.out_dir.path_join(job.stem+".mp4")
	var encoded_mp4 := false
	if use_raw_mac:
		var out_logs := []
		var code := OS.execute(job.helper_path,[job.tmp_dir,str(job.frame_count),str(FPS),str(last_size.x),str(last_size.y),wav_path,mp4_path],out_logs,true)
		encoded_mp4 = code==0 and FileAccess.file_exists(mp4_path) and FileAccess.get_file_as_bytes(mp4_path).size()>1024
	elif not job.force_mov and OS.get_name()=="Windows":
		var out_logs := []
		var scale_arg := "scale=%d:%d:flags=lanczos,format=yuv420p"%[job.out_w,job.out_h]
		var code := OS.execute("ffmpeg",["-y","-loglevel","error","-framerate",str(FPS),"-i",job.tmp_dir.path_join("f_%04d.jpg"),"-i",wav_path,"-vf",scale_arg,"-c:v","libx264","-preset","fast","-crf","18","-c:a","aac","-shortest","-movflags","+faststart",mp4_path],out_logs,true)
		encoded_mp4 = code==0 and FileAccess.file_exists(mp4_path) and FileAccess.get_file_as_bytes(mp4_path).size()>1024

	var out_path := ""
	if encoded_mp4:
		out_path = mp4_path
	else:
		if jpegs.is_empty() and not raw_images.is_empty():
			for rimg in raw_images:
				jpegs.append(rimg.save_jpg_to_buffer(0.90))
		var mov_path := job.out_dir.path_join(job.stem+".mov")
		if write_quicktime_mov(mov_path,jpegs,last_size.x,last_size.y,pcm):
			out_path = mov_path

	_cleanup_dir(job.tmp_dir)
	job.mtx.lock()
	job.result_path = out_path
	job.finished = true
	job.mtx.unlock()

func render_cache_key(clip,export_format: int,force_mov := false) -> String:
	return "%d_%d_%d_%d"%[clip.get_instance_id(),export_format,int(clip.pov_side),int(force_mov)]

func get_cached_clip(clip,export_format: int,force_mov := false) -> String:
	if not clip: return ""
	if render_cache_key(clip,export_format,force_mov)==_cached_key and not _cached_path.is_empty() and FileAccess.file_exists(_cached_path):
		return _cached_path
	return ""

func _resolve_phone_cache_dir() -> String:
	if not custom_output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(custom_output_dir)
		return custom_output_dir
	var cache_dir := ProjectSettings.globalize_path("user://phone_share_cache")
	DirAccess.make_dir_recursive_absolute(cache_dir)
	var existing := DirAccess.get_files_at(cache_dir)
	if existing.size()>6:
		existing.sort()
		for i in range(existing.size()-6):
			DirAccess.remove_absolute(cache_dir.path_join(existing[i]))
	return cache_dir

func export_and_share(app,target: int,force_mov := false) -> String:
	if exporting or not app or not app.review: return ""
	exporting = true
	progress = 0.02
	var clip = app.review
	var saved_format: int = clip.format
	var saved_loop: bool = clip.loop_playback
	var saved_paused: bool = clip.paused
	# TikTok & Instagram auto-promote 16:9 to 9:16 Cut; Phone QR, YouTube & Save Video export the active Studio format.
	var export_format: int = clip.format
	if target in [Target.TIKTOK,Target.INSTAGRAM] and export_format==TouchReplay.Format.WIDE:
		export_format = TouchReplay.Format.VERTICAL_CUT
	var is_vertical := export_format!=TouchReplay.Format.WIDE
	var out_w := 720 if is_vertical else 1280
	var out_h := 1280 if is_vertical else 720
	var paste_hint := "⌘V" if OS.get_name()=="macOS" else "Ctrl+V"
	var dest_dir := _resolve_phone_cache_dir() if target==Target.PHONE_QR else _resolve_output_dir()
	var sync_phone: bool = app.phone_share!=null and bool(app.phone_share.is_session_open()) and (target==Target.PHONE_QR or export_format==saved_format)

	# Reuse already-rendered file instantaneously if the exact same clip, format & POV was already encoded.
	var cache_key := render_cache_key(clip,export_format,force_mov)
	var out_path := get_cached_clip(clip,export_format,force_mov)
	if not out_path.is_empty():
		if target!=Target.PHONE_QR and out_path.get_base_dir()!=dest_dir:
			var promoted := dest_dir.path_join(out_path.get_file())
			if DirAccess.copy_absolute(out_path,promoted)==OK:
				out_path = promoted
				_cached_path = promoted
	else:
		status_text = "Sending to phone…" if target==Target.PHONE_QR else "Rendering video…"
		app.review_ui.export_progress = progress
		app.review_ui.export_status = status_text
		if sync_phone:
			app.phone_share.set_generating_progress(2)
		clip.loop_playback = false
		clip.paused = false
		clip.restart_playback(export_format)
		app._sync_review_visibility()
		app.review_ui.begin_offscreen_export(app.get_world_3d(),app.get_viewport().msaa_3d,Vector2i(out_w,out_h),target)

		var stamp := Time.get_datetime_string_from_system().replace(":","").replace("-","").replace("T","-")
		var ratio_tag := "9x16" if is_vertical else "16x9"
		var stem := "Double-Touch-%s-%s-%02d"%[ratio_tag,stamp,maxi(1,clip.touch_number)]
		var use_web := OS.has_feature("web") and _start_web_export_capture(stem,out_w,out_h)

		var job := EncodeJob.new()
		var worker: Thread = null
		if not use_web:
			job.tmp_dir = ProjectSettings.globalize_path("user://export_tmp_%d"%Time.get_ticks_usec())
			DirAccess.make_dir_recursive_absolute(job.tmp_dir)
			job.out_dir = dest_dir
			job.stem = stem
			job.out_w = out_w
			job.out_h = out_h
			job.force_mov = force_mov
			job.helper_path = _mac_encoder_path() if OS.get_name()=="macOS" else ""
			job.bank = _audio_bank(app)
			if not app.headless:
				worker = Thread.new()
				worker.start(_encode_worker.bind(job))

		var events: Array = []
		var prev_landed := [false,false]
		var prev_stage := -1
		var tree: SceneTree = app.get_tree()
		var frame_idx := 0
		var saved_vsync := DisplayServer.VSYNC_ENABLED
		var restore_vsync := false
		if not app.headless and not OS.has_feature("web"):
			saved_vsync = DisplayServer.window_get_vsync_mode()
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			restore_vsync = true

		# Warm up one frame so the offscreen SubViewport renders frame 0 before capture starts.
		app._process(1./float(FPS))
		if not app.headless:
			await tree.process_frame

		while frame_idx<MAX_EXPORT_FRAMES:
			var t_sec := float(frame_idx)/float(FPS)
			if frame_idx>0:
				for sub in 4:
					var sub_t := t_sec+float(sub)*World.DT
					var impact = clip.advance(World.DT)
					if impact:
						events.append([sub_t,impact.key,impact.db,impact.pitch])
					if clip.cut_stage!=prev_stage:
						prev_stage = clip.cut_stage
						prev_landed = [clip.landed(0),clip.landed(1)]
					for side in 2:
						var now_landed: bool = clip.landed(side)
						if now_landed and not prev_landed[side]:
							events.append([sub_t,"tip",-7.0,1.0])
							events.append([sub_t,"box",-9.0,1.0])
						prev_landed[side] = now_landed
					if clip.tick>=clip.last_tick and clip.hold>=clip.HOLD_SECONDS and (clip.format!=TouchReplay.Format.VERTICAL_CUT or clip.cut_stage==1):
						break
			else:
				prev_stage = clip.cut_stage
				prev_landed = [clip.landed(0),clip.landed(1)]

			app._process(1./float(FPS))
			progress = clampf(clip.progress*0.88,0.03,0.88)
			var pct_now := roundi(progress*100.)
			app.review_ui.export_progress = progress
			app.review_ui.export_status = ("Sending to phone… %d%%" if target==Target.PHONE_QR else "Rendering video… %d%%")%pct_now
			if sync_phone:
				app.phone_share.set_generating_progress(pct_now)

			if not app.headless:
				await tree.process_frame
				var img: Image = app.review_ui.export_vp.get_texture().get_image()
				if use_web:
					img.convert(Image.FORMAT_RGBA8)
					var b64 := Marshalls.raw_to_base64(img.get_data())
					JavaScriptBridge.eval("if(window.__dtRec)window.__dtRec.pushRgba('%s',%d,%d);"%[b64,out_w,out_h],true)
				else:
					while true:
						job.mtx.lock()
						var q_len := job.queue.size()
						job.mtx.unlock()
						if q_len<24: break
						await tree.process_frame
					job.mtx.lock()
					job.queue.append([frame_idx,img])
					job.mtx.unlock()
					job.sem.post()
			else:
				var synth_w := 360 if is_vertical else 640
				var synth_h := 640 if is_vertical else 360
				var synth_img := Image.create(synth_w,synth_h,false,Image.FORMAT_RGB8)
				synth_img.fill(Color("081628") if clip.cut_stage==0 else Color("0d2238"))
				job.mtx.lock()
				job.queue.append([frame_idx,synth_img])
				job.mtx.unlock()
				job.sem.post()

			frame_idx += 1
			if clip.tick>=clip.last_tick and clip.hold>=clip.HOLD_SECONDS and (clip.format!=TouchReplay.Format.VERTICAL_CUT or clip.cut_stage==1):
				break

		if restore_vsync:
			DisplayServer.window_set_vsync_mode(saved_vsync)

		app.review_ui.end_offscreen_export()
		clip.loop_playback = saved_loop
		clip.restart_playback(saved_format)
		clip.cursor = clip.last_tick
		if saved_format==TouchReplay.Format.VERTICAL_CUT:
			clip.cut_stage = 1
		clip.paused = saved_paused
		clip.pose()
		app._sync_review_visibility()
		app._process(1./float(FPS))

		if use_web:
			JavaScriptBridge.eval("if(window.__dtRec)window.__dtRec.stop();",true)
			out_path = stem+".mp4"
		elif app.headless:
			job.frame_count = frame_idx
			job.events = events
			job.queue.append(null)
			job.sem.post()
			_encode_worker(job)
			out_path = job.result_path
		elif worker:
			progress = 0.94
			app.review_ui.export_progress = progress
			app.review_ui.export_status = "Encoding MP4 for phone…" if target==Target.PHONE_QR else "Encoding MP4 + audio…"
			if sync_phone:
				app.phone_share.set_generating_progress(94)
			app.review_ui.queue_redraw()
			job.mtx.lock()
			job.frame_count = frame_idx
			job.events = events
			job.queue.append(null)
			job.mtx.unlock()
			job.sem.post()
			while true:
				job.mtx.lock()
				var is_done := job.finished
				job.mtx.unlock()
				if is_done: break
				await tree.process_frame
			worker.wait_to_finish()
			out_path = job.result_path

		if not out_path.is_empty() and not use_web:
			_cached_key = cache_key
			_cached_path = out_path

	last_export_path = out_path
	progress = 1.0
	if out_path.is_empty():
		status_text = "Could not save video. Check disk space and retry."
		if sync_phone:
			app.phone_share.set_generation_failed(status_text)
	elif target==Target.PHONE_QR:
		last_copied_caption = build_share_caption(clip,app.seat,target,is_vertical)
		if app.phone_share and app.phone_share.set_ready_clip(out_path,last_copied_caption):
			last_qr_url = app.phone_share.current_url()
			status_text = "Sent to phone!\nTap Save Video on your phone"
		else:
			status_text = "Could not share video to phone."
	else:
		if sync_phone and not OS.has_feature("web"):
			app.phone_share.set_ready_clip(out_path,build_share_caption(clip,app.seat,Target.PHONE_QR,is_vertical))
		if target in [Target.TIKTOK,Target.INSTAGRAM,Target.YOUTUBE]:
			last_copied_caption = build_share_caption(clip,app.seat,target,is_vertical)
			if not app.suppress_external_open and not app.headless:
				DisplayServer.clipboard_set(last_copied_caption)
		if not OS.has_feature("web") and not app.suppress_external_open and not app.headless:
			OS.shell_show_in_file_manager(out_path)
		if target==Target.TIKTOK:
			app.open_external(TIKTOK_UPLOAD_URL)
			status_text = "Ready in Finder + caption copied!\nDrag clip into TikTok Studio & press "+paste_hint
		elif target==Target.INSTAGRAM:
			app.open_external(INSTAGRAM_URL)
			status_text = "Ready in Finder + caption copied!\nClick [ + Create ] on Instagram's left bar, drag clip & press "+paste_hint
		elif target==Target.YOUTUBE:
			app.open_external(YOUTUBE_UPLOAD_URL)
			status_text = "Ready in Finder + caption copied!\nDrag clip into YouTube Upload & press "+paste_hint
		else:
			status_text = "Saved "+out_path.get_file()+" to "+out_path.get_base_dir().get_file()
	app.review_ui.export_status = status_text
	app.review_ui.set_export_busy(false)
	app.review_ui.queue_redraw()
	exporting = false
	return out_path

static func _cleanup_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path): return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
