from pathlib import Path
from struct import unpack_from as u
from hashlib import sha256
import plistlib
import subprocess

root=Path(__file__).resolve().parent.parent/'NotAKeyboardNative.app'
p=root/'Contents'
r=(p/'_CodeSignature/CodeResources').read_bytes()
f=plistlib.loads(r)['files2']
nested=0
for k,v in f.items():
 if 'hash2' in v:
  assert sha256((p/k).read_bytes()).digest()==v['hash2'],k
 else:
  assert 'cdhash' in v and (p/k).exists(),k
  nested+=1
b=(p/'MacOS/NotAKeyboard').read_bytes()
i=32
for _ in range(u('<I',b,16)[0]):
 c,n=u('<II',b,i)
 if c==29:o=u('<I',b,i+8)[0]
 i+=n
for j in range(u('>I',b,o+8)[0]):
 t,d=u('>II',b,o+12+j*8)
 if t==0:a=o+d
_,_,_,_,h,_,_,count,lim,size,typ,_,pg=u('>9I4B',b,a)
assert typ==2 and size==32
def check(j,x):
 s=a+h+j*size
 assert sha256(x).digest()==b[s:s+size],j
check(-1,(p/'Info.plist').read_bytes())
check(-3,r)
for j in range(count):check(j,b[j<<pg:min(lim,(j+1)<<pg)])
subprocess.run(['codesign','--verify','--deep','--strict',str(root)],check=True)
print('OK',count,'pages,',len(f),'resources (nested:',nested,')')
