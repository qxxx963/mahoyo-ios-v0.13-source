"""Optional offline static probe. Reads a user's PC engine; never executes it."""
import struct
import sys
from pathlib import Path

def check(path):
    data = Path(path).read_bytes()
    def unpack(fmt, off):
        return struct.unpack_from(fmt, data, off)
    assert data[:2] == b'MZ'
    pe, = unpack('<I', 60)
    assert data[pe:pe+4] == b'PE\0\0'
    count, = unpack('<H', pe+6)
    size, = unpack('<H', pe+20)
    assert unpack('<H', pe+24) == (0x20b,)
    base, = unpack('<Q', pe+48)
    sections = [unpack('<IIII', pe+24+size+40*i+8) for i in range(count)]
    def offset(rva, size):
        if rva >= base:
            rva -= base
        for _, va, length, raw in sections:
            if va <= rva and rva+size <= va+length and raw+rva-va+size <= len(data):
                return raw+rva-va
        raise ValueError('Unmapped RVA: '+hex(rva))
    def read(rva, fmt):
        return unpack(fmt, offset(rva, struct.calcsize(fmt)))
    def string(rva):
        out = bytearray()
        for i in range(128):
            p = offset(rva+2*i, 2)
            pair = data[p:p+2]
            if pair == b'\0\0':
                return out.decode('utf-16le')
            out.extend(pair)
        raise ValueError('Unterminated string')
    for lang, addr in [('ja',0x2dfb38),('zt',0x2dfc88),('zc',0x2e0008),('en',0x2dfa58)]:
        assert [string(a) for a in read(addr,'<3Q')] == ['menu_window.cbg',f'menu_btn_{lang}.cbg',f'midasi_system_{lang}.cbg']
        print('PC menu resource table:',lang,'OK')
    assert read(0x57e4d0,'<14i') == (0,0,0,110,0,220,0,440,0,550,0,828,0,660)
    assert [string(a) for a in read(0x20e140,'<7Q')] == [f'SYSMES_MENU_{i:03d}' for i in (0,1,2,7,5,8,6)]
    print('PC menu seven source rows / message IDs: OK')
    # Check actual RIP-relative operands of this unpacked executable, not
    # addresses from a different build or a coincidental float search.
    def instruction(rva, expected):
        pattern=bytes.fromhex(expected)
        assert data[offset(rva,len(pattern)):offset(rva,len(pattern))+len(pattern)]==pattern, hex(rva)
    def referenced_float(rva, prefix, target, value):
        op=bytes.fromhex(prefix);instruction(rva,prefix)
        n=len(op)+4
        displacement,=read(rva+len(op),'<i')
        assert rva+n+displacement==target,hex(rva)
        assert read(target,'<f')==(float(value),),hex(target)
    for args in [(0xcf80f,'f3440f1015',0x285734,1220),
                 (0xcf8fc,'f3440f101d',0x2853b0,32),
                 (0xcf909,'f30f100d',0x285744,1360),
                 (0xcfd9f,'f3440f100d',0x2856d8,884),
                 (0xd0986,'f30f103d',0x28575c,1496),
                 (0xd0ca0,'f30f1005',0x285758,1460),
                 (0xd0cb5,'f30f101d',0x285744,1360),
                 (0xd0d28,'f30f1005',0x285754,1453),
                 (0xd0d3d,'f30f101d',0x285740,1353)]:
        referenced_float(*args)
    print('9 RIP-relative anchor/track operand checks: OK')
    for addr,expected in [(0xd0a5e,'0590000000'),(0xd0abf,'b86e000000'),
        (0xd09cb,'c744242837000000'),(0xd09d3,'c7442420d7000000'),
        (0xd0b30,'c744242837000000'),(0xd0b38,'c7442420d7000000'),
        (0xd0b40,'41b994000000'),(0xd0c58,'c74424282c010000'),
        (0xd0c89,'c744244003000000'),(0xd0c91,'c74424382c010000'),
        (0xd0e31,'418d7c2464'),(0xd0e70,'c744243002000000'),
        (0xd0e78,'c74424287d000000'),(0xd0f95,'c74424387d000000'),
        (0xd0f9d,'f30f11442430'),(0xd0fa3,'f30f117c2428'),
        (0xd0fa9,'f30f11442420'),(0xd0faf,'0f28df'),
        (0xd1010,'4183c76e'),(0xd1014,'83c70f'),
        (0xd115d,'c74424382c010000'),(0xd1165,'f3440f114c2430'),
        (0xd116c,'f30f117c2428'),(0xd1172,'f3440f114c2420'),(0xd1179,'0f28df')]:
        instruction(addr,expected)
    print('25 instruction checks: row spacing/origin, Back height, timing, stationary button tracks: OK')
    print('Scope: menu only; native conditional rows, title track direction, dimming and exit are not certified by these checks.')


if __name__ == '__main__':
    if len(sys.argv)!=2:
        raise SystemExit('usage: check_pc_menu.py /path/to/WoH.steam.exe')
    check(sys.argv[1])
