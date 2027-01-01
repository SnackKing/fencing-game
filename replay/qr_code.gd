extends RefCounted
## Pure-GDScript offline ISO/IEC 18004 QR Code encoder (Byte mode, ECC Level L, Versions 1–6).
## Zero external dependencies or internet calls required.

# [version, size, total_data_codewords, ec_codewords_per_block, num_blocks, align_center]
const VERSIONS := [
	[1,21,19,7,1,0],
	[2,25,34,10,1,18],
	[3,29,55,15,1,22],
	[4,33,80,20,1,26],
	[5,37,108,26,1,30],
	[6,41,136,18,2,34]
]

static func _gf_mul(a: int,b: int) -> int:
	var res := 0
	var x := a & 0xff
	var y := b & 0xff
	for _i in 8:
		if y & 1: res ^= x
		var hi := x & 0x80
		x = (x<<1) & 0xff
		if hi: x ^= 0x1d
		y >>= 1
	return res

static func _rs_generator(degree: int) -> PackedByteArray:
	var poly := PackedByteArray([1])
	var root := 1
	for _i in degree:
		var next := PackedByteArray()
		next.resize(poly.size()+1)
		for j in poly.size():
			next[j] = next[j] ^ poly[j]
			next[j+1] = next[j+1] ^ _gf_mul(poly[j],root)
		poly = next
		root = _gf_mul(root,2)
	return poly

static func _rs_remainder(data: PackedByteArray,degree: int) -> PackedByteArray:
	var gen := _rs_generator(degree)
	var rem := PackedByteArray()
	rem.resize(degree)
	for b in data:
		var factor := b ^ rem[0]
		for i in range(degree-1):
			rem[i] = rem[i+1] ^ _gf_mul(gen[i+1],factor)
		rem[degree-1] = _gf_mul(gen[degree],factor)
	return rem

static func _format_bits_ecc_l(mask: int) -> int:
	# ECC Level L indicator = 0b01.
	var data5 := (0b01<<3) | (mask & 7)
	var rem := data5<<10
	for bit in range(14,9,-1):
		if (rem>>bit) & 1:
			rem ^= (0x537<<(bit-10))
	return ((data5<<10) | rem) ^ 0x5412

static func _mask_bit(mask: int,x: int,y: int) -> bool:
	match mask:
		0: return (y+x)%2==0
		1: return y%2==0
		2: return x%3==0
		3: return (y+x)%3==0
		4: return ((y/2)+(x/3))%2==0
		5: return ((y*x)%2+(y*x)%3)==0
		6: return (((y*x)%2+(y*x)%3)%2)==0
		_: return (((y+x)%2+(y*x)%3)%2)==0

static func _penalty(grid: Array,size: int) -> int:
	var score := 0
	# Rule 1: runs of 5+ identical modules in rows and columns.
	for y in size:
		var run_val: int = grid[y][0]
		var run_len := 1
		for x in range(1,size):
			var v: int = grid[y][x]
			if v==run_val:
				run_len += 1
				if run_len==5: score += 3
				elif run_len>5: score += 1
			else:
				run_val = v
				run_len = 1
	for x in size:
		var run_val: int = grid[0][x]
		var run_len := 1
		for y in range(1,size):
			var v: int = grid[y][x]
			if v==run_val:
				run_len += 1
				if run_len==5: score += 3
				elif run_len>5: score += 1
			else:
				run_val = v
				run_len = 1
	# Rule 2: 2x2 blocks.
	for y in range(size-1):
		for x in range(size-1):
			var c: int = grid[y][x]
			if c==grid[y][x+1] and c==grid[y+1][x] and c==grid[y+1][x+1]:
				score += 3
	return score

static func encode_matrix(text: String) -> Array:
	var raw := text.to_utf8_buffer()
	var spec: Array = []
	for candidate in VERSIONS:
		if raw.size()<=int(candidate[2])-2:
			spec = candidate
			break
	if spec.is_empty():
		return []
	var size: int = spec[1]
	var data_cw: int = spec[2]
	var ec_cw: int = spec[3]
	var num_blocks: int = spec[4]
	var align_c: int = spec[5]

	# Build bit stream: 4-bit Byte mode (0100) + 8-bit length + UTF-8 bytes + terminator + pad bytes.
	var bits: Array[int] = [0,1,0,0]
	for i in range(7,-1,-1):
		bits.append((raw.size()>>i) & 1)
	for b in raw:
		for i in range(7,-1,-1):
			bits.append((b>>i) & 1)
	var cap_bits := data_cw*8
	for _i in mini(4,cap_bits-bits.size()):
		bits.append(0)
	while bits.size()%8!=0:
		bits.append(0)
	var data_bytes := PackedByteArray()
	for i in range(0,bits.size(),8):
		var val := 0
		for j in 8: val = (val<<1) | bits[i+j]
		data_bytes.append(val)
	var pad_idx := 0
	while data_bytes.size()<data_cw:
		data_bytes.append(0xEC if pad_idx%2==0 else 0x11)
		pad_idx += 1

	# Split into RS blocks (1 block for V1-5, 2 equal blocks for V6) and interleave.
	var block_len := data_cw/num_blocks
	var d_blocks: Array[PackedByteArray] = []
	var e_blocks: Array[PackedByteArray] = []
	for b_i in num_blocks:
		var slice := data_bytes.slice(b_i*block_len,(b_i+1)*block_len)
		d_blocks.append(slice)
		e_blocks.append(_rs_remainder(slice,ec_cw))
	var final_cw := PackedByteArray()
	for i in block_len:
		for b_i in num_blocks: final_cw.append(d_blocks[b_i][i])
	for i in ec_cw:
		for b_i in num_blocks: final_cw.append(e_blocks[b_i][i])

	var grid: Array = []
	var is_func: Array = []
	for y in size:
		var row := []
		var frow := []
		row.resize(size)
		row.fill(0)
		frow.resize(size)
		frow.fill(false)
		grid.append(row)
		is_func.append(frow)

	var set_func := func(x: int,y: int,dark: bool):
		if x<0 or y<0 or x>=size or y>=size: return
		grid[y][x] = 1 if dark else 0
		is_func[y][x] = true

	# Finder patterns + separators.
	for corner in [Vector2i(0,0),Vector2i(size-7,0),Vector2i(0,size-7)]:
		for dy in range(-1,8):
			for dx in range(-1,8):
				var xx: int = corner.x+dx
				var yy: int = corner.y+dy
				if xx<0 or yy<0 or xx>=size or yy>=size: continue
				var in_7 := dx>=0 and dx<7 and dy>=0 and dy<7
				var border := dx==0 or dx==6 or dy==0 or dy==6
				var core := dx>=2 and dx<=4 and dy>=2 and dy<=4
				set_func.call(xx,yy,in_7 and (border or core))

	# Alignment pattern (bottom-right for V2-6).
	if align_c>0:
		for dy in range(-2,3):
			for dx in range(-2,3):
				var dist := maxi(absi(dx),absi(dy))
				set_func.call(align_c+dx,align_c+dy,dist!=1)

	# Timing patterns.
	for i in range(8,size-8):
		if not is_func[6][i]: set_func.call(i,6,i%2==0)
		if not is_func[i][6]: set_func.call(6,i,i%2==0)

	# Fixed dark module and reserved format info slots.
	set_func.call(8,size-8,true)
	for i in 9:
		if not is_func[8][i]: set_func.call(i,8,false)
		if not is_func[i][8]: set_func.call(8,i,false)
	for i in 8:
		set_func.call(size-1-i,8,false)
		if i<7: set_func.call(8,size-1-i,false)

	# Place data + ECC bits in upward/downward 2-column zigzag.
	var stream_bits: Array[int] = []
	for b in final_cw:
		for i in range(7,-1,-1):
			stream_bits.append((b>>i) & 1)
	var bit_idx := 0
	var upward := true
	var col := size-1
	while col>0:
		if col==6: col -= 1
		for step in size:
			var y := (size-1-step) if upward else step
			for dx in [0,-1]:
				var x: int = col+dx
				if not is_func[y][x]:
					var bit_v := stream_bits[bit_idx] if bit_idx<stream_bits.size() else 0
					grid[y][x] = bit_v
					bit_idx += 1
		upward = not upward
		col -= 2

	# Evaluate all 8 masks and choose lowest penalty.
	var best_mask := 0
	var best_score := 0x7fffffff
	var best_grid: Array = []
	for mask in 8:
		var candidate: Array = []
		for y in size:
			var r: Array = grid[y].duplicate()
			for x in size:
				if not is_func[y][x] and _mask_bit(mask,x,y):
					r[x] = 1-int(r[x])
			candidate.append(r)
		_write_format_bits(candidate,size,_format_bits_ecc_l(mask))
		var p := _penalty(candidate,size)
		if p<best_score:
			best_score = p
			best_mask = mask
			best_grid = candidate
	return best_grid

static func _write_format_bits(g: Array,size: int,fmt: int) -> void:
	# Bit 14 is MSB, Bit 0 is LSB (ISO/IEC 18004 Figure 25).
	var tl_coords := [
		Vector2i(8,0),Vector2i(8,1),Vector2i(8,2),Vector2i(8,3),Vector2i(8,4),Vector2i(8,5),
		Vector2i(8,7),Vector2i(8,8),Vector2i(7,8),Vector2i(5,8),Vector2i(4,8),Vector2i(3,8),
		Vector2i(2,8),Vector2i(1,8),Vector2i(0,8)
	]
	var split_coords := [
		Vector2i(size-1,8),Vector2i(size-2,8),Vector2i(size-3,8),Vector2i(size-4,8),
		Vector2i(size-5,8),Vector2i(size-6,8),Vector2i(size-7,8),Vector2i(size-8,8),
		Vector2i(8,size-7),Vector2i(8,size-6),Vector2i(8,size-5),Vector2i(8,size-4),
		Vector2i(8,size-3),Vector2i(8,size-2),Vector2i(8,size-1)
	]
	for bit_i in 15:
		var v := (fmt>>bit_i) & 1
		var a: Vector2i = tl_coords[bit_i]
		var b: Vector2i = split_coords[bit_i]
		g[a.y][a.x] = v
		g[b.y][b.x] = v

static func generate_image(text: String,pixel_scale := 8,quiet_modules := 4) -> Image:
	var mat := encode_matrix(text)
	if mat.is_empty(): return null
	var msize := mat.size()
	var total := (msize+quiet_modules*2)*pixel_scale
	var img := Image.create(total,total,false,Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	for y in msize:
		var row: Array = mat[y]
		for x in msize:
			if int(row[x])==1:
				img.fill_rect(Rect2i((x+quiet_modules)*pixel_scale,(y+quiet_modules)*pixel_scale,pixel_scale,pixel_scale),Color.BLACK)
	return img

static func generate_texture(text: String,pixel_scale := 8,quiet_modules := 4) -> ImageTexture:
	var img := generate_image(text,pixel_scale,quiet_modules)
	return ImageTexture.create_from_image(img) if img else null
