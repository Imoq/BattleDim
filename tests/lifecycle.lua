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
local function lastRecord(text)
    local tail
    for line in io.lines('data/6-9876-Aster.log') do tail=line end
    check(tail and tail:find(text,1,true),'missing log detail '..text)
end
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
local function cmd(...) ev['addon command'](...) end
local function lose() front=false;ev['lose focus']() end
local function gain() front=true;ev['gain focus']() end
local function done(x)
    check(mask==x and (read()=='' or read()=='clean'),'unclean')
end
local function visible(x) return x>=131072 and 131072 or 0 end
-- Hide effects from party and non-party players unless directed to us.
-- Sum the six independent native bits as an oracle for the production constant.
local function partial(x) return visible(x)+0x400+0x800+0x1000+0x4000+0x8000+0x10000 end
local function start(base,behind)
    mask,front=base,not behind
    cmd('high');check(msg[#msg-1]:find('Ready! Foreground: High | Background: Low',1,true),'start from local profile');run(2500)
    local target=behind and dim(base) or visible(base)
    check(mask==target,'not active')
    if target~=base then check(read():find('pending 050 ',1,true),'missing journal') end
end
local m={version='0.6.0',summary=function() return 'G2 S1 I1 P2' end,ms=function()return time end}
function m.focus()
    local w=signal or (front and 'self' or 'other')
    return w,w,changed
end
function m.probe()
    if mode=='no-build' then return nil,'other-build' end
    return mask,mode=='readonly' and 'read-only' or 'ready'
end
local menu,reads='effects',0
function m.menu() reads=reads+1;return menu end
local ids={58,60,62,63,64,200,59}
local original={[58]=0,[60]=51,[62]=10,[63]=0,[64]=2,[200]=1,[59]=1}
local fg={[58]=2,[60]=50,[62]=25,[63]=0,[64]=3,[200]=1,[59]=1}
local bg={[58]=1,[60]=25,[62]=0,[63]=1,[64]=0,[200]=0,[59]=0}
local med={[58]=0,[60]=38,[62]=13,[63]=0,[64]=3,[200]=0,[59]=0}
local low={[58]=1,[60]=25,[62]=0,[63]=1,[64]=0,[200]=0,[59]=0}
local live,visualWrites,fault={},0,nil
local function expect(t)
    for _,id in ipairs(ids) do check(live[id]==t[id],'value for '..id) end
end
for _,id in ipairs(ids) do live[id]=original[id] end
function m.visual(id)
    if fault=='probe' and id==60 then return nil,'wrong-range' end
    if fault=='weather-probe' and id==59 then return nil,'no-entry' end
    if fault=='blur-probe' and id==200 then return nil,'no-entry' end
    if live[id]==nil then fail('not whitelisted') end
    return live[id],'ready'
end
local function edit(id,base,before,desired,wantFront)
    local journal=read()
    local legacyReset=desired==original and id~=59 and (
        (id~=200 and journal:find('pending 030 6-9876-Aster ',1,true))
        or journal:find('pending 041 6-9876-Aster ',1,true))
    if p.id~=9876 or p.name~='Aster' or i.server~=6 or live[id]~=before
        or not (legacyReset or journal:find('pending 050 6-9876-Aster ',1,true)) then fail('visual ownership') end
    if desired~=original then
        if front~=wantFront or i.zoning
            or (i.menu_open and menu~='other') then fail('unsafe visual switch') end
        if fault=='weather-race' and id==59 then return nil,'focus-changed',0 end
        if fault=='race' and id==62 then return nil,'focus-changed',0 end
    end
    if live[id]==desired[id] or base~=original[id] then fail('wrong or redundant visual write') end
    live[id]=desired[id];visualWrites=visualWrites+1
    if id==59 and desired~=original and fault=='weather-write' then return nil,'readback-failed',1 end
    if id==200 and desired~=original and fault=='blur-write' then return nil,'readback-failed',1 end
    if id==62 and desired~=original then
        if fault=='readback' then return nil,'readback-failed',1 end
        if fault=='throw' then error('visual exception') end
    end
    return live[id],'ready'
end
function m.front(id,base,before) return edit(id,base,before,fg,true) end
function m.medium(id,base,before) return edit(id,base,before,med,true) end
function m.low(id,base,before) return edit(id,base,before,low,true) end
function m.back(id,base,before) return edit(id,base,before,bg,false) end
function m.bghigh(id,base,before) return edit(id,base,before,fg,false) end
function m.bgmedium(id,base,before) return edit(id,base,before,med,false) end
function m.reset(id,base,before) return edit(id,base,before,original) end
local function set(v,expected,wantFront,hide,selective)
    if front~=wantFront or (i.menu_open and menu~='other') or not i.logged_in or i.zoning
        or not (read():match('^pending 050 ') or (not selective and read():match('^pending 021 ')))
        or i.server~=6 or p.id~=9876 or mask~=expected then fail('unsafe application') end
    if mode=='race' then return nil,'focus-changed',0 end
    if mode=='refuse' then return nil,'value-conflict',0 end
    if not hide then shows=shows+1;mask=selective and partial(v) or visible(v)
    else applies=applies+1;mask=dim(v) end
    if mode=='throw' then error('setter exception') end
    if mode=='readback' then return nil,'readback-failed',1 end
    return mask,'ready'
end
function m.apply(v,expected) return set(v,expected,false,true) end
function m.hide(v,expected) return set(v,expected,true,true) end
function m.show(v,expected) return set(v,expected,true) end
function m.partial(v,expected) return set(v,expected,true,false,true) end
function m.bgshow(v,expected) return set(v,expected,false,false) end
function m.bgpartial(v,expected) return set(v,expected,false,false,true) end
function m.restore(v,expected)
    if p.id~=9876 or p.name~='Aster' or i.server~=6 then fail('restored into wrong client') end
    if mode=='blocked' then return nil,'cannot restore',0 end
    if mask~=expected or (mask~=dim(v) and mask~=visible(v) and mask~=partial(v)) then fail('restore conflict') end
    restores=restores+1;mask=v
    return mask,'ready'
end
package.loaded._battledim060=m
local sent,discovery={},{}
local function send(w)
    local out=w:match('^BattleDim:2:') and discovery or sent
    out[#out+1]=w
end
windower={addon_path='./',send_ipc_message=send,has_focus=function()return front end,
    ffxi={get_info=function()return i end,get_player=function()return p end},
    add_to_chat=function(route,s)
        if route~=1 or s:sub(1,2)~=string.char(31,6) or not s:find('] '..string.char(31,36),1,true)
            or s:sub(-2)~=string.char(30,1) then fail('local chat routing or colors') end
        if s:find('0[xX]%x+') or s:find('G%d+ S%d+ I%d+ P%d+') then fail('diagnostic code in chat') end
        msg[#msg+1]=s
    end,register_event=function(k,f) ev[k]=f end}
coroutine.schedule=function(f,s)
    if mode=='timer' then error('no scheduler') end
    queue[#queue+1]={at=time+1000*s,fn=f}
end
local function load()
    _addon={};ev={};dofile('BattleDim.lua');ev.load()
end
-- Cancel the pending load for the tests that deliberately start idle.
local function loadIdle()
    load();cmd('stop')
end
loadIdle();last('Idle.');lastRecord('READY 0x0002A [G2 S1 I1 P2]');lose();run(3000);gain();done(42)
mode='no-build';cmd('high');last('BLOCKED')
mode='readonly';cmd('high');last('BLOCKED')
mode='ok';i.logged_in=false;cmd('high');last('Wait for login');i.logged_in=true
for _,s in ipairs({'pending 020 6-777-Other 42 131070','pending 020 6-9876-Aster 42 131071',
                    'pending 021 6-9876-Aster 42 0 131071','pending 021 6-9876-Aster 42 0 131070 junk'}) do
    write(s);cmd('high');last('BLOCKED');cmd('restore');last('BLOCKED')
end
-- Recognize old recovery records, but never use foreground as a valid
-- old temporary value. Version 0.2.0 could only apply the background mask.
write('pending 020 6-9876-Aster 42 131070')
mask=0;cmd('restore');last('BLOCKED');check(mask==0)
mask=131070;cmd('restore');done(42)
cmd('high');cmd('stop');lose();run(2500);gain();done(42);check(applies==0 and shows==0)
cmd('focus');run(1000);done(42);lose();run(2500);last('FOCUS stable');gain();done(42)
cmd('test');run(1000);done(42);lose();run(2500);gain();done(42);lose();run(2500);done(42);gain()
-- No timer expiration, no edits with an unknown foreground or in Effects.
signal='unknown';cmd('high');run(2500);done(42);lose();run(3000);done(42)
signal=nil;changed=1;run(3000);done(42)
changed=0;i.menu_open=true;run(3500);done(42)
i.menu_open=false;i.chat_open=true;run(3500);check(mask==dim(42),'chat is allowed')
i.chat_open=false;run(2500);check(mask==dim(42))
front=true;run(750);check(mask==visible(42))
cmd('status');last('Foreground: High | Background: Low');lastRecord('original 0x0002A')
lose();run(500);gain();run(2500);check(mask==0);cmd('stop');done(42)
-- The open Effects editor holds either direction. Moving directly from
-- Effects to another menu must release it, even while the chat box is open.
start(42,true);i.menu_open=true;gain();run(5000);check(mask==dim(42))
cmd('status');last('WAITING (effects)');menu='other';run(750);check(mask==0)
i.chat_open=true;lose();run(3500);check(mask==dim(42))
gain();run(500);check(mask==0)
menu='effects';lose();run(2000);check(mask==0)
i.menu_open=false;i.chat_open=false;run(2000);check(mask==dim(42))
cmd('stop');gain();done(42)
-- Resolve only on demand. No native menu polling for idle clients.
start(42);local count=reads
run(6000);check(reads==count)
lose();run(3000);check(mask==dim(42) and reads==count)
i.menu_open=true;menu='unknown';gain();run(2000);check(mask==dim(42))
cmd('status');last('WAITING (menu-unknown)')
menu='other';run(1000);check(mask==0)
count=reads;run(6000);check(reads==count)
cmd('stop');done(42);menu='effects';i.menu_open=false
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
local _,begins=excerpt:gsub('WAIT target=BACKGROUND reason=effects\n','')
local _,ends=excerpt:gsub('WAIT_END target=BACKGROUND reason=effects elapsed_ms=2750 outcome=focus%-returned','')
check(begins==2 and ends==2,'each focus loss gets one bounded wait')
offset=#diagnostics()
lose();run(1000);menu='unknown';i.chat_open=true;run(1000)
i.menu_open=nil;run(1000)
check(applies+shows==initial,'unknown menu blocks writes')
i.menu_open=false;run(500);check(mask==0,'background settle time')
run(2000);check(mask==dim(42),'resume even in chat')
menu='effects';i.menu_open=true;gain();run(1500);cmd('stop');done(42)
excerpt=diagnostics():sub(offset+1)
check(excerpt:find('reason=effects elapsed_ms=1000 outcome=reason%-changed'),'effects to unknown')
check(excerpt:find('reason=menu%-unknown elapsed_ms=2000 outcome=cleared'),'unknown to eligible')
check(excerpt:find('WAIT_END target=FOREGROUND reason=effects elapsed_ms=1500 outcome=manual'),'stop while waiting')
i.menu_open=false;i.chat_open=false
-- Recheck immediately after the journal update. A newly opened editor must
-- veto a switch, even if focus and the previous value have not changed.
start(42,true);i.menu_open=true;menu='other'
local originalMenu=m.menu
local queries=0
m.menu=function()
    queries=queries+1
    if queries>=3 then menu='effects' end
    return menu
end
gain();run(2000);check(mask==dim(42) and queries>=3,'late editor')
m.menu=originalMenu;menu='other';run(1000);check(mask==0)
cmd('stop');done(42)
offset=#diagnostics();initial=applies+shows
cmd('menus');run(1000);menu='effects';run(1000);i.menu_open=false;run(29000)
excerpt=diagnostics():sub(offset+1)
check(excerpt:find('open/chat/class=true/false/other',1,true))
check(excerpt:find('open/chat/class=true/false/effects',1,true))
check(excerpt:find('MENU WATCH ended',1,true) and #queue==0)
check(applies+shows==initial,'watch cannot write');done(42)
print('PASS focused Effects hold, chat, action menus, unknown, late UI change and read-only menu watch')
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
    mode=why;cmd('high');run(2000);done(0x20103);last('STOP')
    mode='ok';start(0x20103,true);mode=why;gain();run(2000);done(0x20103);last('STOP')
end
mode='race';cmd('high');run(2000);check(mask==0x20103)
mode='ok';run(3000);check(mask==0x20000);lose();run(3000);check(mask==0x3fffe)
cmd('stop');done(0x20103);gain()
mode='timer';cmd('high');last('STOP');mode='ok';done(0x20103)
local open=io.open
io.open=function(path,how)
    if how=='w' and path:match('Aster%.txt$') then return nil end
    return open(path,how)
end
cmd('high');run(3000);last('STOP');done(0x20103);io.open=open
-- Cancelling startup leaves pending recovery accessible to manual restore.
start(125,true);mode='blocked';cmd('stop');last('PENDING');check(mask==dim(125))
mode='ok';loadIdle();last('PENDING');cmd('high');last('PENDING')
cmd('restore');check(mask==dim(125));gain()
i.menu_open=true;menu='effects';cmd('restore');check(mask==dim(125));last('Close Effects')
menu='unknown';cmd('restore');check(mask==dim(125))
menu='other';cmd('restore');done(125);i.menu_open=false;menu='effects'
-- Simulate process loss in both states and after a switch back to the baseline.
for _,behind in ipairs({false,true}) do
    start(54321,behind);queue={};front=true;loadIdle();last('PENDING');cmd('restore');done(54321)
end
start(0,true);gain();run(750);check(mask==0);queue={};loadIdle();last('PENDING');cmd('restore');done(0)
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
    ev.logout();done(22);ev.login();cmd('stop');run(5000);done(22);gain()
end
start(0,true);ev.unload();run(2000);done(0);check(#queue==0)
start(262143);ev.unload();run(2000);done(262143);check(#queue==0)
check(shows>5 and applies>5 and restores>5,'coverage')
print('PASS lifecycle - two modes, old journals, identity, zone, unload, crash recovery, edit conflicts and failures')
-- AUTO must set the visual options even when the Effects mask is already correct.
expect(original)
local writes=visualWrites
start(0);expect(fg);local saved=read()
cmd('status');last('shadow=High models=50 clip=25 steps=On motion=3 blur=On weather=On')
check(saved=='pending 050 6-9876-Aster 0 0 131070 0 51 10 0 2 1 1','full snapshot')
run(5000);check(visualWrites==writes+4,'only changed values')
for _,editor in ipairs({'misc','misc2'}) do
    i.menu_open=true;menu=editor;lose();run(3000);expect(fg)
    cmd('status');last('WAITING ('..editor..')')
    i.menu_open=false;run(2500);expect(bg)
    cmd('status');last('shadow=Off models=25 clip=0 steps=Off motion=0 blur=Off weather=Off')
    i.menu_open=true;gain();run(1500);expect(bg)
    i.menu_open=false;run(1000);expect(fg)
end
menu='effects';cmd('stop');expect(original);done(0)
writes=visualWrites
cmd('test');lose();run(3000);gain();done(0)
check(visualWrites==writes,'one-shot test stays Effects only')
fault='probe';cmd('high');last('BLOCKED');done(0);expect(original)
for _,why in ipairs({'readback','throw'}) do
    fault=why;cmd('high');run(3000);last('STOP');done(0);expect(original)
end
fault='race';cmd('high');run(2500)
check(live[58]==2 and live[60]==50 and live[62]==10,'partial focus change')
fault=nil;lose();run(2500);expect(bg);gain();run(1000);expect(fg);cmd('stop');done(0);expect(original)
-- Crash between two setters followed by manual recovery.
start(0,true);queue={};live[58]=2;live[60]=51;front=true;loadIdle();last('PENDING')
cmd('restore');done(0);expect(original)
start(12,true);live[60]=34;run(3000);last('PENDING')
check(mask==12 and live[58]==0 and live[60]==34 and live[64]==2,'external edit preserved')
gain();cmd('restore');last('BLOCKED');live[60]=51;cmd('restore');done(12);expect(original)
for _,bad in ipairs({saved..' junk',saved:sub(1,-2)..'2',saved:sub(1,-2)..'-1',saved:gsub(' 51 ',' 52 '),saved:gsub('Aster','Other'),saved:sub(1,-3)}) do
    write(bad);cmd('high');last('BLOCKED');cmd('restore');last('BLOCKED');expect(original)
end
write('clean')
print('PASS visual profiles, focused menus, conflicts, partial writes, interrupted focus, recovery and unchanged masks')
-- One initial snapshot across local, IPC, focus, menu and zone changes.
do
    local function receive(s) ev['ipc message']('BattleDim:1:'..s) end
    mask,front=42,true
    sent={}
    receive('low');run(1000);done(42);expect(original)
    cmd('medium');run(1000);expect(med);check(mask==partial(42) and sent[1]=='BattleDim:1:medium')
    local note1=read()
    local before=visualWrites
    cmd('medium');receive('medium');ev['addon command']('low','extra');run(1000)
    check(visualWrites==before and #sent==2,'duplicate writes or broadcast')
    i.menu_open,menu=true,'misc'
    receive('low');run(3000);expect(med);check(mask==partial(42),'premature low')
    i.menu_open=false;run(1000);expect(low);check(mask==dim(42))
    before=visualWrites
    lose();run(2500);gain();run(500);check(visualWrites==before,'low did redundant work')
    receive('high');run(500);expect(fg);check(mask==0)
    receive('medium');run(500);expect(med);check(mask==partial(42) and #sent==2 and read()==note1)
    ev['outgoing chunk'](0x00D);done(42);expect(original)
    receive('low');ev['zone change'](i.zone);run(3500);expect(low)
    check(mask==dim(42) and read()==note1,'level during zone')
    cmd('stop');receive('medium');run(1000);done(42);expect(original)
    local send=windower.send_ipc_message
    windower.send_ipc_message=function() error('offline') end
    cmd('low');last('IPC failed');run(1000);expect(low)
    windower.send_ipc_message=send
    cmd('medium');run(1000);expect(med);check(mask==partial(42))
    queue={};loadIdle();last('PENDING');cmd('restore');done(42);expect(original)
    print('PASS 041 IPC, duplicate broadcasts, deferred menu, focus, zoning, offline fallback and medium recovery')
end
-- Keep camera choice and the live blur original across focus, crashes
-- and a menu hold. Exercise both values of the new setting.
do
    for _,blur in ipairs({0,1}) do
        original[200],live[200]=blur,blur
        for _,base in ipairs({42,0x2002A}) do
            start(base);expect(fg)
            i.menu_open,menu=true,'effects'
            cmd('medium');run(1500);expect(fg);check(mask==visible(base))
            i.menu_open=false;run(1000);expect(med);check(mask==partial(base))
            lose();run(2500);expect(bg);check(mask==dim(base))
            gain();run(1000);expect(med);check(mask==partial(base))
            local pending=read()
            check(pending:sub(-4)==' '..blur..' '..original[59],'saved blur preference')
            queue={};loadIdle();last('PENDING')
            mask=partial(base)+1;cmd('restore');last('BLOCKED');expect(med)
            check(read()==pending and mask==partial(base)+1,'foreign mask overwritten')
            mask=partial(base);cmd('restore');done(base);expect(original)
        end
    end
    -- Blur is read before any edit. If its write fails, restore all
    -- previous fields and the medium mask together.
    fault='blur-probe';cmd('high');last('BLOCKED');done(0x2002A);expect(original)
    fault=nil;live[200]=2;cmd('high');last('BLOCKED');done(0x2002A)
    live[200]=original[200];fault='blur-write'
    cmd('medium');run(2000);last('STOP');done(0x2002A);expect(original);fault=nil
    start(42);live[200]=0;run(3000);last('PENDING')
    check(mask==42 and live[200]==0,'external blur edit overwritten')
    live[200]=1;cmd('restore');done(42);expect(original)

    -- Old journals have no authority over a newly introduced temporary
    -- mask. A legitimate 030 reset restores its five values only.
    local legacy='pending 030 6-9876-Aster 42 0 131070 0 51 10 0 2'
    for _,entry in ipairs({'pending 020 6-9876-Aster 42 131070',
                            'pending 021 6-9876-Aster 42 0 131070',legacy}) do
        write(entry);mask=partial(42);cmd('restore');last('BLOCKED')
        check(mask==partial(42) and read()==entry,'old record accepted new temporary mask')
    end
    for _,blur in ipairs({0,1}) do
        original[200],live[200]=blur,blur
        write(legacy);mask=dim(42)
        for _,id in ipairs(ids) do if id~=200 and id~=59 then live[id]=bg[id] end end
        cmd('restore');done(42);expect(original)
    end
    print('PASS partial mask, camera, blur, last setter failure, foreign edits and legacy 030 restore')
end
-- Keep one baseline while changing the two sides independently. A received
-- command must neither broadcast again nor reactivate an idle client.
do
    local function receive(level) ev['ipc message']('BattleDim:1:bg:'..level) end
    local function total() return visualWrites+shows+applies+restores end
    local base=0x2002A
    local count=#sent
    front,mask=true,base
    receive('high');cmd('bg');cmd('bg','high','extra');cmd('bg','restore');run(2500)
    check(#sent==count,'invalid background command broadcast');done(base);expect(original)
    cmd('bg','EFFECTS');run(2500)
    check(mask==visible(base) and #sent==count+1 and sent[#sent]=='BattleDim:1:bg:effects')
    expect(fg);cmd('status');last('Foreground: High | Background: Effects only')
    local saved=read()
    local pos=#diagnostics()
    lose();run(2500);expect(bg);check(mask==visible(base))
    local log=diagnostics():sub(pos+1)
    check(log:find('BACKGROUND verified 0x20000',1,true) and log:find('level=high bg=effects',1,true),
        'background effects verification missing')
    local n=total()
    receive('effects');run(3000);check(total()==n,'duplicate command rewrote settings')
    receive('low');run(2500);expect(bg)
    check(mask==dim(base) and total()==n+1,'effects comparison must change only the mask')
    receive('effects');run(2500);expect(bg)
    check(mask==visible(base) and total()==n+2,'reverse effects comparison changed other settings')
    i.menu_open,menu=true,'misc2'
    receive('high');run(2500);receive('medium');run(2500)
    cmd('status');last('WAITING (misc2)');expect(bg);check(total()==n+2)
    i.menu_open=false;run(2500);expect(med);check(mask==partial(base))
    cmd('status');last('Foreground: High | Background: Medium')
    check(#sent==count+1 and read()==saved,'IPC echo or journal rewrite')
    gain();run(1000);expect(fg);check(mask==visible(base))
    cmd('medium');run(1000);expect(med)
    n=total();lose();run(2500);expect(med)
    check(total()==n,'identical profiles on a switch')
    receive('high');run(2500);expect(fg)
    check(mask==visible(base) and read()==saved)
    check(diagnostics():sub(pos+1):find('level=medium bg=high source=ipc scope=background',1,true))
    ev['outgoing chunk'](0x00D);done(base);expect(original)
    ev['incoming chunk'](0x00A);run(5000);expect(fg);check(mask==visible(base))
    gain();run(1000);expect(med);check(mask==partial(base))
    cmd('low');run(1000);cmd('status');last('Foreground: Low | Background: Low')
    cmd('bg','high');run(1000);expect(low);lose();run(2500);expect(fg)
    ev['ipc message']('BattleDim:1:low');run(2500)
    expect(bg);check(mask==dim(base) and read()==saved,'second low did not clear background override')
    receive('medium');run(2500);expect(med)
    queue={};front=true;loadIdle();last('PENDING');cmd('restore');done(base);expect(original)
    start(base,true);expect(bg);cmd('status');last('Foreground: High | Background: Low')
    fault='blur-write';receive('high');run(2500);last('STOP');fault=nil;done(base);expect(original)
    gain();cmd('test');n=#sent;cmd('bg','high');receive('medium');run(1000)
    lose();run(2500);expect(original);check(mask==dim(base) and #sent==n,'diagnostic overridden')
    gain();done(base);expect(original)
    print('PASS 042 independent backgrounds, Effects-only comparison, IPC, menu, zones, emergency low and recovery')
end
-- An ordinary install has no startup file. No client command is needed.
do
    local function legacy()
        local lines,broadcasts,timers=#msg,#sent,#queue
        cmd('auto')
        check(#msg==lines and #sent==broadcasts and #queue==timers,'legacy command had side effects')
    end
    mask,front,i.logged_in=42,true,true
    check(not io.open('data/autostart.txt','r'),'expected a fresh install')
    load();run(4000);done(42);expect(original)
    cmd('status');last('STARTING');run(3000)
    check(mask==0,'fresh load did not apply High');expect(fg)
    lose();run(2500);expect(bg);check(mask==dim(42),'fresh background')
    cmd('bg','medium');run(2000);expect(med)
    legacy();run(2000);expect(med);cmd('status');last('Foreground: High | Background: Medium')
    cmd('stop');done(42);expect(original);legacy()
    ev['ipc message']('BattleDim:1:low');ev['zone change'](i.zone)
    run(7500);done(42);expect(original);ev.unload()
    load();run(4000);legacy();cmd('stop');legacy();run(7000)
    done(42);expect(original);ev.unload()
    load();legacy();ev['ipc message']('BattleDim:1:bg:effects');legacy()
    run(4000);done(42);expect(original);run(3500)
    cmd('status');last('Foreground: High | Background: Effects only');expect(bg);check(mask==0,'legacy command changed startup')
    ev.unload();done(42);expect(original)
    print('PASS 043 fresh load, status, delayed profiles, legacy no-op, stop and unload')
end
local function journal(v)
    return ('pending 021 6-9876-Aster %d %d %d'):format(v,visible(v),dim(v))
end
local function logout_request(kind,injected,blocked)
    local chunk=string.rep('\0',6)..string.char(kind)..'\0'
    ev['outgoing chunk'](0x0e7,chunk,chunk,injected,blocked)
end
-- Pending local autostart accepts both choices without starting a second
-- session. Stopping or reloading drops the temporary background choice.
do
    mask,front,i.logged_in=42,false,true
    load()
    ev['ipc message']('BattleDim:1:bg:medium')
    ev['ipc message']('BattleDim:1:high')
    run(8000);expect(med);check(mask==partial(42),'background choice lost at startup')
    cmd('status');last('Foreground: High | Background: Medium')
    ev.unload();done(42);expect(original)
    load();cmd('bg','high');cmd('low');run(8000)
    cmd('status');last('Foreground: Low | Background: Low');expect(bg);check(mask==dim(42))
    cmd('stop');done(42);expect(original)
    cmd('bg','effects');run(2000)
    cmd('status');last('Foreground: High | Background: Effects only');expect(bg);check(mask==visible(42))
    ev.unload();done(42);expect(original)
    print('PASS 042 pending startup, emergency reset, local effects start and unload')
end
mask=42;front=false;i.logged_in=false
load();run(6000);done(42)
ev.login('Aster');run(5000);done(42)
i.logged_in=true;i.zoning=true;run(2000);done(42)
i.zoning=false;run(1000);done(42);i.zone=i.zone+1;run(1000);done(42)
run(3500);check(mask==dim(42),'delayed background login')
logout_request(3,true,false);logout_request(1,false,true);logout_request(0,false,false)
run(3000);check(mask==dim(42),'ignored logout')
logout_request(3,false,false);done(42);last('STOP (shutdown request)')
ev.logout();run(3000);done(42)
ev.login('Aster');run(4000);cmd('stop');run(8000);done(42)
ev.login('Other');run(9000);done(42);ev.logout();run(3000);done(42)
ev.login('Aster');run(3000);ev.unload();run(6000);done(42)
for _,base in ipairs({0,0x20001,0x3ffff,42}) do
    for _,current in ipairs({base,visible(base),dim(base)}) do
        for _,fg in ipairs({true,false}) do
            mask,front=current,fg
            write(journal(base));load();cmd('auto');run(4000)
            check(mask==current and read()==journal(base),'baseline before stability')
            run(4500);check(mask==(fg and visible(base) or dim(base)) and read()==journal(base):gsub('021','050',1)..' 0 51 10 0 2 1 1','auto resume')
            cmd('status');lastRecord(('original 0x%05X'):format(base))
            logout_request(1,false,false);done(base)
            ev.logout();run(3000);done(base)
        end
    end
end
for _,bad in ipairs({'pending 021 6-7777-Other 42 0 131070','pending 020 6-9876-Aster 42 131070','pending 021 6-9876-Aster 42 0 131071',journal(42)}) do
    write(bad);mask=27;load();run(9000)
    check(mask==27 and read()==bad,'do not override conflict')
    ev.unload();run(2500)
end
write('clean');mask=14;front=true;load();run(8000);check(mask==0,'autostart at load')
ev.logout();run(3000);done(14);ev.login('Aster');run(7500);check(mask==0,'second login')
ev.unload();run(2000);done(14)
print('PASS 0.6.0 - login, cancellation, 24 journal resumes, invalid/foreign snapshots, relogin, early stop')
mask=0;front=false;load();run(8500);expect(bg);queue={};front=true
load();run(8500);expect(fg);check(read()==saved,'resume preserves originals')
ev.unload();expect(original);done(0)
-- The 030 snapshot has only five visual values. Its replacement must
-- capture blur and weather before the first 050 edit, including a stored zero.
for _,blur in ipairs({0,1}) do
    original[200],live[200]=blur,blur
    local legacy=journal(42):gsub('021','030',1)..' 0 51 10 0 2'
    for _,id in ipairs(ids) do if id~=200 and id~=59 then live[id]=bg[id] end end
    write(legacy);mask=dim(42);front=true;load();run(8500);expect(fg)
    local upgraded=legacy:gsub('030','050',1)..' '..blur..' '..original[59]
    check(mask==visible(42) and read()==upgraded,'legacy blur capture')
    cmd('medium');run(1000);expect(med);check(mask==partial(42))
    queue={};load();run(8500);expect(fg)
    check(mask==visible(42) and read()==upgraded,'auto resume from medium')
    ev.unload();run(2000);done(42);expect(original)
end
print('PASS 030 migration, 050 login recovery, medium interruption and original preferences including 51 models')

-- Old opt-in files no longer control activation. Do not edit user files.
for _,v in ipairs({'auto','off'}) do
    local cfg=assert(io.open('data/autostart.txt','w'));cfg:write(v..'\n');cfg:close()
    mask,front=42,true
    load();run(7500);check(mask==0,'old configuration blocked startup');expect(fg)
    ev.unload();done(42);expect(original)
    local f=assert(io.open('data/autostart.txt','r'));check(f:read('*l')==v);f:close()
end
print('PASS 043 stale startup preferences ignored and unchanged')

-- Startup preferences are installation-wide. Only an explicit save or
-- reset can write the file. A reply is data for one pending load, not a
-- live profile command. The two sides can also change during that load.
do
    local cfg='data/defaults.txt'
    local function contents()
        local f=io.open(cfg,'r')
        if not f then return nil end
        local s=f:read('*a');f:close();return s
    end
    local function begin()
        local n=#discovery
        queue={};load();run(4000)
        check(#discovery==n+1,'wrong number of startup requests')
        return assert(discovery[#discovery]:match('^BattleDim:2:ask:(%d+%-%d+%-%d+)$'))
    end
    local function ipc(s) ev['ipc message']('BattleDim:2:'..s) end
    local function reply(id,pair) ipc('state:'..id..':'..pair) end
    local function pair(f,b)
        run(3000);cmd('status');last('Foreground: '..f..' | Background: '..b)
    end
    local function finish() ev.unload();done(42);expect(original) end
    mask,front=42,true
    begin();cmd('defaults','save');last('Wait for an active')
    pair('High','Low')
    cmd('defaults');last('Startup: Foreground: High | Background: Low')
    cmd('defaults','save','bad');cmd('defaults','invalid')
    check(not contents(),'unexpected defaults file')
    cmd('medium');cmd('bg','effects');pair('Medium','Effects only')
    local n,d,j=#sent,#discovery,read()
    cmd('defaults','save');last('Startup saved')
    check(contents()=='profiles 1 medium effects\n' and read()==j and #sent==n and #discovery==d)
    ipc('ask:bad');ipc('ask:1-2-3:low');ipc('state:1-2-3:low:low')
    check(#discovery==d,'malformed startup message or unsolicited state')
    ipc('ask:1-2-3')
    check(discovery[d+1]=='BattleDim:2:state:1-2-3:medium:effects')
    cmd('stop');ipc('ask:1-2-3');cmd('defaults','save');last('Wait for an active')
    check(#discovery==d+1 and #sent==n,'stopped client replied')
    finish()
    local old=begin()
    reply(old,'effects:high');reply(old,'low:bogus');reply(old,'low:low:low')
    reply('9-8-7','low:low');pair('Medium','Effects only');expect(med)
    reply(old,'low:low');pair('Medium','Effects only');finish()
    local id=begin()
    reply(id,'high:high');reply(id,'low:low');pair('Low','Low');expect(bg)
    check(contents()=='profiles 1 medium effects\n','emergency became a default');finish()
    id=begin()
    reply(id,'low:low');reply(id,'high:medium');reply(id,'high:medium')
    pair('High','Medium');expect(fg);finish()
    id=begin()
    ev['ipc message']('BattleDim:1:bg:effects')
    reply(id,'low:low');pair('Low','Effects only');finish()
    id=begin()
    cmd('medium');reply(id,'high:high');pair('Medium','High');finish()
    id=begin()
    cmd('low');reply(id,'high:high');pair('Low','Low');finish()
    id=begin();reply(id,'low:low');i.zoning=true;run(1000)
    i.zoning=false;run(1000);check(discovery[#discovery]~='BattleDim:2:ask:'..id)
    reply(id,'low:low');pair('Medium','Effects only');finish()
    windower.send_ipc_message=function() error('offline') end
    load();run(4000);pair('Medium','Effects only');finish()
    windower.send_ipc_message=send
    local f=assert(io.open(cfg,'w'));f:write('profiles 1 high high\nextra\n');f:close()
    begin();pair('High','Low');cmd('defaults');last('Fallback')
    local before,open=contents(),io.open
    io.open=function(path,mode)
        if path=='./'..cfg and mode=='w' then return nil,'read only',13 end
        return open(path,mode)
    end
    cmd('defaults','save');last('Cannot save');io.open=open
    check(contents()==before,'invalid defaults overwritten')
    cmd('low');pair('Low','Low')
    cmd('defaults','reset');last('Startup reset')
    check(contents()=='profiles 1 high low\n')
    pair('Low','Low');finish()
    begin();pair('High','Low');finish()
    print('PASS 091 explicit defaults, active peers, late replies, concurrent commands, zone interruption, malformed data and file or IPC errors')
end

-- Weather is the seventh visual. Both original values must survive an
-- interruption, including when upgrading the six-value journal from 0.4.3.
do
    local base=42
    local function expectWeather(t,weather)
        for _,id in ipairs(ids) do
            check(live[id]==(id==59 and weather or t[id]),'weather affected '..id)
        end
    end
    for _,value in ipairs({0,1}) do
        original[59],live[59]=value,value
        mask,front=base,true
        local old=journal(base):gsub('021','041',1)..' 0 51 10 0 2 1'
        local new=old:gsub('041','050',1)..' '..value
        for _,id in ipairs(ids) do if id~=59 then live[id]=med[id] end end
        mask=partial(base);write(old)
        loadIdle();last('PENDING');cmd('restore');done(base);expect(original)
        for _,id in ipairs(ids) do if id~=59 then live[id]=med[id] end end
        mask=partial(base);write(old)
        load();run(8000);expect(fg);check(read()==new,'041 migration')
        cmd('weather','off');expectWeather(fg,0)
        queue={};load();run(8000);expect(fg);check(read()==new,'temporary override survived login')
        ev.unload();run(1500);done(base);expect(original)

        start(base)
        local n,before,logpos=#sent,visualWrites,#diagnostics()
        cmd('weather');expectWeather(fg,0)
        cmd('status');last('weather=Off')
        check(mask==visible(base) and read()==new and visualWrites==before+1,'not a weather-only change')
        cmd('weather','OFF');cmd('weather','bad');cmd('weather','on','extra');run(3000)
        check(visualWrites==before+1 and #sent==n,'redundant or malformed shortcut')
        cmd('weather');expect(fg);cmd('weather','off');cmd('weather','on');expect(fg)
        check(diagnostics():sub(logpos+1):find('weather=0',1,true),'weather missing from log')
        cmd('weather');lose();gain();run(750);expect(fg)
        cmd('weather');lose();run(2500);expect(bg)
        cmd('weather','on');run(500);expect(bg)
        gain();run(1000);expect(fg)
        cmd('weather');front=false;run(3000);expect(bg);front=true;run(750);expect(fg)
        cmd('weather');ev['zone change'](i.zone);done(base);expect(original)
        run(3250);expect(fg)
        cmd('weather','off');ev['ipc message']('BattleDim:1:bg:high');expectWeather(fg,0)
        lose();run(2500);expect(fg);gain();run(750);expect(fg)
        cmd('weather');ev['ipc message']('BattleDim:1:high');expect(fg)
        ev['ipc message']('BattleDim:1:medium');expect(med)
        cmd('weather','on');expectWeather(med,1);check(mask==partial(base))
        ev['ipc message']('BattleDim:1:low');expect(low)
        check(#sent==n,'weather IPC or profile echo')
        cmd('high');expect(fg)
        i.menu_open,menu=true,'misc';cmd('weather','off');run(1500);expect(fg)
        i.menu_open=false;run(750);expect(fg)
        cmd('weather','off');ev.unload();run(1000);expect(original);done(base)
        cmd('weather');run(1000);expect(original);done(base)
    end
    -- Reject corrupt old/new snapshots. Do not accidentally give a 041
    -- recovery authority over weather.
    local old=journal(42):gsub('021','041',1)..' 0 51 10 0 2 1'
    for _,bad in ipairs({old..' 0',old:gsub('041','050',1),old:gsub('041','050',1)..' 2'}) do
        write(bad);cmd('restore');last('BLOCKED');check(read()==bad);expect(original)
    end
    write('clean')
    fault='weather-probe';cmd('high');last('BLOCKED');done(42);expect(original)
    fault='weather-write';cmd('low');run(2500);last('STOP');expect(original);done(42)
    fault='weather-race';cmd('low');run(2500);expectWeather(low,1)
    fault=nil;gain();run(1000);expect(low);cmd('stop');done(42);expect(original)
    print('PASS 050 weather profiles, local toggle, focus and zone reset, no IPC, 041 migration, conflicts and recovery')
end

-- The sound faders are optional, local and profile-independent. These
-- fixtures guard against scheduled sound access while the HUD is off.
do
    local levels={[9]=87,[10]=61}
    local written,probes,issue=0,0,nil
    local function file(id)
        return 'data/6-9876-Aster.'..(id==9 and 'effects' or 'music')..'.txt'
    end
    local function line(id)
        local f=io.open(file(id),'r')
        if not f then return 'clean' end
        local v=f:read('*l'); f:close();return v
    end
    local function put(id,s)
        local f=assert(io.open(file(id),'w'));assert(f:write(s..'\n'));assert(f:close())
    end
    local function mix(music,effects)
        check(levels[10]==music and levels[9]==effects,'music '..levels[10]..' effects '..levels[9])
    end
    function m.volume(id)
        probes=probes+1
        if issue=='no-audio' then return nil,'wrong-range' end
        if id~=9 and id~=10 then fail('unrecognized audio channel') end
        return levels[id],'ready'
    end
    local function fader(id,before,target,reset)
        if p.id~=9876 or i.server~=6 or p.name~='Aster' or levels[id]~=before or before==target or
            target<0 or target>100 or target%1~=0 or not line(id):match('^audio 060 6%-9876%-Aster ') then
            fail('wrong audio target, owner or missing marker')
        end
        if not reset and (not front or i.zoning or i.menu_open) then fail('unsafe audio application') end
        if issue=='switch' or (issue=='effects-switch' and id==9) then return nil,'focus-changed',0 end
        if issue=='reset-blocked' and reset then return nil,'value-conflict',0 end
        levels[id]=target;written=written+1
        if issue=='readback' or (issue=='effects-readback' and id==9 and target==0) then
            return nil,'readback-failed',1
        end
        return target,'ready'
    end
    function m.setvolume(...) return fader(...) end
    function m.resetvolume(id,before,target) return fader(id,before,target,true) end

    mask,front=42,true
    load();run(8000);expect(fg)
    check(probes==0 and written==0,'audio access on load')
    local n,v=#sent,visualWrites
    cmd('audio');last('music 61% | effects 87%');lastRecord('AUDIO music 61% / effects 87% (local)')
    cmd('music');last('music 61%')
    cmd('effects');last('effects 87%')
    for _,bad in ipairs({'','101','-1','1.5','0.0','1e1','100%','-0','+4','false','9000',' 7','0x5'}) do
        cmd('effects',bad);last('Use //bdim effects')
    end
    cmd('audio','50');cmd('audio','off');cmd('effects','50','more');cmd('music','reset','extra')
    cmd('music','61');cmd('effects','on');check(written==0 and #sent==n)
    cmd('effects','50');last('Effects: 50%');lastRecord('87% -> 50% verified');mix(61,50)
    cmd('music','35');cmd('music','OFF');mix(0,50)
    cmd('music','0');cmd('music','on');mix(35,50)
    check(written==4 and #sent==n and visualWrites==v,'channel isolation or redundant write')
    local readsBefore=probes
    run(10000);lose();run(3000);expect(bg)
    cmd('music','10');cmd('audio','reset');mix(35,50)
    gain();run(2500);expect(fg)
    ev['ipc message']('BattleDim:1:low');run(2500);expect(low)
    ev['ipc message']('BattleDim:1:music:100');ev['ipc message']('BattleDim:1:effects:off')
    ev['ipc message']('BattleDim:1:high');run(1500);expect(fg)
    cmd('weather','off');cmd('weather','on');mix(35,50)
    check(written==4 and probes==readsBefore and #sent==n,'audio accessed by focus, IPC, weather or timer')
    cmd('music','reset');mix(61,50);check(line(10)=='clean')
    cmd('audio','reset');mix(61,87);check(line(9)=='clean')
    check(written==6 and #sent==n)
    cmd('effects','off');cmd('effects','on');mix(61,87)
    cmd('music','100');cmd('effects','0');mix(100,0)
    -- Never fight a menu edit or cross channels during partial recovery.
    levels[9]=28;cmd('effects','80');last('changed externally');mix(100,28)
    cmd('audio','reset');mix(61,28)
    levels[10]=0;cmd('music','on');last('No previous nonzero');mix(0,28)
    cmd('music','11');cmd('music','off');cmd('music','on');mix(11,28)
    cmd('effects','34');lose();run(3000);ev.unload();mix(0,28);done(42)
    check(line(9)=='clean' and line(10)=='clean')
    front=true;load();run(8000)
    i.menu_open=true;menu='gameplay';cmd('effects','off');mix(0,28)
    i.menu_open=false
    issue='switch';cmd('music','10');mix(0,28);check(line(10)=='clean')
    issue='no-audio';cmd('music','50');last('Audio unavailable');run(3000);expect(fg)
    issue=nil;cmd('effects','31')
    issue='switch';cmd('effects','50');mix(0,31)
    issue=nil;cmd('effects','reset');mix(0,28)
    issue='readback';cmd('music','17');last('AUDIO PENDING');mix(17,28)
    issue=nil;cmd('audio','reset');mix(0,28)
    cmd('music','56');cmd('effects','12');i.zoning=true;cmd('music','33');mix(56,12)
    ev['outgoing chunk'](0x00D);mix(0,28);done(42)
    i.zoning=false;ev['incoming chunk'](0x00A);run(4000);expect(fg);mix(0,28)
    cmd('effects','54');cmd('stop');mix(0,28);done(42)
    cmd('effects','off');last('until BattleDim is ready');mix(0,28)
    start(42);cmd('music','15');ev['outgoing chunk'](0x00E7,string.rep('\0',6)..string.char(3));mix(0,28);done(42)

    -- A crash leaves the marker on disk. No surprise volume increase on login.
    levels[10]=82;front=true;load();run(8000)
    cmd('music','42');cmd('music','off');mix(0,28)
    queue={};load();run(8000);last('AUDIO PENDING');mix(0,28)
    cmd('audio');last('original 82%, target 0%')
    cmd('music','55');last('AUDIO PENDING');mix(0,28)
    cmd('audio','reset');mix(82,28)
    cmd('music','42');cmd('music','0');levels[10]=42
    queue={};load();run(8000);cmd('audio','reset');mix(42,28)
    cmd('music','off');cmd('effects','0');issue='reset-blocked';ev.unload();mix(0,0);done(42)
    issue=nil;cmd('audio','reset');mix(42,28)
    for _,bad in ipairs({'audio 060 6-9876-Other music 90 90 42','audio 060 6-9876-Aster effects 90 90 42',
                         'audio 060 6-9876-Aster music 101 40 42','truncated'}) do
        put(10,bad);cmd('audio','reset');mix(42,28);check(line(10)==bad,'invalid journal overwritten')
    end
    put(10,'clean');start(42)
    local fopen=io.open
    io.open=function(path,how)
        if how=='w' and path=='./'..file(9) then return nil,'read only',13 end
        return fopen(path,how)
    end
    cmd('effects','5');last('journal unavailable');mix(42,28);io.open=fopen
    cmd('music','off');p.id=1234;cmd('audio','reset');ev.unload();mix(0,28)
    p.id=9876;cmd('audio','reset');mix(42,28);cmd('restore');done(42)
    check(line(9)=='clean' and line(10)=='clean')
    print('PASS 060 audio - original levels, mute/unmute, local only, no polling, alt-tab, profile, zone, stop, shutdown, recovery and menu edits')

    levels[10],levels[9]=61,87
    load();run(8000)
    check(_addon.version=='0.9.1','unexpected Lua version')
    local function plainNotice()
        return (msg[#msg]:gsub('[\030\031].',''))
    end
    check(plainNotice()=='[BattleDim 0.9.1] Ready! Foreground: High | Background: Low','startup notice')
    local startWrites,startProbes,ipc=written,probes,#sent
    for _,alias in ipairs({'shush','mute','unmute','unshush'}) do
        cmd(alias,'reset');last('without arguments')
        ev['ipc message']('BattleDim:1:'..alias)
    end
    cmd('unmute');last('Not shushed')
    i.menu_open=true;menu='gameplay';cmd('mute');last('close settings');i.menu_open=false
    lose();run(2000);cmd('shush');last('in front');gain();run(2000)
    check(written==startWrites and probes==startProbes,'bad arguments, IPC or background accessed audio')
    cmd('music','35');cmd('effects','50')
    local a,b=line(10),line(9)
    cmd('ShUsH');mix(0,0);lastRecord('music 35% / effects 50%')
    check(plainNotice()=='[BattleDim] Shhh... Music and sound effects muted.','mute notice')
    cmd('audio');last('shushed');cmd('music','on');last('unmute first')
    cmd('effects','reset');last('unmute first');mix(0,0)
    local frozen=probes
    lose();run(3000);cmd('unmute');gain();run(2500)
    ev['ipc message']('BattleDim:1:medium');run(2500)
    ev['ipc message']('BattleDim:1:high');run(2500)
    check(probes==frozen,'implicit sound access while shushed')
    cmd('mute');mix(35,50);lastRecord('AUDIO Sound back. Music 35% / effects 50% (local)')
    check(plainNotice()=='[BattleDim] Sound restored! Music: 35% | Effects: 50%','restore notice')
    check(line(10)==a and line(9)==b,'prior journals lost')
    cmd('audio','reset');mix(61,87)
    cmd('effects','off');local beforeShush=written
    cmd('MUTE');mix(0,0);cmd('unshush');mix(61,0)
    check(written==beforeShush+2,'rewrote silent fader')
    cmd('effects','on');mix(61,87)
    cmd('shush');cmd('shush');mix(61,87)
    cmd('music','35');cmd('shush');cmd('audio','reset');mix(61,87)
    cmd('unmute');last('Not shushed');check(line(10)=='clean' and line(9)=='clean')
    cmd('shush');levels[9]=19;cmd('unmute');last('kept menu edits');mix(61,19)
    cmd('audio','reset');mix(61,19)
    put(9,'foreign');beforeShush=written;cmd('shush');last('AUDIO PENDING effects')
    check(beforeShush==written and line(9)=='foreign','partial mute before validation')
    put(9,'clean')
    for _,fault in ipairs({'effects-switch','effects-readback'}) do
        issue=fault;cmd('shush');last('Shush cancelled');mix(61,19);issue=nil
        check(line(9)=='clean' and line(10)=='clean','failed pair left journals')
    end
    cmd('shush');issue='effects-switch';cmd('unmute');last('restore pending');mix(61,0)
    levels[10]=34;issue=nil;cmd('unmute');mix(34,19)
    cmd('shush');issue='readback';cmd('unmute');last('restore pending');mix(34,19)
    issue=nil;cmd('unmute');mix(34,19)
    cmd('music','33');cmd('mute');ev['outgoing chunk'](0x00D);mix(34,19)
    ev['incoming chunk'](0x00A);run(4000);cmd('unmute');last('Not shushed')
    cmd('shush');ev.unload();mix(34,19);done(42)
    levels[9],levels[10]=0,0;load();run(8000);beforeShush=written
    cmd('mute');cmd('shush');mix(0,0);cmd('shush')
    ev['outgoing chunk'](0x00D);ev['incoming chunk'](0x00A);run(4000)
    cmd('unmute');last('Not shushed')
    check(written==beforeShush and #sent==ipc,'silent levels rewritten or audio was broadcast')
    levels[9],levels[10]=56,87;cmd('effects','10');cmd('mute');mix(0,0)
    queue={};load();run(8000);last('AUDIO PENDING');mix(0,0)
    cmd('audio','reset');mix(87,56);cmd('mute');cmd('stop');mix(87,56);done(42)
    check(line(9)=='clean' and line(10)=='clean')
    local log=assert(io.open('data/6-9876-Aster.log','r'))
    local raw=log:read('*a');log:close()
    check(raw:find('AUDIO Shushed',1,true) and not raw:find('[\030\031]'),'plain text log')
    print('PASS 061 local chat colors, shush toggle, off history, exact mix, two-channel rollback, retry, edits, zone, stop and recovery')

    -- Optionally exercise an installed Windower texts.lua against the same
    -- fake screen. The default offline suite needs no Windower libraries.
    local ui={ui_x_res=800,ui_y_res=600}
    local box={creates=0,draws=0,deletes=0,rows={},ids={},lines={}}
    function windower.get_windower_settings() return ui end
    local function paint(id,text)
        if box.fault then error('simulated renderer error') end
        box.draws=box.draws+1
        local n=box.ids[id]
        box.lines[n]=text:gsub('\\cs%(%d+,%d+,%d+%)',''):gsub('\\cr','')
        box.text=table.concat(box.lines,'\n')
    end
    local function pos(id,x,y)
        local row=box.rows[box.ids[id]]
        if not x then return row.x,row.y end
        row.x,row.y=x,y
        if box.ids[id]==1 then box.x,box.y=x-8,y-2 end
    end
    local function extents()
        if box.pending then return 4,4 end
        return 221,20
    end
    local function create(id)
        local n=box.creates%4+1
        box.creates=box.creates+1
        box.ids[id],box.rows[n]=n,{bg=true}
    end
    local function destroy(id) box.ids[id]=nil;box.deletes=box.deletes+1 end
    local function shown(id,on)
        box.rows[box.ids[id]].shown=on
        box.shown=false
        for _,row in ipairs(box.rows) do if row.shown then box.shown=true end end
    end
    local function bgShown(id,on)
        local row=box.rows[box.ids[id]]
        if on~=nil then row.bg=on end
        return row.bg
    end
    -- Model the rectangular backgrounds separately from the text. No
    -- window or graphics context is created by this test.
    local prim,parts,ops={},{},0
    windower.prim=prim
    function prim.create(id)
        assert(not parts[id]);parts[id]={}
        ops=ops+1
    end
    function prim.set_position(id,x,y)
        parts[id].x,parts[id].y=x,y
        ops=ops+1
    end
    function prim.set_color(id,a,r,g,b)
        if box.primFault and id=='BattleDimHUD_audio' then error('simulated fill failure') end
        parts[id].color={a,r,g,b}
        ops=ops+1
    end
    function prim.set_size(id,w,h)
        assert(w>0 and h>0)
        parts[id].w,parts[id].h=w,h
        ops=ops+1
    end
    function prim.set_visibility(id,on) parts[id].visible=on;ops=ops+1 end
    function prim.delete(id) assert(parts[id]);parts[id]=nil;ops=ops+1 end
    local function piece(k) return assert(parts['BattleDimHUD_'..k],k) end
    local function hidden()
        for id,part in pairs(parts) do check(not part.visible,'orphaned '..id) end
    end
    local function fit()
        local base,divider=piece('body'),piece('divider')
        check(base.visible and base.x==box.x and base.y==box.y,'detached frame')
        check(base.w==237 and base.h==84 and divider.x==box.x+118,'outer bounds')
        check(piece('top').h==2 and piece('bottom').h==2 and piece('left').w==2 and
            piece('right').w==2 and divider.w==1 and piece('section').h==1 and
            piece('row2').h==1 and piece('row3').h==1,'outer vs inner rule')
        check(piece('section').y==box.y+22 and piece('row2').y==box.y+42 and
              piece('row3').y==box.y+62 and divider.y+divider.h==piece('row3').y,'row alignment')
        for n=1,4 do
            local r=box.rows[n]
            check(not r.bg and r.shown and r.x==base.x+8 and r.y==base.y+2+(n-1)*20,'row drift')
        end
        local marker=piece('accent')
        check(marker.x==piece('active').x and marker.w==2 and marker.visible==piece('active').visible,'active mark')
        for id,r in pairs(parts) do
            check(r.x>=box.x and r.y>=box.y and r.x+r.w<=box.x+base.w and r.y+r.h<=box.y+base.h,id)
        end
    end
    local realTexts=os.getenv('BD_TEXTS_LUA')
    package.preload.texts=function()
        if realTexts then
            windower.text=setmetatable({create=create,delete=destroy,set_text=paint,set_bg_visibility=bgShown,
                set_visibility=shown,set_location=pos,get_location=pos,get_extents=extents},
                {__index=function(_,k) assert(k:match('^set_'),k);return function() end end})
            return dofile(realTexts)
        end
        return {new=function(_,settings)
            local row={text=paint,pos=pos,extents=extents,bg_visible=bgShown,hide=function(t) shown(t,false) end,
                show=function(t) shown(t,true) end,destroy=destroy}
            assert(settings.flags.draggable==false)
            create(row);pos(row,settings.pos.x,settings.pos.y)
            return row
        end}
    end
    local function panel(...)
        check(box.shown and box.text,'panel hidden')
        local n=0
        for row in box.text:gmatch('[^\n]+') do
            n=n+1;check(#row==27 and box.rows[n].shown,'uneven HUD row '..row)
        end
        check(n==4 and not box.text:find('0x'),'HUD layout')
        local flat=box.text:gsub('%s+',' ')
        for _,s in ipairs({...}) do check(flat:find(s,1,true),'expected '..s..' in '..flat) end
    end
    local function drag(n,x,y)
        local row=box.rows[n]
        local tx,ty=x+8,y+2+20*(n-1)
        check(ev.mouse(1,row.x+3,row.y+3,0,false),'grab')
        check(ev.mouse(0,tx+3,ty+3,0,false),'move')
        check(ev.mouse(2,tx+3,ty+3,0,false),'drop')
    end
    local layoutFile='data/6-9876-Aster.hud.txt'
    local function layoutText()
        local f=io.open(layoutFile,'r')
        if not f then return end
        local s=f:read('*l')
        f:close()
        return s
    end
    queue={};load()
    local before=probes
    run(9000);expect(fg);check(not package.loaded.texts and probes==before,'not opt-in')
    local ipc,vis,sound=#sent,visualWrites,written
    cmd('hud','off');cmd('hud','reset');cmd('hud','oops');last('Use //bdim hud')
    cmd('hud','on','off');check(not package.loaded.texts,'invalid command enabled HUD')
    check(not layoutText(),'created a layout without opting in')
    box.pending=true
    cmd('HUD');panel('Foreground','Front High Back Low','Music 87% SFX 56%','Weather On')
    check(not ev.mouse(1,60,195,0,false),'click before measurement')
    run(1000);check(ops==0 and box.rows[1].bg,'painted before measurement')
    box.pending=false;run(500);fit()
    check(piece('active').visible and piece('active').x==box.x+2,'front fill')
    check(box.x==16 and box.y==160,'initial placement')
    for n=1,4 do drag(n,190+10*n,110+n);check(box.x==190+10*n and box.y==110+n,'move');fit() end
    drag(3,900,-10);check(box.x==563 and box.y==0,'clamp');fit()
    drag(4,-50,900);check(box.x==0 and box.y==516,'opposite clamp');fit()
    cmd('hud','reset');check(box.x==16 and box.y==160,'reset');fit()
    local beforeOps=ops
    local draws,readsBefore=box.draws,probes
    cmd('hud','on');run(4000)
    check(box.creates==4 and box.draws==draws and probes<=readsBefore+8,'idle churn')
    check(ops==beforeOps,'idle frame churn')
    check(#sent==ipc and written==sound and visualWrites==vis,'HUD side effect')
    levels[10]=64;run(2500);panel('Music 64%')
    check(box.draws==draws+1 and ops==beforeOps,'redrew more than just audio')
    issue='no-audio';run(2500);panel('Music -- SFX --')
    issue=nil;cmd('shush');panel('Music 0% SFX 0%','Shushed')
    cmd('weather','off');run(500);panel('Weather Off TEMP','Shushed')
    levels[9]=19;run(2500);panel('SFX 19%','Edited')
    cmd('unmute');panel('Music 64% SFX 19%')
    cmd('shush');issue='effects-switch';cmd('unmute');panel('Retry')
    issue=nil;cmd('unmute');panel('Music 64% SFX 19%')
    lose();run(250);panel('Switching','Weather --')
    check(not piece('active').visible and not piece('accent').visible,'highlight during transition')
    run(2500);panel('Background','Weather Off');check(not box.text:find('TEMP'))
    check(not ev.mouse(1,50,232,0,false) and not ev.mouse(10,50,212,1,false),'inactive mouse')
    fit();check(piece('active').visible and piece('active').x==box.x+119,'back fill')
    ev['ipc message']('BattleDim:1:bg:effects');run(2500);panel('Back Effects')
    ev['ipc message']('BattleDim:1:medium');run(750);panel('Front Medium')
    menu='effects';i.menu_open=true;gain();run(1000);panel('Waiting','Weather --')
    check(not piece('active').visible,'pending profile shown as active')
    i.menu_open=false;run(1000);panel('Foreground','Weather Off')
    cmd('weather','on');run(500);panel('Weather On TEMP')
    check(#sent==ipc,'local display or controls broadcast')
    check(ev.mouse(1,60,232,0,false),'press before zone')
    ev['outgoing chunk'](0x00D);check(not box.shown,'visible while zoning');hidden()
    check(not ev.mouse(2,60,232,0,false),'zone captured release')
    ev['incoming chunk'](0x00A);run(4000);panel('Weather Off');fit()
    cmd('hud');before=probes;run(4000)
    check(not box.shown and probes==before,'hidden HUD work');hidden()
    check(not ev.mouse(1,60,195,0,false) and not ev.mouse(10,60,212,1,false),'hidden capture')
    cmd('hud','on');panel('Front Medium');check(box.creates==4)
    do
        local function mouse(k,x,y,delta,blocked)
            return ev.mouse(k,box.x+x,box.y+y,delta or 0,blocked or false)
        end
        local function click(x,y)
            check(mouse(1,x,y) and mouse(2,x,y),'left click')
        end
        local function outside() check(not mouse(0,-8,-8),'captured outside movement') end
        local startWrites,startDraws=written,box.draws
        check(not mouse(1,30,32,0,true) and not mouse(2,30,32),'blocked press')
        check(not mouse(4,30,32) and not mouse(10,30,32,1),'non-action')
        check(mouse(1,30,32) and not mouse(2,30,32,0,true),'blocked release')
        check(mouse(1,30,32) and not mouse(0,90,65,0,true) and mouse(2,30,32),'blocked move')
        check(mouse(1,117,32) and mouse(2,119,32),'cross-cell release')
        check(not mouse(0,30,52) and not mouse(0,32,52),'hover')
        panel('- 64% +','SFX 19%')
        check(box.draws==startDraws+1 and written==startWrites,'hover churn')
        outside()
        click(50,32);panel('Pick Front','High Medium Low');fit()
        check(not piece('active').visible and piece('divider').y==box.y+43,'picker frame')
        check(mouse(3,50,32) and mouse(2,-10,32),'double click leaked release')
        panel('Pick Front')
        check(not mouse(1,-10,32),'captured outside click');panel('Front Medium')
        click(195,32);panel('Pick Back','High Medium Effects Low')
        check(mouse(1,145,32),'start drag in list')
        check(ev.mouse(0,171,195,0,false) and ev.mouse(0,161,192,0,false)
            and ev.mouse(2,161,192,0,false),'round trip drag')
        panel('Front Medium');fit()
        check(#sent==ipc and written==startWrites,'unintended click')
        click(30,32);click(40,32);run(750);expect(fg);panel('Front High');fit()
        check(#sent==ipc+1 and sent[#sent]=='BattleDim:1:high','front broadcast')
        click(175,32);click(150,32);panel('Back Effects')
        check(#sent==ipc+2 and sent[#sent]=='BattleDim:1:bg:effects','back broadcast')
        click(30,32);click(118,32);run(750);panel('Front Medium Back Effects')
        click(30,32);click(199,32);run(750);panel('Front Low Back Low');expect(low)
        click(30,32);click(118,32);run(750);panel('Front Medium Back Low','Weather Off')
        check(#sent==ipc+5,'picker IPC count')
        check(mouse(1,32,72) and mouse(2,33,73),'small jitter')
        run(500);panel('Weather On TEMP')
        click(32,72);run(500);panel('Weather Off');check(not box.text:find('TEMP'))
        check(mouse(1,30,52),'press before focus loss')
        lose();run(250);gain();check(not mouse(2,30,52) and not mouse(1,30,52),'activation click')
        run(1000);panel('Foreground')
        i.menu_open=true;menu='effects'
        click(32,72);click(30,52);click(30,32);click(40,32)
        i.menu_open=false;run(500);panel('Weather Off','Front Medium')
        check(written==startWrites and #sent==ipc+5,'settings menu')
        local notices=#msg
        click(30,52);mix(59,19);click(88,52);mix(64,19)
        click(207,52);mix(64,24);click(145,52);mix(64,19)
        check(mouse(10,30,52,120) and mouse(10,160,52,-1),'wheel')
        mix(69,14)
        for _=1,8 do mouse(10,30,52,1);mouse(10,200,52,-120) end
        mix(100,0);check(#msg==notices,'volume step chat spam')
        outside();panel('Music 100% SFX 0%','Shush')
        click(200,72);mix(0,0);panel('Shushed')
        click(90,52);mouse(10,200,52,1);mix(0,0)
        mouse(0,200,72);panel('Unmute');click(200,72);mix(100,0)
        cmd('audio','reset');mix(64,19)
        check(#sent==ipc+5,'local HUD actions broadcast')
        print('PASS 080 HUD click, wheel, picker, IPC, sound, weather, clamping, drag and cancellation')
    end
    box.fault=true;cmd('low');run(1500);check(not box.shown,'draw failure');hidden()
    expect(low);box.fault=nil;cmd('high');run(1500);expect(fg)
    cmd('hud','on');panel('Front High')
    cmd('stop');done(42);check(not box.shown,'visible after stop');hidden()
    start(42);panel('Foreground')
    cmd('hud','on');panel('Foreground');ev.unload();done(42)
    check(not box.shown and box.deletes==4 and not next(parts) and not next(box.ids),'unload cleanup')
    queue={};load();run(8000);panel('Foreground')
    do
        local function reload()
            ev.unload();done(42)
            queue={};load();run(8000);expect(fg)
        end
        local function at(x,y)
            panel('Foreground')
            check(box.x==x and box.y==y,'unexpected HUD coordinates '..box.x..','..box.y)
            fit()
        end
        local function putLayout(line)
            local f=assert(io.open(layoutFile,'w'))
            assert(f:write(line..'\n'));assert(f:close())
        end
        local count,ioOpen,requests=0,io.open,#sent
        io.open=function(path,how)
            if path=='./'..layoutFile and how=='w' then count=count+1 end
            return ioOpen(path,how)
        end
        cmd('hud','on')
        check(ev.mouse(1,40,170,0,false),'start move')
        for x=50,450,10 do ev.mouse(0,x,230,0,false) end
        check(count==0,'saved before release')
        check(ev.mouse(2,450,230,0,false),'end move')
        at(426,220);check(count==1,'save once per drop')
        local saved=layoutText()
        check(saved=='hud 1 6-9876-Aster 1 426 220','unexpected layout')
        ev.mouse(1,450,230,0,false);ev.mouse(0,120,110,0,false)
        lose();run(2500);gain();run(2500);at(426,220)
        ev['outgoing chunk'](0x00D);ev['incoming chunk'](0x00A);run(4000)
        at(426,220);check(count==1,'focus or zone wrote layout')
        ui.ui_x_res,ui.ui_y_res=500,260
        reload();at(263,176);check(count==1 and layoutText()==saved,'clamp persisted')
        ui.ui_x_res,ui.ui_y_res=800,600
        reload();at(426,220);check(count==1,'startup rewrote layout')
        cmd('hud','off');reload();check(not box.shown,'off did not persist')
        cmd('hud');at(426,220)
        cmd('hud','off');cmd('hud','reset');reload()
        check(not box.shown,'reset changed visibility')
        cmd('hud','on');at(16,160)
        drag(3,204,90);cmd('hud','reset');reload();at(16,160)
        io.open=ioOpen
        for _,bad in ipairs({'hud 1 8-9876-Aster 1 88 90','hud 1 6-777-Aster 1 88 90',
                'hud 1 6-9876-Birch 1 88 90','hud 1 6-9876-Aster 1 -30 2',
                'hud 1 6-9876-Aster 1 56','unexpected'}) do
            putLayout(bad);reload()
            check(not box.shown and layoutText()==bad,'loaded or rewrote invalid HUD preference')
        end
        io.open=function(path,how)
            if path=='./'..layoutFile and how=='w' then return nil,'read only',13 end
            return ioOpen(path,how)
        end
        cmd('hud','on');at(16,160);last('HUD change is temporary')
        drag(1,315,109);at(315,109);check(layoutText()=='unexpected','read-only write')
        io.open=ioOpen
        cmd('hud','on');reload();at(315,109)
        ev.logout();ev.login(p.name);run(8000);at(315,109)
        check(#sent==requests,'HUD preference IPC')
        cmd('hud','off');ev.unload()
        queue={};load();cmd('hud','on');run(8000);at(315,109)
        print('PASS 090 HUD visibility, saved positions, no idle writes, clamping, cancelled drag, early command, reset, login, reload, invalid preferences and write errors')
    end
    box.primFault=true
    ev.unload();queue={};load();run(8000);panel('Foreground')
    for _,r in ipairs(box.rows) do check(r.bg and not next(parts),'fallback after partial frame creation') end
    ev.logout();check(not box.shown,'visible at logout')
    ev.login(p.name);run(8000);panel('Foreground')
    ev.unload();done(42)
    print('PASS 072 HUD '..(realTexts and 'Windower texts.lua' or 'mock')..' opt-in, profiles, focus, delayed extents, 2/1 frame, four-row drag, audio, weather, fallback, zone and cleanup')
end
