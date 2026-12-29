"""Build a manager-installable MDL addon; writes only into this project."""
from pathlib import Path
import argparse,json,re,struct,hashlib,uuid,zipfile,sys
ROOT=Path(__file__).resolve().parents[1]
BASE='mods/2375120981/g60_lock_line/'
ENTRY=BASE+'main'
PATCH='9ba626afa44a3aa3.patch_0'
LUA=0xA14E8DFA2CD117E2
VERSION='1.2.8'

def resource_hash(name):
 data=name.encode();mask=(1<<64)-1;m=0xC6A4A7935BD1E995;h=len(data)*m&mask
 end=len(data)//8*8
 for at in range(0,end,8):
  k=int.from_bytes(data[at:at+8],'little')*m&mask;k^=k>>47;k=k*m&mask
  h=(h^k)*m&mask
 if end<len(data):h=(h^int.from_bytes(data[end:],'little'))*m&mask
 h^=h>>47;h=h*m&mask
 return h^(h>>47)

def archive(sources):
 count=len(sources);start=(104+count*80+15)//16*16
 body,entries=bytearray(),bytearray()
 for i,(name,source)in enumerate(sorted(sources.items())):
  payload=struct.pack('<II',len(source),2)+source
  entries.extend(struct.pack('<7Q6I',resource_hash(name),LUA,start+len(body),0,0,0,0,len(payload),0,0,16,16,i))
  body.extend(payload);body.extend(b'\0'*(-len(body)%16))
 header=struct.pack('<III20sQQ24s',0xF0000011,1,count,b'',start+len(body),0,b'')
 data=header+struct.pack('<IIQIIII',0,0,LUA,count,0,16,16)+entries
 return bytes(data+b'\0'*(start-len(data))+body)

def main():
 parser=argparse.ArgumentParser();parser.add_argument('--deps',type=Path);args=parser.parse_args()
 if args.deps:sys.path.insert(0,str(args.deps.resolve()))
 from lupa.lua51 import LuaRuntime
 raw={};pending=['mod']
 while pending:
  name=pending.pop()
  if name in raw:continue
  source=(ROOT/'g60_read_probe'/f'{name}.lua').read_text(encoding='utf8')
  raw[name]=source
  pending.extend(re.findall(r"require\(['\"]([^'\"]+)['\"]\)",source))
 assert 'probe_hud'not in raw and 'probe_glyphs'not in raw and 'probe_enemies'not in raw
 sources={}
 for name,source in raw.items():
  resource=ENTRY if name=='mod'else BASE+name
  source=re.sub(r"require\(['\"]([^'\"]+)['\"]\)",lambda m:"require('"+BASE+m[1]+"')",source)
  source=source.replace('(MDL validation port)','(MDL port)')
  if name=='mod':source='-- HD2-Addon: '+ENTRY+'\n'+source
  sources[resource]=source.encode('utf8')
 lua=LuaRuntime(unpack_returned_tuples=True)
 profiles=lua.execute(raw['enemy_presets'])
 types,models=set(),set()
 for row in profiles.values():
  assert row[1] and (row[2] is False or 0<=row[2]<100)
  assert row[5] is False or -100<row[5]<100
  for token in row[3].split():
   h,_,alias=token.partition(':')
   assert re.fullmatch('[0-9a-f]{8}',h) and h not in types,token
   if alias:assert resource_hash(alias)>>32==int(h,16),token
   types.add(h)
  for h in row[4].split():
   assert re.fullmatch('[0-9a-f]{16}',h),h
   models.add(h)
 missing=lua.execute(raw['missing_position'])
 assert len(profiles)==233 and len(types)==233 and len(list(missing.keys()))==46
 for h,spec in missing.items():
  assert h in types and resource_hash(spec.alias)>>32==int(h,16)
  assert not spec.resource or re.fullmatch('[0-9a-f]{16}',spec.resource)
  row=next(x for x in profiles.values() if x[3][:8]==h)
  assert (spec.resource or '')==row[4]
 import csv
 with (ROOT/'定位配置-233.csv').open(encoding='utf-8-sig') as fp:
  rows={v['类型ID'][2:]:v for v in csv.DictReader(fp)}
 assert set(rows)==types
 for row in profiles.values():
  h=row[3][:8];v=rows[h]
  assert bool(missing[h])==(v['position字段']=='缺失')
  assert row[4]==(v['模型ID'][2:] if v['本机资源核对']=='找到' else '')
  dz=row[2] if row[2] is not False else row[5]
  if dz is False:assert v['实际Z修正米']==''
  else:assert float(v['实际Z修正米'])==dz
 for name,source in sources.items():
  lua.compile(source.decode(),name=name)
  for dep in re.findall(r"require\(['\"]([^'\"]+)['\"]\)",source.decode()):assert dep in sources,(name,dep)
 assert sum(b'-- HD2-Addon:'in s for s in sources.values())==1
 source=sources[ENTRY].decode()
 for text in ['MDL验证','读取测试','io.open','SNAPSHOT','SUMMARY']:assert text not in source,text
 patch=archive(sources);assert len(patch)==struct.unpack_from('<Q',patch,32)[0]
 decoded={}
 for i in range(len(sources)):
  e=struct.unpack_from('<7Q6I',patch,104+i*80);size,fmt=struct.unpack_from('<II',patch,e[2])
  assert e[1]==LUA and fmt==2 and size==e[7]-8
  decoded[e[0]]=patch[e[2]+8:e[2]+8+size]
 for name,body in sources.items():assert decoded[resource_hash(name)]==body
 # Load the actual namespaced resources through a mock MDL host. No game calls.
 assert not {'probe_runtime','probe_estimator','probe_enemy_pool','probe_data'} & raw.keys()
 lua.globals().SOURCES=lua.table_from({n:decoded[resource_hash(n)].decode() for n in sources})
 lua.globals().package.preload.line_canvas=lua.compile(raw['line_canvas'])
 lua.execute((ROOT/'tests/check_canvas.lua').read_text(encoding='utf8'))
 lua.globals().BASE=BASE;lua.globals().ENTRY=ENTRY;lua.globals().VERSION=VERSION
 checks=lua.execute((ROOT/'tests/release_package.lua').read_text(encoding='utf8'))
 readme=(ROOT/'README.md').read_text(encoding='utf8').split('## 开发与验证')[0]
 assert VERSION in readme and 'ayakamods.com' in readme
 credits="""# 来源

原项目：[2375120981/G60-Lock-Line](https://github.com/2375120981/G60-Lock-Line)，V1.2.2，提交 cd433d5c67bfd0d25b8b0e82a97baf1d24a5a0ce。
本版基于 mdl 分支 1.0.2，沿用相机投影、几何标记和外观参数。画布适配和测试由 Codex 与 DeepSeek 协作完成。
循环设置参考 BFV Hit And Kill Feedback V2.2.0 的 ModOptionsMenu 接口用法；不包含其组件。
本模组为非官方适配，不代表 MDL3 作者或游戏官方提供担保。
"""
 guid=str(uuid.uuid5(uuid.NAMESPACE_URL,'https://github.com/2375120981/G60-Lock-Line/MDL'))
 manifest={'Guid':guid,'Name':'G60 锁定线','Version':VERSION,'Description':'使用原版模型高度、包围盒中心和网络坐标定位，按 G60 同步字段读取目标，支持配色和形状设置。需要 MDL3 dev70。'}
 files={'manifest.json':(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n').encode(),
  'mod-manager.xml':'<mod id="g60-lock-line-mdl" name="G60 锁定线" />\n'.encode('utf8'),
  'README.md':readme.encode(),'CREDITS.md':credits.encode(),PATCH:patch,PATCH+'.stream':b'',PATCH+'.gpu_resources':b''}
 dist=ROOT/'release';dist.mkdir(exist_ok=True)
 output=dist/f'G60-Lock-Line-MDL-v{VERSION}.zip'
 with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED)as z:
  for name,body in sorted(files.items()):
   info=zipfile.ZipInfo(name,(2026,11,5,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED;info.external_attr=0o100644<<16
   z.writestr(info,body)
 with zipfile.ZipFile(output)as z:
  assert z.testzip()is None
  for n,b in files.items():assert z.read(n)==b
  assert not any(n.endswith(('.lua','.log','.bak'))or'test'in n.lower()for n in z.namelist())
 report={'version':VERSION,'path':output.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(output.read_bytes()).hexdigest(),
  'bytes':output.stat().st_size,'resource_count':len(sources),'entry':ENTRY,'guid':guid,
  'presets':{'groups':len(profiles),'types':len(types),'models':len(models)},'user_verified_baseline':'1.0.0','packaged_runtime_verified':False,'checks':dict(checks.items(),canvas_coordinates=True),
  'no_debug_hud':True,'no_font_resources':True,'no_snapshot_file_logging':True,'no_mdl_or_hub_bundled':True,
  'package_files':list(files),'source_sha256':{n:hashlib.sha256(s).hexdigest()for n,s in sources.items()}}
 (ROOT/f'VERIFICATION-{VERSION}.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
 print(json.dumps({k:report[k]for k in ['path','bytes','resource_count','sha256']},ensure_ascii=False,indent=2))
if __name__=='__main__':main()
