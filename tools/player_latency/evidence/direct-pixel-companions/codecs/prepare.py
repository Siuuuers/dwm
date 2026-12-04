import struct,ctypes as ct,ctypes.util,sys
from pathlib import Path
root=Path(__file__).resolve().parent
lib=ct.CDLL(ctypes.util.find_library('zstd'))
lib.ZSTD_compressBound.argtypes=[ct.c_size_t];lib.ZSTD_compressBound.restype=ct.c_size_t
lib.ZSTD_compress.argtypes=[ct.c_void_p,ct.c_size_t,ct.c_void_p,ct.c_size_t,ct.c_int];lib.ZSTD_compress.restype=ct.c_size_t
lib.ZSTD_decompress.argtypes=[ct.c_void_p,ct.c_size_t,ct.c_void_p,ct.c_size_t]
lib.ZSTD_decompress.restype=ct.c_size_t
def serialized_body(path):
    data=path.read_bytes()
    magic,codec,block,size=struct.unpack_from('<4s3I',data)
    assert magic==b'RSCC' and codec==2
    lengths=struct.unpack_from(f'<{size//block+1}I',data,16)
    pos=16+4*len(lengths)
    body=bytearray()
    for i,n in enumerate(lengths):
        expected=min(block,size-i*block)
        buf=ct.create_string_buffer(block)
        assert lib.ZSTD_decompress(buf,block,data[pos:pos+n],n)==expected
        body+=buf.raw[:expected]
        pos+=n
    assert data[pos:]==b'RSCC' and body[-4:]==b'RSRC'
    return bytes(body)
for codec in ('stock','expanded','64k','256k','1m','4m','4m-level12'):
    out=root/codec;out.mkdir(exist_ok=True)
    (out/'project.godot').write_text('config_version=5\n[application]\nconfig/name="Companion load test"\n')
    for f in sorted((root.parent/'expanded').glob('*.res')):
        src=f.read_bytes()
        if codec=='stock':
            from subprocess import check_output
            data=check_output(['git','show','86604a57:assets/ui/gallery/fonts/'+f.name],cwd=sys.argv[1])
        elif codec=='expanded':data=src
        else:
            size={'64k':65536,'256k':262144,'1m':1048576,'4m':4194304,'4m-level12':4194304}[codec]
            body=serialized_body(root/'stock'/f.name);parts=[]
            for i in range(len(body)//size+1):
                raw=body[i*size:(i+1)*size];buf=ct.create_string_buffer(lib.ZSTD_compressBound(len(raw)))
                n=lib.ZSTD_compress(buf,len(buf),raw,len(raw),12 if codec.endswith('level12') else 3);assert n<=len(buf)
                parts.append(buf.raw[:n])
            data=struct.pack('<4s3I',b'RSCC',2,size,len(body))+struct.pack(f'<{len(parts)}I',*map(len,parts))+b''.join(parts)+b'RSCC'
        (out/f.name).write_bytes(data)
