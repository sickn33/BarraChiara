"""Exercise the actual NSAlert controls in a dedicated build. Login service is a fake."""
import plistlib
from pathlib import Path
import tempfile, os, subprocess
subprocess.run(['clang','-DBAR_TEST','-Isrc','-Itests','-DBAR_PANEL','-fobjc-arc','-Os','-framework','AppKit','-framework','ServiceManagement','-framework','CoreGraphics','src/Storage.m','src/Policy.m','src/Main.m','-o','build/Panel'],check=True)
with tempfile.TemporaryDirectory(prefix='BarraChiaraTest.',dir=os.environ['TMPDIR']) as d:
    env={**os.environ,'BAR_TEST_HOME':d}
    for cmd in [['build/storage','init'],['build/Panel'],['build/storage','verify']]:
        r=subprocess.run(cmd,env=env,capture_output=True,timeout=18)
        print((r.stdout+r.stderr).decode())
        r.check_returncode()
        if cmd==['build/storage','init']:
            ua=Path(d)/'Library/Preferences/com.apple.universalaccess.plist'
            data=plistlib.loads(ua.read_bytes())
            state=plistlib.loads(data['DisplayInUseState'])
            state['clients'].append({'client':{'identityKey':'bundle:org.example.Canvas','teamIdentifier':'EXAMPLE002'}})
            data['APIUsageLiveActivityHiddenClients'].append('org.example.Canvas')
            data['DisplayInUseState']=plistlib.dumps(state,fmt=plistlib.FMT_BINARY)
            ua.write_bytes(plistlib.dumps(data))
        if cmd==['build/Panel']:assert b'Panel and restore passed' in r.stderr
