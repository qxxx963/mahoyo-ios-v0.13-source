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
    for addr, value in [(0x28578c,1496),(0x285708,884),(0x285764,1220),(0x285774,1360),(0x2853e0,32)]:
        assert read(addr,'<f') == (float(value),)
    assert [string(a) for a in read(0x2f4f80,'<2Q')] == ['bg_backlog.cbg','conf_frame.cbg']
    print('PC menu seven source rows / message IDs, five anchor constants and settings background/frame: OK')
    for addr in (0x2f4e80,0x2f4f80,0x2f5080,0x2f5180):
        assert [string(a) for a in read(addr+0x98,'<3Q')] == ['conf_sbtn.cbg','conf_sbar.cbg','conf_sbar2.cbg']
    for addr,name in [(0x228790,'voice_icon.cbg'),(0x228738,'back_win.cbg'),(0x228778,'back_cv.cbg'),(0x2287b0,'scroll_bar.cbg'),(0x280a18,'save_win.cbg'),(0x280998,'save_page_win.cbg'),(0x226dd8,'cg_page_win.cbg'),(0x2813c8,'mu_bar.cbg')]:
        assert string(addr)==name
    print('PC settings rail/knob resource tables (4 locales), save/voice/extra resource strings: OK')
    # Check call-site immediate operands, not just a coincidental value search.
    for addr, expected in [(0xd0c5e,bytes.fromhex('c74424282c010000')),
        (0xd0c94,bytes.fromhex('c74424382c010000')),
        (0xd0d09,bytes.fromhex('c744244003000000')),
        (0xd0eb1,bytes.fromhex('418d7c2464')),
        (0xd0ef8,bytes.fromhex('c74424287d000000')),
        (0xd1094,bytes.fromhex('83c70f'))]:
        off=offset(addr,len(expected));assert data[off:off+len(expected)]==expected, hex(addr)
    for addr,value in [(0x285768,1296),(0x28578c,1496),(0x285774,1360),(0x285788,1460)]:
        assert read(addr,'<f')==(float(value),)
    print('PC menu entry call-site constants: 300ms, curve 3, 100ms/125ms/+15ms and two anchor differences verified')
    for addr, expected in [(0xd0ef0,'c744243002000000'),
        (0xd0f05,'41b900000100'),(0xd0a06,'f30f103d7e4d1b00'),
        (0xd101d,'f30f11442430'),(0xd1023,'f30f117c2428'),
        (0xd1029,'f30f11442420'),(0xd102f,'0f28df'),
        (0xd11e5,'f3440f114c2430'),(0xd11ec,'f30f117c2428'),
        (0xd11f2,'f3440f114c2420'),(0xd11f9,'0f28df')]:
        b=bytes.fromhex(expected);off=offset(addr,len(b));assert data[off:off+len(b)]==b,hex(addr)
    print('PC ordinary button and Back position tracks have equal X/Y endpoints; button fade curve 2 operand verified')


if __name__ == '__main__':
    if len(sys.argv)!=2:
        raise SystemExit('usage: check_pc_menu.py /path/to/WoH.steam.exe')
    check(sys.argv[1])
