#!/usr/bin/env bash
set -euo pipefail
mkdir -p screenshots
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb shell settings put system screen_off_timeout 1800000
adb shell wm size 1080x2400
adb shell wm density 420
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell cmd statusbar collapse >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_HOME
adb install -r apk/app-debug.apk
adb shell am start -W -n com.amiri.note.debug/com.amiri.note.MainActivity
sleep 6
python3 - <<'PY'
import subprocess, time, re, xml.etree.ElementTree as ET
from pathlib import Path
def adb(*args): return subprocess.run(['adb',*args],check=True,capture_output=True)
def focus():
 s=adb('shell','dumpsys','window').stdout.decode(errors='replace')
 return '\n'.join(line.strip() for line in s.splitlines() if 'mCurrentFocus=' in line or 'mFocusedApp=' in line)
def nodes():
 adb('shell','uiautomator','dump','/sdcard/window.xml')
 return list(ET.fromstring(adb('shell','cat','/sdcard/window.xml').stdout).iter('node'))
def texts():
 return [(n.get('text') or n.get('content-desc') or '') for n in nodes() if n.get('package')=='com.amiri.note.debug']
def screen(name, marker):
 labels=texts()
 if not any(marker in t for t in labels):
  print('Skip wrong screen', name, 'focus', focus(), 'labels', labels)
  return False
 image=adb('exec-out','screencap','-p').stdout
 if not image.startswith(b'\x89PNG\r\n\x1a\n'): raise RuntimeError('No PNG screenshot')
 Path('screenshots',name+'.png').write_bytes(image)
 print('Captured',name,len(image),'label',marker)
 return True
def tap(text):
 for n in nodes():
  if n.get('package')=='com.amiri.note.debug' and (n.get('text')==text or n.get('content-desc')==text):
   vals=[int(v) for v in re.findall(r'\d+',n.get('bounds',''))]
   if len(vals)==4:
    x1,y1,x2,y2=vals
    adb('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(2); return True
 print('Control unavailable:',text, 'focus', focus());return False
for i in range(6):
 if screen('01-home',"Today's Progress"): break
 print('Recovering actual app foreground',focus())
 adb('shell','cmd','statusbar','collapse')
 adb('shell','input','keyevent','KEYCODE_HOME')
 time.sleep(1)
 adb('shell','am','start','-W','-n','com.amiri.note.debug/com.amiri.note.MainActivity')
 time.sleep(4)
else: raise RuntimeError('Amiri Note home screen not verified')
if tap('Notes'): screen('02-notes','All notes')
if tap('Calendar'): screen('03-calendar','Calendar')
if tap('Statistics'): screen('04-statistics','Statistics')
if tap('Settings'): screen('05-settings','Settings')
PY
