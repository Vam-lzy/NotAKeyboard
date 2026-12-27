"""Generate an optional, static Accessibility Keyboard panel. No text or script actions."""
import plistlib, sys, uuid
from pathlib import Path

def ident(s):
    return str(uuid.uuid5(uuid.NAMESPACE_URL,'https://github.com/Vam-lzy/NotAKeyboard/login/'+s)).upper()

def build(dest):
    root=Path(dest)/'NotAKeyboard.ascconfig'/'Contents'
    (root/'Resources').mkdir(parents=True,exist_ok=True)
    name='NotAKeyboard · ABC'
    info=dict(ASCConfigurationDisplayName=name,ASCConfigurationIdentifier=ident('bundle'),
              ASCConfigurationProductSupportType='All',ASCConfigurationVersion='5.0',
              CFBundleIdentifier='com.vamlzy.NotAKeyboard.LoginPanel',CFBundleName='NotAKeyboard',
              CFBundleShortVersionString='0.2',CFBundleVersion='21')
    keys=[]
    rows=[('1234567890-=',[18,19,20,21,23,22,26,28,25,29,27,24]),
          ('qwertyuiop[]',[12,13,14,15,17,16,32,34,31,35,33,30]),
          ("asdfghjkl;'",[0,1,2,3,5,4,38,40,37,41,39]),
          ('zxcvbnm,./',[6,7,8,9,11,45,46,43,47,44])]
    shifted=['!@#$%^&*()_+','QWERTYUIOP{}','ASDFGHJKL:"','ZXCVBNM<>?']
    def key(label,code,shift,x,y,w=1):
        uid=str(code)+'/'+str(shift)
        event=dict(ID='Action.'+ident('key'+uid),ActionRecordedOffset=0,ActionType='ActionPressKeyCode',
                   ActionParam=dict(KeyboardHWID=46,MacKeyCode=code,Modifiers=131072 if shift else 0,UsesMacKeyCode=True))
        action=dict(ID='Action.'+ident('macro'+uid),ActionRecordedOffset=0,ActionType='ActionPerformKeyMacro',ActionParam=dict(Events=[event]))
        keys.append(dict(ID='Button.'+ident(uid),Actions=[action],PanelObjectType='Button',DisplayText=label,
                         FontSize=20,Rect='{{%d, %d}, {%d, 44}}'%(x*56,y*50,w*56-6)))
    for s in range(2):
        for i,(labels,codes) in enumerate(rows):
            assert len(shifted[i])==len(labels)==len(codes)
            for x,(label,code) in enumerate(zip(shifted[i] if s else labels,codes)):
                key(label,code,s,x,i+s*4)
        key('|' if s else chr(92),42,s,11,2+s*4)
        key('~' if s else chr(96),50,s,10,3+s*4)
    for x,label,code,w in [(0,'Tab',48,2),(2,'空格',49,5),(7,'删除',51,2),(9,'回车',36,3)]:
        key(label,code,0,x,8,w)
    assert len(set(k['ID'] for k in keys))==len(keys)==98
    pid='Panel.'+ident('panel')
    panel=dict(ID=pid,Name=name,PanelObjects=keys,HideSwitchDock=False,ShowPanelLocationString='CustomPanelList')
    for path,obj in [('Info.plist',info),('Resources/AssetIndex.plist',{}),('Resources/PanelDefinitions.plist',dict(Panels={pid:panel}))]:
        (root/path).write_bytes(plistlib.dumps(obj))
if __name__=='__main__':
    build(sys.argv[1])
