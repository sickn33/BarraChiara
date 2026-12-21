"""Runs the native event loop only in a private test home with synthetic preference domains."""
from pathlib import Path
import tempfile, os, plistlib, subprocess, time, signal, resource, json, statistics, ctypes
from contextlib import contextmanager
binary=Path("build/BarraChiaraTest").resolve()
assert b"BAR_TEST_HOME" in binary.read_bytes()
def wait_until(fn):
    start=time.monotonic()
    while not fn():
        if time.monotonic()-start>23: raise RuntimeError((fn.__name__,str(read()),str(log.exists()),p.poll()))
        time.sleep(0.1)
    return round(time.monotonic()-start,3)
with tempfile.TemporaryDirectory(prefix="BarraChiaraTest.",dir=os.environ['TMPDIR']) as d:
    env={**os.environ,"BAR_TEST_HOME":d}
    def storage(arg):subprocess.run(["build/storage",arg],check=True,env=env,stdout=subprocess.DEVNULL)
    storage("init")
    cc=Path(d)/'test-menu/org.example.menu.plist'
    ua=Path(d)/'Library/Preferences/com.apple.universalaccess.plist'
    log=Path(d)/'Library/Application Support/io.github.sickn33.BarraChiara/restore.plist'
    def read():return plistlib.loads(cc.read_bytes())
    original=read()
    def hidden():
        entries=plistlib.loads(read()['trackedApplications'])
        return len(entries)==4 and entries[3]['isAllowed']==False and log.exists()
    def reset():
        data=read()
        return (plistlib.loads(data['trackedApplications'])==plistlib.loads(original['trackedApplications'])
            and data['other']==original['other'] and not log.exists())
    def launch():return subprocess.Popen([binary],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
    def finish(p,sig):
        p.send_signal(sig)
        try:err=p.communicate(timeout=6)[1]
        except subprocess.TimeoutExpired:p.kill();p.wait();raise
        assert p.returncode==(0 if sig==signal.SIGTERM else -9),(p.returncode,err[:200])
    results={}
    p=launch()
    try:
        results['start_s']=wait_until(hidden)
        finish(p,signal.SIGKILL)
        assert hidden()
        p=launch()
        time.sleep(1.4); assert hidden() and p.poll()==None
        results['recovered_after_kill']=True
        data=plistlib.loads(ua.read_bytes()); apps=plistlib.loads(data['DisplayInUseState'])
        apps['clients'].append({'client':{'identityKey':'bundle:app.unknown','teamIdentifier':'UNKNOWN'}})
        data['DisplayInUseState']=plistlib.dumps(apps,fmt=plistlib.FMT_BINARY)
        ua.write_bytes(plistlib.dumps(data,fmt=plistlib.FMT_BINARY))
        results['unknown_app_restored_s']=wait_until(reset)
        apps['clients'].pop();data['DisplayInUseState']=plistlib.dumps(apps,fmt=plistlib.FMT_BINARY)
        ua.write_bytes(plistlib.dumps(data,fmt=plistlib.FMT_BINARY))
        results['back_to_known_s']=wait_until(hidden)
        lib=ctypes.CDLL('/usr/lib/libproc.dylib')
        tb=(ctypes.c_uint32*2)();ctypes.CDLL(None).mach_timebase_info(ctypes.byref(tb))
        def snap():
            buf=(ctypes.c_uint64*128)()
            assert lib.proc_pid_rusage(p.pid,0,ctypes.byref(buf))==0
            return [time.monotonic(),(buf[2]+buf[3])*tb[0]/tb[1]/1e9,buf[9]/1048576,buf[8]/1048576]
        snaps=[snap()]
        for i in range(17):time.sleep(2);snaps.append(snap())
        first,last=snaps[0],snaps[-1]
        results.update(seconds=last[0]-first[0],cpu_percent_core=(last[1]-first[1])/(last[0]-first[0])*100,median_footprint_mib=statistics.median(s[2] for s in snaps),rss_mib=statistics.median(s[3] for s in snaps))
        finish(p,signal.SIGTERM);assert reset();results['restored_on_term']=True
        storage('verify');print(json.dumps(results,indent=2))
    finally:
        if p.poll() is None:p.kill();p.wait()
