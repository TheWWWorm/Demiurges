import sys,json,pathlib,struct
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection/oracle-env/lib/python3.12/site-packages')
import pefile
from unicorn import Uc,UC_ARCH_X86,UC_MODE_32,UC_HOOK_CODE
from unicorn.x86_const import UC_X86_REG_ECX,UC_X86_REG_ESP,UC_X86_REG_EIP
exe='/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/local/patch103/gog_en/Etherlords2.exe';pe=pefile.PE(exe);base=pe.OPTIONAL_HEADER.ImageBase
out=[]
for stasis in [0,1]:
 u=Uc(UC_ARCH_X86,UC_MODE_32);u.mem_map(base,(pe.OPTIONAL_HEADER.SizeOfImage+4095)&~4095);u.mem_write(base,pe.get_memory_mapped_image());u.mem_map(0,0x1000);u.mem_map(0x2000000,0x10000);u.mem_map(0x3000000,0x10000)
 def put(a,n):u.mem_write(a,struct.pack('<I',n))
 battle=0x3000000;state=0x3001000;hero=0x3002000;put(battle+0x58,state);put(state+0x10,stasis);put(hero+0x20,5);put(hero+0x24,3)
 stack=0x2008000;stop=0x2000000
 for i,n in enumerate([stop,hero,5,2]):put(stack+i*4,n)
 u.reg_write(UC_X86_REG_ECX,battle);u.reg_write(UC_X86_REG_ESP,stack);trace=[]
 def hook(uc,addr,size,data):
  trace.append(hex(addr))
  if addr in [stop,0x82b410]:uc.emu_stop()
 u.hook_add(UC_HOOK_CODE,hook);u.emu_start(0x74f540,0,count=1000)
 out.append({'stasis':stasis,'current_ether':5,'requested_ether':5,'current_channels':3,'requested_channels':2,'mutation_path_reached':hex(0x82b410) in trace,'returned_without_mutation':hex(stop) in trace,'trace':trace})
print(json.dumps(out,indent=2));pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/orsh-stasis-setter-native.json').write_text(json.dumps(out,indent=2))
