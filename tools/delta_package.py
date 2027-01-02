#!/usr/bin/env python3
"""Create a small, reversible upgrade from two exact Linux release archives.
The target manifest is authoritative. Reuse an existing installation only
for byte-identical files; changed files are included in this archive. Never
remove or modify the prior user's installation. The entire result is hashed.
"""
import argparse,hashlib,json,stat,zipfile
from pathlib import Path,PurePosixPath
parser=argparse.ArgumentParser();parser.add_argument('--base',type=Path,required=True);parser.add_argument('--target',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
sha=lambda b:hashlib.sha256(b).hexdigest()
def read_bundle(path):
 z=zipfile.ZipFile(path);assert z.testzip() is None
 roots={PurePosixPath(n).parts[0] for n in z.namelist()};assert len(roots)==1;root=roots.pop();prefix=root+'/'
 entries={n[len(prefix):]:n for n in z.namelist() if not n.endswith('/')};lines=z.read(entries['SHA256SUMS']).decode().splitlines();hashes={l.split('  ',1)[1]:l.split('  ',1)[0] for l in lines};assert set(hashes)==set(entries)-{'SHA256SUMS'}
 for n,h in hashes.items():assert sha(z.read(entries[n]))==h,n
 return z,root,entries,hashes
base,br,be,bh=read_bundle(args.base);target,tr,te,th=read_bundle(args.target)
reused=[n for n,h in th.items() if h==bh.get(n)];changed=[n for n,h in th.items() if h!=bh.get(n)]
manifest={'source_archive_name':args.base.name,'source_archive_sha256':sha(args.base.read_bytes()),'target_archive_name':args.target.name,'target_archive_sha256':sha(args.target.read_bytes()),'base_folder':br,'target_folder':tr,'target_hashes':th,'reused':reused,'payload':changed,'manifest_sha256':sha(target.read(te['SHA256SUMS'])),'target_commit':json.loads(target.read(te['BUILD.json']))['commit'],'file_modes':{n:(target.getinfo(te[n]).external_attr>>16)&0o777 for n in th}}
apply=r'''#!/usr/bin/env python3
import hashlib,json,os,shutil,sys,tempfile
from pathlib import Path,PurePosixPath
pkg=Path(__file__).resolve().parent;m=json.loads((pkg/'UPGRADE.json').read_text());base=Path(sys.argv[1]).expanduser().resolve() if len(sys.argv)>1 else pkg.parent/m['base_folder'];target=Path(sys.argv[2]).expanduser().resolve() if len(sys.argv)>2 else base.parent/m['target_folder']
def hash_file(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
 return h.hexdigest()
def rel(n):
 p=PurePosixPath(n)
 if p.is_absolute() or '..' in p.parts or not n:raise RuntimeError('Invalid package relative path')
 return Path(*p.parts)
if not base.is_dir():raise SystemExit('Не найдена '+str(base)+'. Положите обновление рядом с распакованной '+m['base_folder']+' или передайте путь первым аргументом.')
if target.exists():raise SystemExit('Папка '+str(target)+' уже существует. Она не изменена. Укажите новую папку вторым аргументом.')
if base==target or base in target.parents:raise SystemExit('Новая версия должна быть отдельной соседней папкой.')
for n in m['reused']:
 p=base/rel(n)
 if not p.is_file() or p.is_symlink() or hash_file(p)!=m['target_hashes'][n]:raise SystemExit('Старая сборка не совпадает с эталоном: '+n+'. Возьмите полный архив новой версии. Исходная папка не изменена.')
for n in m['payload']:
 p=pkg/'payload'/rel(n)
 if not p.is_file() or p.is_symlink() or hash_file(p)!=m['target_hashes'][n]:raise SystemExit('Повреждён файл обновления: '+n)
if hash_file(pkg/'TARGET-SHA256SUMS')!=m['manifest_sha256']:raise SystemExit('Повреждён манифест обновления.')
work=Path(tempfile.mkdtemp(prefix='.'+m['target_folder']+'-upgrade-',dir=target.parent));finalized=False
try:
 changed=set(m['payload'])
 for n,h in m['target_hashes'].items():
  src=(pkg/'payload'/rel(n)) if n in changed else (base/rel(n));dst=work/rel(n);dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dst);dst.chmod(m['file_modes'][n])
  if hash_file(dst)!=h:raise RuntimeError("Target SHA-256 mismatch: "+n)
 shutil.copyfile(pkg/'TARGET-SHA256SUMS',work/'SHA256SUMS')
 if hash_file(work/'SHA256SUMS')!=m['manifest_sha256']:raise RuntimeError('Target manifest mismatch')
 if target.exists():raise RuntimeError('Target appeared while copying; it was not modified')
 os.rename(work,target);finalized=True
except Exception as e:
 raise SystemExit('Обновление не применено: '+str(e))
finally:
 if not finalized:shutil.rmtree(work,ignore_errors=True)
print('Готово:',target,'—',len(m['target_hashes']),'файлов проверено SHA-256. Старая сборка сохранена без изменений.')
'''
launch='#!/usr/bin/env bash\nset -euo pipefail\ncd "$(dirname "$0")"\nexec python3 ./upgrade.py "$@"\n'
help_='''Mainlines: небольшое обновление без повторной загрузки неизменного движка.
Распакуйте ZIP рядом с папкой '''+br+''' и запустите «Применить.sh».
Можно явно указать путь к старой игре первым аргументом, новую пустующую папку вторым.
Создаётся отдельная '''+tr+'''. Старая игра не меняется. Все повторно использованные файлы, полезная нагрузка и итог проверяются SHA-256. Если какой-либо повторно используемый файл отличается, скрипт откажется создавать обновление; восстановите точную предыдущую сборку по сохранённому полному архиву и цепочке проверенных дельт.
Запуск: «Играть.sh» для обычной игры.
'''
if 'Польша_EN76.sh' in th:
 help_+='Этап 9B: Польша_EN76.sh, Беларусь_ЭПм.sh, Украина_Тарпан.sh (и варианты _Mobile) — полноценные совместимые поезда на прежних игровых маршрутах; F2 выбирает расписание, поезд или свободный режим. Польша 1435 мм без фиктивного адаптера.\n'
if 'Сапсан.sh' in th:
 help_+='Этап 9A: Сапсан.sh или Сапсан_Mobile.sh — обычная игровая магистраль Москва–Петербург; Белый_кречет.sh или _Mobile.sh — отдельная перспективная ВСМ. F2 выбирает оба совместимых поезда и свободный/расписание; 2ТЭ116 (исторический кузов) — в обычном меню или F2. Проект ЭВС360 предварительный, оба коридора художественно сжаты.\n'
if 'Играть_Звук8.sh' in th:
 help_+='Этап 8: «Играть_Звук8.sh» / «Играть_Звук8_Balanced.sh» / «Играть_Звук8_Mobile.sh», детальный D1 — «Графика_Одинцово_Sound8_Balanced.sh». K — настройки уровней, B — местный гудок в кабине; «Играть_Без_Звука.sh» отключает новый звук. Все прежние визуальные режимы сохранены.\n'
if 'Играть_Эффекты7.sh' in th:
 help_+='Этап 7: «Играть_Эффекты7.sh», «Играть_Эффекты7_Balanced.sh», «Играть_Эффекты7_Mobile.sh»; проработанный D1 — «Графика_Одинцово_Effects7_Balanced.sh» или _Mobile.sh. Погода из существующего рейса, F4 переключает пресет; прежние Свет6B/PBR5B доступны. Физические 60 FPS на A770 пока не проверены.\n'
if 'Играть_Свет6.sh' in th:
 help_+='Этап 6: «Играть_Свет6.sh», «Играть_Свет6_Balanced.sh» или «Играть_Свет6_Mobile.sh»; детальный D1: «Графика_Одинцово_Lighting6_Balanced.sh». Для A770 1440p: «Проверить_Свет6_A770.sh». Старые PBR5B и Finish29 сохранены. Физические 60 FPS не измерены.\n'
if 'Играть_PBR5B.sh' in th:
 help_+='Этап 5B: «Играть_PBR5B.sh» для всех маршрутов; «Графика_Одинцово_PBR5B_Balanced.sh» или «Графика_Одинцово_PBR5B_Mobile.sh» для проработанного D1. Прежние режимы сохранены. Физические 60 FPS на A770 пока не проверены.\n'
if 'Графика_Одинцово_Finish29_Mobile.sh' in th:
 help_+='Предыдущий сохранённый профиль 0.5.32: «Графика_Одинцово_Finish29_Balanced.sh» или «Графика_Одинцово_Finish29_Mobile.sh»; соответствующие Кунцевская/МЦД. Все старые режимы остались. Сравнения показывают реальные ограниченные игровые сцены, не полную карту и не проверку 1440p60 на A770.\n'
if 'Графика_Кунцевская_Civic17_Mobile.sh' in th:
 help_+='Новая отдельная игровая площадь Кунцевской: «Графика_Кунцевская_Civic17_Mobile.sh» (Mobile) либо «Графика_Кунцевская_Civic17.sh» (Forward+) / _Balanced.sh. Все прежние профили доступны; весь мир TSW3 и 1440p60 на A770 не подтверждены.\n'
if 'Играть_Финал.sh' in th:
 help_+='Итоговый запуск: «Играть_Финал.sh» (Vulkan Forward+), «Играть_Финал_Mobile.sh» (Vulkan Mobile), отдельный «МЦД_D1_Финал.sh». F2/F10/F11 — рейсы, линии, редактор. Все прежние варианты сохранены.\n'
if 'Проверить_Оптимизацию_A770.sh' in th:
 help_+='Этап 10: «Проверить_Оптимизацию_A770.sh» — тест нативного QHD Vulkan на реальном ПК. Физический A770 FPS в облаке не подтверждён. Старый вычислительный путь: MAINLINES_BENCH_PERF10_LEGACY=1.\n'
if 'Графика_Кунцевская_Civic18_Mobile.sh' in th:
 help_+='Отдельная локальная физическая отделка: «Графика_Кунцевская_Civic18_Mobile.sh» или «Графика_Кунцевская_Civic18.sh». Исходная Civic17 и обычная игра доступны. Документированный native fragment — не кадр всей карты.\n'
if 'Графика_Одинцово_District24_Mobile.sh' in th:
 help_+='Новая отдельная проработка городского района D1: «Графика_Одинцово_District24_Mobile.sh» / «Графика_Кунцевская_District24_Mobile.sh», варианты Forward+ без _Mobile или _Balanced; прежние профили доступны. Реальные локальные диагностические кадры, не весь мир.\n'
if 'Графика_Одинцово_Perspective23_Mobile.sh' in th:
 help_+='Новая перспектива станции D1: «Графика_Одинцово_Perspective23_Mobile.sh» / «Графика_Кунцевская_Perspective23_Mobile.sh» либо варианты Forward+ без _Mobile, отдельный _Balanced. Прежняя игра сохранена. Native 78-м локальный фрагмент, не весь мир.\n'
if 'Графика_Кунцевская_Reflection22_Mobile.sh' in th:
 help_+='Отдельная проработка настоящей оптики и ограниченного отражённого света: «Графика_Кунцевская_Reflection22_Mobile.sh» или «Графика_Кунцевская_Reflection22.sh». Старые профили сохранены; native локальный фрагмент, не весь мир.\n'
if 'Графика_Кунцевская_Envelope21_Mobile.sh' in th:
 help_+='Отдельная калиброванная оптика/материалы и ограниченная станционная проба отражений: «Графика_Кунцевская_Envelope21_Mobile.sh» или «Графика_Кунцевская_Envelope21.sh». Старые профили сохранены. Локальный A/B native Compatibility; не вся карта, не доказательство A770.\n'
if 'Графика_Кунцевская_Platform20_Mobile.sh' in th:
 help_+='Отдельная проработка настоящих платформ/путей и материалов Иволги: «Графика_Кунцевская_Platform20_Mobile.sh» или «Графика_Кунцевская_Platform20.sh». Сохранены все старые профили. Кадры сравнения — локальная native Compatibility диагностика, не Vulkan/A770.\n'
if 'Графика_Кунцевская_Civic19_Mobile.sh' in th:
 help_+='Отдельная проработка настоящего станционного зала, навеса и двора: «Графика_Кунцевская_Civic19_Mobile.sh» или «Графика_Кунцевская_Civic19.sh». Сохранены Civic18/Civic17 и обычная игра. Локальная диагностика не подтверждает весь мир.\n'
elif 'Графика_Одинцово_Natural_Mobile.sh' in th:
 help_+='Новая отдельная графика D1: «Графика_Одинцово_Natural_Mobile.sh» или «Графика_Кунцевская_Natural_Mobile.sh». Варианты без _Mobile используют Forward+, _Balanced — отдельный профиль. Прежняя графика по-прежнему доступна; TSW3 и 1440p60 на A770 не подтверждены.\n'
else:
 help_+='Для экспериментальной графики (при наличии): «Графика_Кунцевская_Balanced.sh», «Графика_Одинцово_Balanced.sh», «Графика_Иркутск_Balanced.sh» или соответствующие _Mobile.sh.\n'
args.output.parent.mkdir(exist_ok=True,parents=True);prefix=tr+'-Update/'
with zipfile.ZipFile(args.output,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6)as z:
 def put(n,b,exe=False):
  i=zipfile.ZipInfo(prefix+n,date_time=(2026,12,31,0,0,0));i.create_system=3;i.external_attr=(stat.S_IFREG|(0o755 if exe else 0o644))<<16;z.writestr(i,b,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
 for n in changed:put('payload/'+n,target.read(te[n]))
 put('TARGET-SHA256SUMS',target.read(te['SHA256SUMS']));put('UPGRADE.json',(json.dumps(manifest,indent=2)+'\n').encode());put('upgrade.py',apply.encode(),True);put('Применить.sh',launch.encode(),True);put('Как обновиться.txt',help_.encode())
print(args.output,len(reused),'reused',len(changed),'payload files',args.output.stat().st_size,'bytes',sha(args.output.read_bytes()))
