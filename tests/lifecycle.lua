-- SPDX-License-Identifier: GPL-3.0-or-later
-- A fake client on the installed LuaCore ABI in an isolated working directory.
local ev,queue,msg={},{},{}
local p={name='Aster',id=9876,status=0}
local i={logged_in=true,server=6,zone=247,menu_open=false,chat_open=false}
local time,front,signal,changed=0,true,nil,0
local note='data/6-9876-Aster.txt'
local mask,mode,applies,shows,restores,failed=42,'ok',0,0,0,nil
local function dim(x) return 131070+(x>=131072 and 131072 or 0) end
local function read()
    local f=assert(io.open(note,'r'));local line=f:read('*l');f:close();return line or ''
end
local function write(line)
    local f=assert(io.open(note,'w'));assert(f:write(line..'\n'));assert(f:close())
end
local function check(ok,why)
    assert(ok and not failed,(failed or why or 'bad state')..' at '..time..' mask='..mask..' '..tostring(msg[#msg]))
end
local function fail(text)
    failed=text
    error(text)
end
local function last(text) check(msg[#msg]:find(text,1,true),text) end
local function run(ms)
    for _=1,ms/250 do
        time=time+250
        local tasks=queue
        queue={}
        for _,q in ipairs(tasks) do
            if q.at<=time then q.fn() else queue[#queue+1]=q end
        end
        check(#queue<6,'runaway timers')
    end
end
local function cmd(k) ev['addon command'](k) end
local function lose() front=false;ev['lose focus']() end
local function gain() front=true;ev['gain focus']() end
local function done(x)
    check(mask==x and (read()=='' or read()=='clean'),'unclean')
end
local function visible(x) return x>=131072 and 131072 or 0 end
local function start(base,behind)
    mask,front=base,not behind
    cmd('auto');last('AUTO READY');run(2500)
    local target=behind and dim(base) or visible(base)
    check(mask==target,'not active')
    if target~=base then check(read():find('pending 021 ',1,true),'missing journal') end
end
local m={version='0.2.1',summary=function() return 'G2 S1 I1 P2' end,ms=function()return time end}
function m.focus()
    local w=signal or (front and 'self' or 'other')
    return w,w,changed
end
function m.probe()
    if mode=='no-build' then return nil,'other-build' end
    return mask,mode=='readonly' and 'read-only' or 'ready'
end
local function set(v,expected,wantFront)
    if front~=wantFront or i.menu_open or i.chat_open or not i.logged_in or i.zoning
        or not read():find('pending 021 ',1,true)
        or i.server~=6 or p.id~=9876 or mask~=expected then fail('unsafe application') end
    if mode=='race' then return nil,'focus-changed',0 end
    if mode=='refuse' then return nil,'value-conflict',0 end
    if front then shows=shows+1;mask=visible(v) else applies=applies+1;mask=dim(v) end
    if mode=='throw' then error('setter exception') end
    if mode=='readback' then return nil,'readback-failed',1 end
    return mask,'ready'
end
function m.apply(v,expected) return set(v,expected,false) end
function m.show(v,expected) return set(v,expected,true) end
function m.restore(v,expected)
    if p.id~=9876 or p.name~='Aster' or i.server~=6 then fail('restored into wrong client') end
    if mode=='blocked' then return nil,'cannot restore',0 end
    if mask~=expected or (mask~=dim(v) and mask~=visible(v)) then fail('restore conflict') end
    restores=restores+1;mask=v
    return mask,'ready'
end
package.loaded._battledim021=m
windower={addon_path='./',has_focus=function()return front end,
    ffxi={get_info=function()return i end,get_player=function()return p end},
    add_to_chat=function(_,s) msg[#msg+1]=s end,register_event=function(k,f) ev[k]=f end}
coroutine.schedule=function(f,s)
    if mode=='timer' then error('no scheduler') end
    queue[#queue+1]={at=time+1000*s,fn=f}
end
local function load()
    _addon={};ev={};dofile('BattleDim.lua');ev.load()
end
load();last('READY');lose();run(3000);gain();done(42)
mode='no-build';cmd('auto');last('BLOCKED')
mode='readonly';cmd('auto');last('BLOCKED')
mode='ok';i.logged_in=false;cmd('auto');last('Wait for login');i.logged_in=true
for _,s in ipairs({'pending 020 6-777-Other 42 131070','pending 020 6-9876-Aster 42 131071',
                    'pending 021 6-9876-Aster 42 0 131071','pending 021 6-9876-Aster 42 0 131070 junk'}) do
    write(s);cmd('auto');last('BLOCKED');cmd('restore');last('BLOCKED')
end
-- Recognize old recovery records, but never use foreground as a valid
-- old temporary value. Version 0.2.0 could only apply the background mask.
write('pending 020 6-9876-Aster 42 131070')
mask=0;cmd('restore');last('BLOCKED');check(mask==0)
mask=131070;cmd('restore');done(42)
cmd('auto');cmd('stop');lose();run(2500);gain();done(42);check(applies==0 and shows==0)
cmd('focus');run(1000);done(42);lose();run(2500);last('FOCUS stable');gain();done(42)
cmd('test');run(1000);done(42);lose();run(2500);gain();done(42);lose();run(2500);done(42);gain()
-- No timer expiration, no edits with an unknown foreground or during input.
signal='unknown';cmd('auto');run(2500);done(42);lose();run(3000);done(42)
signal=nil;changed=1;run(3000);done(42)
changed=0;i.menu_open=true;run(3500);done(42)
i.menu_open=false;i.chat_open=true;run(3500);done(42)
i.chat_open=false;run(2500);check(mask==dim(42))
front=true;run(750);check(mask==visible(42))
cmd('auto');last('original 0x0002A')
lose();run(500);gain();run(2500);check(mask==0);cmd('stop');done(42)
-- Open input can defer a focus transition in either direction. The status
-- should explain the delay, and the next valid poll acts without a new Alt+Tab.
start(42,true);i.menu_open=true;gain();run(5000);check(mask==dim(42))
cmd('status');last('WAITING (menu/chat)');i.menu_open=false;run(750);check(mask==0)
i.chat_open=true;lose();run(5000);check(mask==0)
cmd('status');last('WAITING (menu/chat)');i.chat_open=false;run(2500);check(mask==dim(42))
cmd('stop');gain();done(42)
-- Separate lost-focus waits even when the menu stays open between trips.
-- Repeated polls must not write one log entry per tick or touch the mask.
local function diagnostics()
    local f=assert(io.open('data/6-9876-Aster.log','r'))
    local s=f:read('*a');f:close();return s
end
start(42);local offset=#diagnostics()
local initial=applies+shows
i.menu_open=true
for n=1,2 do
    lose();run(3000);gain();run(1000)
end
check(applies+shows==initial and mask==0,'menu blocks background changes')
local excerpt=diagnostics():sub(offset+1)
local _,begins=excerpt:gsub('WAIT target=BACKGROUND reason=menu\n','')
local _,ends=excerpt:gsub('WAIT_END target=BACKGROUND reason=menu elapsed_ms=2750 outcome=focus%-returned','')
check(begins==2 and ends==2,'each focus loss gets one bounded wait')
offset=#diagnostics()
lose();run(1000);i.menu_open=false;i.chat_open=true;run(1000)
i.chat_open=nil;run(1000)
check(applies+shows==initial,'unknown input state blocks writes')
i.chat_open=false;run(500);check(mask==0,'background settle time')
run(2000);check(mask==dim(42),'resume when input closes')
i.menu_open=true;i.chat_open=true;gain();run(1500);cmd('stop');done(42)
excerpt=diagnostics():sub(offset+1)
check(excerpt:find('reason=menu elapsed_ms=1000 outcome=reason%-changed'),'menu to chat')
check(excerpt:find('reason=chat elapsed_ms=1000 outcome=reason%-changed'),'chat to unknown')
check(excerpt:find('reason=unknown elapsed_ms=1000 outcome=cleared'),'unknown to eligible')
check(excerpt:find('WAIT_END target=FOREGROUND reason=menu%+chat elapsed_ms=1500 outcome=manual'),'stop while waiting')
i.menu_open=false;i.chat_open=false
start(42);offset=#diagnostics()
i.zoning=true;lose();run(1500);ev['outgoing chunk'](0x00D);done(42)
check(diagnostics():sub(offset+1):find('WAIT_END target=BACKGROUND reason=zone%-or%-login elapsed_ms=1250 outcome=leaving zone'),'zone closes wait')
i.zoning=false;ev['incoming chunk'](0x00A);run(4000);check(mask==dim(42))
i.menu_open=true;gain();run(500)
local clock=m.ms
m.ms=function() error('unavailable clock while stopping') end
cmd('stop');m.ms=clock;done(42);i.menu_open=false
-- A new preference between sessions is honored. Each session keeps its own.
start(0x20103);check(mask==0x20000);lose();run(3000);check(mask==0x3fffe)
gain();run(1000);check(mask==0x20000);cmd('stop');done(0x20103)
-- Faults on initial write and on direct background -> foreground transition.
for _,why in ipairs({'throw','readback','refuse'}) do
    mode=why;cmd('auto');run(2000);done(0x20103);last('STOP')
    mode='ok';start(0x20103,true);mode=why;gain();run(2000);done(0x20103);last('STOP')
end
mode='race';cmd('auto');run(2000);check(mask==0x20103)
mode='ok';run(3000);check(mask==0x20000);lose();run(3000);check(mask==0x3fffe)
cmd('stop');done(0x20103);gain()
mode='timer';cmd('auto');last('STOP');mode='ok';done(0x20103)
local open=io.open
io.open=function(path,how)
    if how=='w' and path:match('Aster%.txt$') then return nil end
    return open(path,how)
end
cmd('auto');run(3000);last('STOP');done(0x20103);io.open=open
-- Recovery after a failed restore persists across reload. No silent auto-start.
start(125,true);mode='blocked';cmd('stop');last('PENDING');check(mask==dim(125))
mode='ok';load();last('PENDING');cmd('auto');last('PENDING')
cmd('restore');check(mask==dim(125));gain();cmd('restore');done(125)
-- Simulate process loss in both states and after a switch back to the baseline.
for _,behind in ipairs({false,true}) do
    start(54321,behind);queue={};front=true;load();last('PENDING');cmd('restore');done(54321)
end
start(0,true);gain();run(750);check(mask==0);queue={};load();last('PENDING');cmd('restore');done(0)
start(13);i.server=8;cmd('stop');last('PENDING');check(mask==visible(13))
cmd('restore');last('No pending');i.server=6;cmd('restore');done(13)
start(17);p.id=777;cmd('stop');last('PENDING')
cmd('restore');last('No pending');p.id=9876;cmd('restore');done(17)
start(19);mask=21;lose();run(3000);last('PENDING');cmd('restore')
gain();cmd('restore');last('BLOCKED');last('1,2,5');check(mask==21)
mask=19;cmd('restore');done(19)
-- Zone transitions in both directions and recovery from a missed event.
for _,behind in ipairs({false,true}) do
    local want=behind and dim(22) or visible(22)
    start(22,behind)
    ev['outgoing chunk'](0x00D,nil,nil,true);check(mask==want)
    ev['outgoing chunk'](0x00D);done(22);run(6000);done(22)
    ev['incoming chunk'](0x00A,nil,nil,true);run(4000);done(22)
    ev['incoming chunk'](0x00A);run(1250);done(22);run(4500);check(mask==want)
    ev['outgoing chunk'](0x00D);done(22);ev['outgoing chunk'](0x00C);run(5000);check(mask==want)
    i.zone=i.zone+1;run(2000);done(22);run(5000);check(mask==want)
    ev.logout();done(22);ev.login();run(5000);done(22);gain()
end
start(0,true);ev.unload();run(2000);done(0);check(#queue==0)
start(262143);ev.unload();run(2000);done(262143);check(#queue==0)
check(shows>5 and applies>5 and restores>5,'coverage')
print('PASS lifecycle - two modes, old journals, identity, zone, unload, crash recovery, edit conflicts and failures')
