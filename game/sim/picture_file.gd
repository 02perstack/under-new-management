extends RefCounted
## A PNG or JPEG of somebody else: its kind and size are read from its first bytes, before anything is decoded, because a
## small file can unpack to gigabytes (#1953, #1948).

## The width and height a PNG or JPEG says it has, or (0, 0) when it is neither.
static func size_of(bytes: PackedByteArray) -> Vector2i:
	if is_png(bytes): return Vector2i(whole(bytes,16,4),whole(bytes,20,4)) if bytes.size()>=24 else Vector2i.ZERO
	if bytes.size()<4 or bytes[0]!=0xff or bytes[1]!=0xd8: return Vector2i.ZERO
	var at: int=2
	while at+9<=bytes.size() and bytes[at]==0xff:
		var mark: int=bytes[at+1]
		if mark==0xff: at+=1 # a fill byte
		elif mark>=0xc0 and mark<=0xcf and mark not in [0xc4,0xc8,0xcc]: return Vector2i(whole(bytes,at+7,2),whole(bytes,at+5,2))
		else: at+=2+maxi(2,whole(bytes,at+2,2))
	return Vector2i.ZERO

static func is_png(bytes: PackedByteArray) -> bool: return bytes.slice(0,8)==PackedByteArray([0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a])

static func whole(bytes: PackedByteArray, at: int, count: int) -> int:
	var value: int=0
	for index in count: value=value*256+bytes[at+index]
	return value

## The picture as {"image"}, or why not as {"error"}: "kind" or "size".
static func read(bytes: PackedByteArray, longest_side: int) -> Dictionary:
	var size: Vector2i=size_of(bytes)
	if size.x<=0 or size.y<=0: return {"error":"kind"}
	if size.x>longest_side or size.y>longest_side: return {"error":"size"}
	var image=Image.new()
	var result: int=image.load_png_from_buffer(bytes) if is_png(bytes) else image.load_jpg_from_buffer(bytes)
	return {"image":image} if result==OK and not image.is_empty() and image.get_size()==size else {"error":"kind"}
