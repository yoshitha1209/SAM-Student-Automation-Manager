"""Fast SAM icon generator — uses bytearray for speed."""
import struct, zlib, os, math

def write_png(filename, size, data):
    """data: bytearray of RGBA pixels, size*size*4 bytes"""
    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter none
        raw.extend(data[y*size*4:(y+1)*size*4])
    compressed = zlib.compress(bytes(raw), 1)
    def chunk(tag, body):
        c = tag + body
        return struct.pack('>I', len(body)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)
    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
    png += chunk(b'IDAT', compressed)
    png += chunk(b'IEND', b'')
    os.makedirs(os.path.dirname(filename), exist_ok=True)
    with open(filename, 'wb') as f:
        f.write(png)
    print(f'  {filename}')

def make_icon(size):
    data = bytearray([255, 255, 255, 255] * size * size)

    def sp(x, y, r, g, b, a=255):
        if 0 <= x < size and 0 <= y < size:
            i = (y * size + x) * 4
            fa = a / 255; ba = data[i+3] / 255
            oa = fa + ba * (1 - fa)
            if oa > 0:
                data[i]   = int((r*fa + data[i]  *ba*(1-fa))/oa)
                data[i+1] = int((g*fa + data[i+1]*ba*(1-fa))/oa)
                data[i+2] = int((b*fa + data[i+2]*ba*(1-fa))/oa)
                data[i+3] = int(oa * 255)

    def circle(cx, cy, rad, r, g, b):
        for dy in range(-int(rad)-2, int(rad)+2):
            for dx in range(-int(rad)-2, int(rad)+2):
                d = math.sqrt(dx*dx+dy*dy)
                if d <= rad: sp(int(cx+dx), int(cy+dy), r, g, b)
                elif d <= rad+1: sp(int(cx+dx), int(cy+dy), r, g, b, int((rad+1-d)*255))

    def rrect(x1, y1, x2, y2, rx, r, g, b):
        for py in range(max(0,int(y1)-1), min(size,int(y2)+2)):
            for px in range(max(0,int(x1)-1), min(size,int(x2)+2)):
                cx = max(x1+rx, min(x2-rx, px))
                cy = max(y1+rx, min(y2-rx, py))
                d = math.sqrt((px-cx)**2+(py-cy)**2)
                if d <= rx: sp(px, py, r, g, b)
                elif d <= rx+1: sp(px, py, r, g, b, int((rx+1-d)*255))

    def line(x1,y1,x2,y2,r,g,b,w=3.5):
        dx=x2-x1; dy=y2-y1; L=math.sqrt(dx*dx+dy*dy)
        if L==0: return
        for i in range(int(L*2)+1):
            t=i/(int(L*2))
            circle(x1+dx*t, y1+dy*t, w/2, r,g,b)

    s = size/100
    T=(0,168,150); N=(13,27,42); G=(92,184,92); W=(255,255,255)

    # Background rounded rect
    rrect(0,0,size-1,size-1, s*18, *W)
    # Antennas
    line(s*32,s*28, s*22,s*10, *T, s*3.5)
    line(s*68,s*28, s*78,s*10, *T, s*3.5)
    circle(s*21,s*8, s*5, *T)
    circle(s*79,s*8, s*5, *T)
    # Teal ring
    rrect(s*10,s*24, s*90,s*78, s*26, *T)
    # White gap
    rrect(s*13.5,s*27.5, s*86.5,s*74.5, s*23, *W)
    # Navy face
    rrect(s*17,s*31, s*83,s*71, s*20, *N)
    # Green cap
    for py in range(int(s*31), int(s*38)):
        t=(py-s*31)/(s*38-s*31) if s*38!=s*31 else 0
        for px in range(int(s*28+t*s*4), int(s*72-t*s*4)+1):
            sp(px, py, *G)
    # Eyes
    circle(s*37,s*50, s*7, *W)
    circle(s*63,s*50, s*7, *W)
    # Smile bezier
    for i in range(120):
        t=i/119
        bx=(1-t)**2*s*38+2*(1-t)*t*s*50+t**2*s*62
        by=(1-t)**2*s*61+2*(1-t)*t*s*69+t**2*s*61
        circle(bx, by, s*1.8, *W)

    return data

print('Generating icons...')
for sz, path in [
    (1024, 'assets/icon/app_icon.png'),
    (512,  'web/icons/Icon-512.png'),
    (512,  'web/icons/Icon-maskable-512.png'),
    (192,  'web/icons/Icon-192.png'),
    (192,  'web/icons/Icon-maskable-192.png'),
]:
    write_png(path, sz, make_icon(sz))
print('Done!')
