-- SPDX-License-Identifier: GPL-3.0-or-later
-- One worker per process, with the same data/ directory in a fresh sandbox.
-- Real LuaCore and addon Lua, simulated client clock, Windower and settings.
-- Load the real production DLL into each worker, in parallel. No game
-- exists in the test hosts. Use the fake only for calls requiring FFXI.
package.cpath='./libs/?.dll'
local real=require('_battledim030')
local result,reason=real.probe()
assert(real.version=='0.3.0' and result==nil and reason=='no-ffxi')
assert(type(real.apply)=='function' and type(real.show)=='function' and type(real.restore)=='function')
for _,name in ipairs({'visual','front','back','reset'}) do assert(type(real[name])=='function',name) end
assert(type(real.ms())=='number' and type(real.focus())=='string')
local names={}
for n=1,12 do names[n]='Player'..string.char(64+n) end
local masks={0,0x1fffe,0x3ffff,0x20000,1,0x1ffff,0x01010,0x20001,
             0x15554,0x2aaaa,0x3fffe,0x23c0e}
local mixed=os.getenv('BD_MIXED_MASKS')=='1'
if mixed then
    for n=1,#names do
        masks[n]=n==1 and 0 or n==3 and 0x20001 or 0x3ffff
    end
end
local slot=assert(tonumber(os.getenv('BD_SLOT')),'expected BD_SLOT=1..12')
local original=assert(masks[slot],'invalid slot')
local visible=original>=0x20000 and 0x20000 or 0
local filtered=0x1fffe+visible
local p={name=names[slot],id=50000+slot,status=0}
local i={logged_in=true,zone=247,server=6,menu_open=false,chat_open=false,zoning=false}
-- Slot 3 requires a real foreground change in both datasets on initial arm.
local clock,owner,lastOwner=0,3,nil
local mask,applied,shown,restored,failed=original,0,0,0,nil
-- Independent expected values. Include complete preset matches as well as
-- mixed and intermediate values that must survive every zone and restart.
local high={[58]=2,[60]=50,[62]=25,[63]=0,[64]=3}
local low={[58]=1,[60]=25,[62]=0,[63]=1,[64]=0}
local initialProfile=slot==1 and high or slot==2 and low or {
    [58]=slot%3,[60]=slot==12 and 51 or 25+slot,[62]=(slot*7)%26,
    [63]=slot%2,[64]=slot%4}
local baseVisual,current,visualWrites={},{},0
for id,v in pairs(initialProfile) do baseVisual[id],current[id]=v,v end
local function writes() return applied+shown+restored+visualWrites end
local events,queue,lastMessage={},{},'(no message)'
local function front() return slot==owner end
local function check(ok,phase)
    assert(ok and not failed,('%s t=%d %s mask=%05X base=%05X problem=%s last=%s'):format(
        p.name,clock,phase,mask,original,failed or 'unexpected state',lastMessage))
end
local function fail(reason)
    -- Preserve invariant failures even when the addon catches a native error.
    failed=failed or reason
    return nil,reason,0
end
local m={version='0.3.0',ms=function() return clock end}
function m.summary() return 'G2 S1 I1 P2' end
function m.focus()
    local signal=front() and 'self' or 'other'
    local changed=lastOwner~=owner and 1 or 0
    lastOwner=owner
    return signal,signal,changed
end
function m.probe() return mask,'ready' end
local menu='other'
function m.menu() return menu end
local function set(base,expected,target,kind)
    if base~=original then return fail(kind..' wrong character or temporary baseline') end
    if expected~=mask then return fail(kind..' unexpected previous mask') end
    if kind~='restore' then
        if front()~=(kind=='show') or (i.menu_open and menu~='other') or i.zoning then
            return fail('unsafe '..kind)
        end
    end
    if mask~=target then
        if kind=='show' then shown=shown+1
        elseif kind=='apply' then applied=applied+1
        else restored=restored+1 end
        mask=target
    end
    return mask,'ready'
end
function m.apply(base,expected) return set(base,expected,filtered,'apply') end
function m.show(base,expected) return set(base,expected,visible,'show') end
function m.restore(base,expected) return set(base,expected,original,'restore') end
function m.visual(id)
    if current[id]==nil then return fail('unexpected setting '..tostring(id)) end
    return current[id],'ready'
end
local function setVisual(id,base,expected,profile)
    if current[id]==nil or base~=baseVisual[id] then return fail('wrong visual baseline '..tostring(id)) end
    if expected~=current[id] then return fail('unexpected previous value '..id) end
    if profile~=baseVisual and (front()~=(profile==high) or i.zoning or
        (i.menu_open and menu~='other')) then return fail('unsafe profile change '..id) end
    if current[id]~=profile[id] then
        current[id]=profile[id]
        visualWrites=visualWrites+1
    end
    return current[id],'ready'
end
function m.front(id,base,expected) return setVisual(id,base,expected,high) end
function m.back(id,base,expected) return setVisual(id,base,expected,low) end
function m.reset(id,base,expected) return setVisual(id,base,expected,baseVisual) end
package.loaded._battledim030=m
_addon={}
windower={addon_path='./',has_focus=front,
    ffxi={get_player=function() return p end,get_info=function() return i end},
    add_to_chat=function(_,s) lastMessage=s end,
    register_event=function(k,f)
        events[k]=events[k] or {}
        table.insert(events[k],f)
    end}
local function emit(k,...)
    for _,callback in ipairs(events[k] or {}) do callback(...) end
end
coroutine.schedule=function(f,delay)
    table.insert(queue,{f=f,due=clock+1000*(delay or 0)})
end
local function run(seconds)
    for _=1,seconds*4 do
        clock=clock+250
        local work=queue
        queue={}
        for _,job in ipairs(work) do
            if job.due<=clock then job.f() else table.insert(queue,job) end
        end
        check(#queue<100,'scheduler')
    end
end
local function selectWindow(n)
    local was=front()
    owner=n
    if was~=front() then emit(front() and 'gain focus' or 'lose focus') end
end
local function profileIs(target,label)
    for id,v in pairs(target) do check(current[id]==v,label..' setting '..id) end
end
local function steady(label)
    check(mask==(front() and visible or filtered),label)
    profileIs(front() and high or low,label)
end
local function baseline(label)
    check(mask==original,label)
    profileIs(baseVisual,label)
end
local function signal(s)
    local f=assert(io.open('ready-'..slot..'.txt','w'))
    assert(f:write(s..'\n'))
    assert(f:close())
end
local function barrier(path,want)
    local deadline=os.time()+45
    repeat
        local f=io.open(path,'r')
        if f then
            local line=f:read('*l')
            f:close()
            if not want or line==want then return end
        end
        local t=os.clock()+0.01
        while os.clock()<t do end
    until os.time()>=deadline
    error(p.name..' timed out waiting for '..path)
end

if mixed then
    local key=i.server..'-'..p.id..'-'..p.name
    local f=assert(io.open('data/'..key..'.txt','w'))
    assert(f:write(('pending 021 %s %d %d %d\n'):format(key,original,visible,filtered)))
    f:close()
    mask=slot%3==1 and filtered or slot%3==2 and visible or original
end
local persisted=mask
i.logged_in=false
dofile('BattleDim.lua')
emit('load')
run(4)
check(mask==persisted and writes()==0,'automatic writes on load')
signal('ready')
barrier('go.txt')
i.logged_in=true
emit('login',p.name)
run(8)
steady('arm from foreground or background')
local required=persisted==mask and 0 or 1
for id,v in pairs(baseVisual) do if current[id]~=v then required=required+1 end end
check(writes()==required,'initial write count')
local initialWrites=writes()
signal('active')
-- All 12 contexts must coexist before any worker proceeds to the first restore.
for n=1,#names do barrier('ready-'..n..'.txt','active') end
p.status=1
emit('status change',1,0)
for n=1,5 do
    run(40)
    steady('long engagement '..n)
    check(writes()==initialWrites,'steady state writes')
end
-- Every worker follows the same simulated foreground sequence, including
-- switches between other players while this player remains in background.
for round=1,4 do
    for k=1,#names do
        local previous=front()
        if previous then
            menu=round==1 and 'effects' or round==4 and 'unknown' or 'other'
            i.menu_open=round~=2
            i.chat_open=round==2 or round==3
        end
        run(1)
        local before=writes()
        selectWindow(owner%#names+1)
        run(1)
        if front() then steady('foreground within one second') end
        run(3)
        if previous then
            if round==1 or round==4 then
                check(mask==visible and writes()==before,'Effects or unrecognized menu at focus loss')
                profileIs(high,'held profile')
            else
                steady('chat or ordinary menu at focus loss')
            end
        end
        i.menu_open,i.chat_open=false,false
        run(8)
        steady('combat rotation '..round..'/'..k)
        -- Each switch between presets changes all five fields. The mask
        -- changes once as well. Other clients keep their background profile.
        check(writes()-before==((previous or front()) and 6 or 0),'redundant rotation writes')
    end
end
p.status=0
emit('status change',0,1)
run(4)
steady('return to idle')
for _,zone in ipairs({33,291,247}) do
    emit('outgoing chunk',0x00D)
    baseline('pre-zone restore')
    local atZone=writes()
    i.zoning=true
    run(3)
    baseline('zone transition')
    check(writes()==atZone,'writes during zone transition')
    local prev=i.zone
    i.zone,i.zoning=zone,false
    emit('zone change',zone,prev)
    run(8)
    steady('zone resume')
    selectWindow(owner%#names+1)
    run(8)
    steady('post-zone focus')
end
emit('outgoing chunk',0x0E7,string.rep('\0',6)..string.char(3)..'\0',nil,false,false)
baseline('shutdown request restore')
local atStop=writes()
run(8)
check(mask==original and writes()==atStop,'stop stays idle')
emit('addon command','auto')
run(8)
steady('second arm')
selectWindow(owner%#names+1)
run(8)
steady('second arm switch')
emit('addon command','stop')
baseline('manual stop restore')
local manualStop=writes()
run(8)
check(writes()==manualStop,'manual stop stays idle')
emit('addon command','auto')
run(8)
steady('arm before unload')
emit('unload')
baseline('unload restore')
local atUnload=writes()
run(8)
check(mask==original and writes()==atUnload,'stale callback after unload')
-- A restoration may itself be the requested foreground or background mask.
check((shown>=4 or original==visible) and (applied>=4 or original==filtered),
    'foreground/background transition coverage')
if original~=visible and original~=filtered then
    check(restored>=5,'three zone restores, stop and unload')
end
print(('PASS multi slot=%d name=%s set=%s original=0x%05X visible=0x%05X filtered=0x%05X show=%d apply=%d restore=%d visual=%d simulated=%ds'):format(
    slot,p.name,mixed and 'mixed' or 'varied',original,visible,filtered,shown,applied,restored,visualWrites,clock/1000))
