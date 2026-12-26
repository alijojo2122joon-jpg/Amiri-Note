#!/usr/bin/env bash
set -euo pipefail
mkdir -p screenshots
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb shell settings put system screen_off_timeout 1800000
adb shell cmd statusbar expand-notifications >/dev/null 2>&1 || true
adb shell cmd statusbar collapse >/dev/null 2>&1 || true
adb shell wm size 1080x2400
adb shell wm density 420
adb shell input keyevent 82
adb install -r apk/app-debug.apk
adb shell am start -W -n com.amiri.note.debug/com.amiri.note.MainActivity
sleep 8
python3 - <<'PY'
import subprocess, time, re, xml.etree.ElementTree as ET
from pathlib import Path
def adb(*args): return subprocess.run(['adb',*args], check=True, capture_output=True)
def screen(name):
    pkg=adb('shell','dumpsys','activity','activities').stdout.decode(errors='replace')
    active=[line for line in pkg.splitlines() if 'topResumedActivity' in line or 'mResumedActivity' in line]
    if active and not any('com.amiri.note.debug' in line for line in active):
        raise RuntimeError('App is not foreground: '+str(active))
    image=adb('exec-out','screencap','-p').stdout
    if not image.startswith(b'\x89PNG\r\n\x1a\n'): raise RuntimeError('No PNG screenshot')
    Path('screenshots',name+'.png').write_bytes(image)
    print('Captured',name,len(image))
def nodes():
    adb('shell','uiautomator','dump','/sdcard/window.xml')
    return ET.fromstring(adb('shell','cat','/sdcard/window.xml').stdout).iter('node')
def tap(text):
    for n in nodes():
        if n.get('text')==text or n.get('content-desc')==text:
            vals=[int(v) for v in re.findall(r'\d+',n.get('bounds',''))]
            if len(vals)==4:
                x1,y1,x2,y2=vals
                adb('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(2); return True
    print('Control unavailable:',text);return False
screen('01-home')
if tap('Notes'):
    screen('02-notes')
if tap('Calendar'):
    screen('03-calendar')
if tap('Statistics'):
    screen('04-statistics')
if tap('Settings'):
    screen('05-settings')
PY
