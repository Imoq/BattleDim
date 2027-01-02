-- SPDX-License-Identifier: GPL-3.0-or-later
-- One worker per process, with the same data/ directory in a fresh sandbox.
-- Real LuaCore and addon Lua, simulated client clock, Windower and settings.
-- Load the real production DLL into each worker, in parallel. No game
-- exists in the test hosts. Use the fake only for calls requiring FFXI.
package.cpath='./libs/?.dll'
local real=require('_battledim060')
local result,reason=real.probe()
assert(real.version=='0.6.0' and result==nil and reason=='no-ffxi')
assert(type(real.apply)=='function' and type(real.show)=='function' and type(real.restore)=='function')
for _,name in ipairs({'visual','front','back','reset','medium','low','hide','partial',
                     'bgshow','bgpartial','bghigh','bgmedium','volume','setvolume','resetvolume'}) do assert(type(real[name])=='function',name) end
assert(type(real.ms())=='number' and type(real.focus())=='string')
local names={}
for n=1,12 do names[n]='Player'..string.char(64+n) end
local masks={0,0x1fffe,0x3ffff,0x20000,1,0x1ffff,0x1dc00,0x20001,
             0x15554,0x3dc00,0x3fffe,0x23c0e}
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
-- Party and non-party PC actions targeting monsters or other PCs.
local partial=visible+0x0400+0x0800+0x1000+0x4000+0x8000+0x10000
local p={name=names[slot],id=50000+slot,status=0}
local i={logged_in=true,zone=247,server=6,menu_open=false,chat_open=false,zoning=false}
-- Slot 3 requires a real foreground change in both datasets on initial arm.
local clock,owner,lastOwner=0,3,nil
local mask,applied,shown,restored,failed=original,0,0,0,nil
-- Independent expected values. Include complete preset matches as well as
-- mixed and intermediate values that must survive every zone and restart.
local high={[58]=2,[60]=50,[62]=25,[63]=0,[64]=3,[200]=1,[59]=1}
local medium={[58]=0,[60]=38,[62]=13,[63]=0,[64]=3,[200]=0,[59]=0}
local low={[58]=1,[60]=25,[62]=0,[63]=1,[64]=0,[200]=0,[59]=0}
local masksByProfile={[high]=visible,[medium]=partial,[low]=filtered}
local initialProfile=slot==1 and high or slot==2 and low or slot==7 and medium or {
    [58]=slot%3,[60]=slot==12 and 51 or 25+slot,[62]=(slot*7)%26,
    [63]=slot%2,[64]=slot%4,[200]=math.floor(slot/2)%2,[59]=math.floor((slot-1)/2)%2}
local baseVisual,current,visualWrites={},{},0
for id,v in pairs(initialProfile) do baseVisual[id],current[id]=v,v end
-- Six players start with weather on and six off. Reverse every player's
-- preference in the second cohort, including the old Effects-only journals.
if mixed then baseVisual[59],current[59]=1-baseVisual[59],1-current[59] end
local partialWrites=0
local function writes() return applied+shown+partialWrites+restored+visualWrites end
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
local m={version='0.6.0',ms=function() return clock end}
function m.summary() return 'G2 S1 I1 P2' end
function m.focus()
    local signal=front() and 'self' or 'other'
    local changed=lastOwner~=owner and 1 or 0
    lastOwner=owner
    return signal,signal,changed
end
function m.probe() return mask,'ready' end
-- No automatic fader access during ordinary play with the HUD disabled.
local volumes={[9]=slot+60,[10]=slot+80}
local soundWrites,soundReads=0,0
function m.volume(key)
    soundReads=soundReads+1
    return volumes[key],'ready'
end
local function changeSound(key,current,target,reset)
    if volumes[key]~=current or target==current or (not reset and not front()) then
        return fail('unsafe audio change')
    end
    volumes[key]=target
    soundWrites=soundWrites+1
    return target,'ready'
end
function m.setvolume(key,current,target) return changeSound(key,current,target,false) end
function m.resetvolume(key,current,target) return changeSound(key,current,target,true) end
local menu='other'
function m.menu() return menu end
local function set(base,expected,target,kind)
    if base~=original then return fail(kind..' wrong character or temporary baseline') end
    if expected~=mask then return fail(kind..' unexpected previous mask') end
    if kind~='restore' then
        if front()~=(kind=='show' or kind=='hide' or kind=='partial') or (i.menu_open and menu~='other') or i.zoning then
            return fail('unsafe '..kind)
        end
    end
    if mask~=target then
        if kind=='show' or kind=='bgshow' then shown=shown+1
        elseif kind=='partial' or kind=='bgpartial' then partialWrites=partialWrites+1
        elseif kind=='apply' or kind=='hide' then applied=applied+1
        else restored=restored+1 end
        mask=target
    end
    return mask,'ready'
end
function m.apply(base,expected) return set(base,expected,filtered,'apply') end
function m.hide(base,expected) return set(base,expected,filtered,'hide') end
function m.show(base,expected) return set(base,expected,visible,'show') end
function m.partial(base,expected) return set(base,expected,partial,'partial') end
function m.bgshow(base,expected) return set(base,expected,visible,'bgshow') end
function m.bgpartial(base,expected) return set(base,expected,partial,'bgpartial') end
function m.restore(base,expected) return set(base,expected,original,'restore') end
function m.visual(id)
    if current[id]==nil then return fail('unexpected setting '..tostring(id)) end
    return current[id],'ready'
end
local function setVisual(id,base,expected,profile,wantFront)
    if current[id]==nil or base~=baseVisual[id] then return fail('wrong visual baseline '..tostring(id)) end
    if expected~=current[id] then return fail('unexpected previous value '..id) end
    if profile~=baseVisual and (front()~=wantFront or i.zoning or
        (i.menu_open and menu~='other')) then return fail('unsafe profile change '..id) end
    if current[id]~=profile[id] then
        current[id]=profile[id]
        visualWrites=visualWrites+1
    end
    return current[id],'ready'
end
function m.front(id,base,expected) return setVisual(id,base,expected,high,true) end
function m.medium(id,base,expected) return setVisual(id,base,expected,medium,true) end
function m.low(id,base,expected) return setVisual(id,base,expected,low,true) end
function m.back(id,base,expected) return setVisual(id,base,expected,low,false) end
function m.bghigh(id,base,expected) return setVisual(id,base,expected,high,false) end
function m.bgmedium(id,base,expected) return setVisual(id,base,expected,medium,false) end
function m.reset(id,base,expected) return setVisual(id,base,expected,baseVisual) end
package.loaded._battledim060=m
-- Keep discovery traffic separate from explicit profile changes. A login
-- query is allowed, a login that broadcasts a profile is not.
local sent,discovery={},{}
_addon={}
windower={addon_path='./',has_focus=front,
    ffxi={get_player=function() return p end,get_info=function() return i end},
    send_ipc_message=function(message)
        local out=message:match('^BattleDim:2:') and discovery or sent
        out[#out+1]=message
        return true
    end,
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
local backgrounds={high=high,medium=medium,effects=low,low=low}
local function wanted(quality,background)
    if front() then
        local preset=quality or high
        return preset,masksByProfile[preset]
    end
    local preset=assert(backgrounds[background or 'low'])
    return preset,background=='effects' and visible or masksByProfile[preset]
end
local function steady(label,quality,background)
    local target,targetMask=wanted(quality,background)
    check(mask==targetMask,label)
    profileIs(target,label)
end
-- Only the focused worker in the mixed cohort uses the interactive HUD.
local function click(x,y)
    check(mixed and front() and #(events.mouse or {})==1,'expected one focused HUD handler')
    emit('mouse',1,x,y,0,false)
    emit('mouse',2,x,y,0,false)
end
local function toggleSound(cmd)
    local before=#sent
    if mixed then
        click(210,232)
        emit('mouse',0,0,0,0,false)
    else emit('addon command',cmd) end
    check(#sent==before,'local audio control broadcast')
end
-- All workers replay the same ordered broadcasts. Exactly one worker
-- originates each message and the other eleven simulate Windower delivery.
local function broadcast(level,profile,background,choiceX)
    local wire='BattleDim:1:'..level
    local sentBefore,was=#sent,writes()
    local target,targetMask=wanted(profile,background)
    local changes=mask==targetMask and 0 or 1
    for id,v in pairs(target) do if current[id]~=v then changes=changes+1 end end
    if front() and mixed and choiceX then
        click(level:sub(1,3)=='bg:' and 190 or 80,192)
        check(#sent==sentBefore and writes()==was,'opening a profile picker changed settings')
        click(choiceX,192)
        emit('mouse',0,0,0,0,false)
    elseif front() and level:sub(1,3)=='bg:' then emit('addon command','bg',level:sub(4))
    elseif front() then emit('addon command',level)
    else emit('ipc message',wire) end
    run(3)
    steady('profile change without a focus event '..level,profile,background)
    check(#sent==sentBefore+(front() and 1 or 0),'one local broadcast, no IPC echo')
    if front() then check(sent[#sent]==wire,'unexpected wire format') end
    check(writes()==was+changes,'extra profile writes '..level)
    local count=#sent
    emit('ipc message',wire)
    run(3)
    steady('duplicate IPC '..level,profile,background)
    check(#sent==count and writes()==was+changes,'duplicate IPC had side effects')
end
local function baseline(label)
    check(mask==original,label)
    profileIs(baseVisual,label)
end
local function signal(s,prefix)
    local f=assert(io.open((prefix or 'ready-')..slot..'.txt','w'))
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
            if line and (not want or line==want) then return line end
        end
        local t=os.clock()+0.01
        while os.clock()<t do end
    until os.time()>=deadline
    error(p.name..' timed out waiting for '..path)
end

local key=i.server..'-'..p.id..'-'..p.name
local function checkJournal()
    local f=assert(io.open('data/'..key..'.txt','r'))
    local line=f:read('*l')
    f:close()
    local expected=table.concat({'pending 050',key,original,visible,filtered,baseVisual[58],baseVisual[60],
        baseVisual[62],baseVisual[63],baseVisual[64],baseVisual[200],baseVisual[59]},' ')
    check(line==expected,'profile switches lost the original snapshot')
end
if mixed then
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
if slot%2==0 then emit('addon command','auto') end
run(8)
steady('arm from foreground or background')
check(#discovery==1 and discovery[1]:match('^BattleDim:2:ask:'),'expected one login query')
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
        -- High and background differ in all seven visual settings. The mask
        -- changes once as well. Other clients keep their background profile.
        check(writes()-before==((previous or front()) and 8 or 0),'redundant rotation writes')
    end
end
-- Every client sends while focused and later becomes a recipient. Rotate
-- through the entire cohort with unchanged focus during each level change.
checkJournal()
local beforeInvalid=writes()
for _,bad in ipairs({'Other:1:low','BattleDim:2:low','BattleDim:1:low extra',
                     'BattleDim:1:stop','BattleDim:1:unknown','low','BattleDim:1:bg',
                     'BattleDim:1:bg:','BattleDim:1:bg:high:low','BattleDim:1:bg:stop',
                     'BattleDim:2:bg:high','Other:1:bg:effects','BattleDim:1:music:0','BattleDim:1:effects:100','BattleDim:1:bg:medium extra',
                     'BattleDim:1:shush','BattleDim:1:mute','BattleDim:1:unmute'}) do
    emit('ipc message',bad)
    run(2)
    steady('ignore foreign or invalid IPC')
end
check(writes()==beforeInvalid and #sent==0 and #discovery==1,'unexpected IPC activity')
check(soundWrites==0 and soundReads==0,'implicit audio activity')
-- Leave the first cohort untouched. In the second, all twelve opt in
-- independently, while receiving the same profile broadcasts.
local overlay={count=0,parts={},lines={},visible=0}
if mixed then
    windower.prim={
        create=function(id) assert(not overlay.parts[id]);overlay.parts[id]={} end,
        set_color=function() end,
        set_position=function(id,x,y) overlay.parts[id].x,overlay.parts[id].y=x,y end,
        set_size=function() end,
        set_visibility=function(id,on) overlay.parts[id].visible=on end,
        delete=function(id) overlay.parts[id]=nil end
    }
    package.loaded.texts={new=function(_,settings)
        overlay.count=overlay.count+1
        local n=overlay.count
        local shown=false
        overlay.bg=true
        return {
            bg_visible=function(_,on) if on~=nil then overlay.bg=on end;return overlay.bg end,
            text=function(_,s) overlay.lines[n]=s:gsub('\\cs%(%d+,%d+,%d+%)',''):gsub('\\cr','') end,
            pos=function(_,x,y)
                if x then settings.pos.x,settings.pos.y=x,y end
                return settings.pos.x,settings.pos.y
            end,
            extents=function() return 220,20 end,
            register_event=function() end,
            show=function() if not shown then overlay.visible=overlay.visible+1;shown=true end end,
            hide=function() if shown then overlay.visible=overlay.visible-1;shown=false end end,
            destroy=function() overlay.count=overlay.count-1 end
        }
    end}
    function windower.get_windower_settings() return {ui_x_res=800,ui_y_res=600} end
    emit('addon command','hud','on')
    check(overlay.visible==4 and overlay.count==4 and #sent==0,'HUD activation')
end
local function checkOverlay(muted)
    if not mixed then return end
    check(overlay.visible==4 and overlay.count==4,'HUD unavailable')
    local selection=overlay.parts.BattleDimHUD_active
    local mark=overlay.parts.BattleDimHUD_accent
    check(not overlay.bg and selection and selection.visible and selection.x==(front() and 18 or 135),'HUD highlight')
    check(mark and mark.visible and mark.x==selection.x,'HUD accent')
    local text=table.concat(overlay.lines,' '):gsub('%s+',' ')
    check(text:find(front() and 'Foreground' or 'Background',1,true),'HUD focus')
    check(text:find(('Music %d%% SFX %d%%'):format(volumes[10],volumes[9]),1,true),'wrong HUD mix')
    check(text:find(current[59]==1 and 'Weather On' or 'Weather Off',1,true),'wrong HUD weather')
    check((text:find('Shushed',1,true)~=nil)==muted,'wrong HUD mute state')
end
checkOverlay(false)
for k=1,#names do
    if front() then
        emit('addon command','music','off')
        emit('addon command','effects',tostring(5+slot))
        toggleSound('shush')
        check(volumes[9]==0 and volumes[10]==0,'mute local effects only when music already silent')
    end
    broadcast('medium',medium,nil,134)
    selectWindow(owner%#names+1)
    run(4)
    steady('medium followed focus',medium)
    broadcast('low',low,nil,206)
    local beforeLow=writes()
    selectWindow(owner%#names+1)
    run(4)
    steady('low stays at minimum in front',low)
    check(writes()==beforeLow,'low rewrote identical values on a focus change')
    broadcast('high',high)
    -- One slot back produces a net one-slot rotation per triplet.
    selectWindow(owner==1 and #names or owner-1)
    run(4)
    steady('high followed focus')
    -- The reverse cycle covers all six directed foreground transitions.
    broadcast('low',low)
    broadcast('medium',medium)
    broadcast('high',high)
end
checkJournal()
check(soundWrites==3 and volumes[9]==0 and volumes[10]==0,'shush changed with focus or profiles')
checkOverlay(true)
table.sort(sent)
check(table.concat(sent,',')=='BattleDim:1:high,BattleDim:1:high,BattleDim:1:low,BattleDim:1:low,BattleDim:1:medium,BattleDim:1:medium',
      'each worker must originate each profile twice')
check(partialWrites>=2,'partial masks not exercised')
-- Rotate so every worker originates each background mode and receives it
-- on the other eleven turns. Keep the previously selected foreground.
for k=1,#names do
    if front() then
        toggleSound('unmute')
        check(soundWrites==4 and volumes[9]==slot+5 and volumes[10]==0,'lost the client-specific pre-shush mix')
    end
    broadcast('bg:effects',high,'effects',162)
    broadcast('bg:medium',high,'medium')
    broadcast('bg:high',high,'high')
    broadcast('medium',medium,'high')
    selectWindow(owner%#names+1)
    run(4)
    steady('independent settings after focus switch',medium,'high')
    broadcast('high',high,'high')
    broadcast('bg:low',high,'low',218)
    checkJournal()
end
-- The emergency command must win even when the foreground is already low.
broadcast('bg:high',high,'high')
broadcast('low',low,'low')
broadcast('bg:medium',low,'medium')
broadcast('low',low,'low',206)
broadcast('high',high,'low')
p.status=0
emit('status change',0,1)
run(4)
steady('return to idle')
broadcast('bg:effects',high,'effects')
for _,zone in ipairs({33,291,247}) do
    emit('outgoing chunk',0x00D)
    check(overlay.visible==0,'HUD not hidden on exit')
    for _,part in pairs(overlay.parts) do check(not part.visible,'frame visible during zoning') end
    baseline('pre-zone restore')
    check(soundWrites==6 and volumes[9]==slot+60 and volumes[10]==slot+80,'restore local mix on zone')
    local atZone=writes()
    i.zoning=true
    run(3)
    baseline('zone transition')
    check(writes()==atZone,'writes during zone transition')
    local prev=i.zone
    i.zone,i.zoning=zone,false
    emit('zone change',zone,prev)
    run(8)
    steady('zone resume',high,'effects')
    selectWindow(owner%#names+1)
    run(8)
    steady('post-zone focus',high,'effects')
    checkOverlay(false)
end
emit('outgoing chunk',0x0E7,string.rep('\0',6)..string.char(3)..'\0',nil,false,false)
baseline('shutdown request restore')
check(overlay.visible==0,'HUD not hidden on shutdown')
local atStop=writes()
emit('ipc message','BattleDim:1:bg:high')
run(8)
check(mask==original and writes()==atStop,'stop stays idle')
emit('addon command','high')
run(8)
steady('second arm')
selectWindow(owner%#names+1)
run(8)
steady('second arm switch')
broadcast('bg:high',high,'high')
emit('addon command','stop')
baseline('manual stop restore')
local manualStop=writes()
emit('addon command','auto')
run(8)
check(writes()==manualStop,'manual stop stays idle')
emit('addon command','high')
run(8)
steady('arm before unload')
broadcast('bg:high',high,'high')
broadcast('medium',medium,'high')
if writes()>manualStop then checkJournal() end
-- Save a different position in each client, leaving half the panels off.
local hudX,hudY,hudOn,beforeHud=60+16*slot,60+4*slot,slot%2==1,#sent
if mixed then
    for n=1,#names do
        selectWindow(n)
        run(3)
        if front() then
            emit('mouse',1,36,170,0,false)
            emit('mouse',0,hudX+20,hudY+10,0,false)
            emit('mouse',2,hudX+20,hudY+10,0,false)
            local frame=overlay.parts.BattleDimHUD_body
            check(frame and frame.visible and frame.x==hudX and frame.y==hudY,'individual drag')
            if not hudOn then emit('addon command','hud','off') end
        end
    end
    check(overlay.visible==(hudOn and 4 or 0),'HUD visibility before unload')
end
emit('unload')
baseline('unload restore')
check(overlay.count==0 and not next(overlay.parts),'HUD not released')
local atUnload=writes()
run(8)
check(mask==original and writes()==atUnload,'stale callback after unload')
-- A restoration may itself be the requested foreground or background mask.
check((shown>=4 or original==visible) and (applied>=4 or original==filtered),
    'foreground/background transition coverage')
if original~=visible and original~=filtered then
    check(restored>=5,'three zone restores, stop and unload')
end
if mixed then
    -- All workers use the same directory. Finish every save before reading
    -- preferences back from a fresh addon instance, including hidden panels.
    signal('saved','hud-')
    for n=1,#names do barrier('hud-'..n..'.txt','saved') end
    events,queue,_addon={},{},{}
    dofile('BattleDim.lua')
    emit('load')
    run(8)
    steady('reload defaults')
    check(overlay.visible==(hudOn and 4 or 0),'wrong HUD visibility on reload')
    if not hudOn then emit('addon command','hud','on') end
    local frame=overlay.parts.BattleDimHUD_body
    check(frame and frame.visible and frame.x==hudX and frame.y==hudY,'wrong HUD position on reload')
    local text=table.concat(overlay.lines,' '):gsub('%s+',' ')
    check(text:find('Front High Back Low',1,true),'temporary profiles persisted')
    check(#sent==beforeHud and soundWrites==6,'HUD preferences affected IPC or sound')
    emit('unload')
    baseline('reloaded client restore')
    check(overlay.count==0 and not next(overlay.parts),'reloaded HUD not released')
end

-- The twelve processes share one installation, but keep their own HUDs
-- and snapshots. Cold starts have no active peers. On a late join, relay
-- the real query and all eleven real replies via the sandbox barriers.
local function fresh()
    events,queue,_addon,discovery={},{},{},{}
    dofile('BattleDim.lua')
    emit('load')
    run(4)
    check(#discovery==1 and discovery[1]:match('^BattleDim:2:ask:'),'missing discovery query')
end
local function cold(label,quality,background)
    local count=#sent
    fresh()
    run(4)
    steady(label,quality,background)
    check(#discovery==1 and #sent==count,label..' rebroadcast a profile')
    signal('ready',label..'-')
    for n=1,#names do barrier(label..'-'..n..'.txt','ready') end
end
local function defaults(action,quality,background)
    if front() then
        local count,total,before=#sent,#discovery,writes()
        emit('addon command','defaults',action)
        run(3)
        steady('defaults '..action,quality,background)
        check(#sent==count and #discovery==total and writes()==before,'defaults affected live session')
        signal('done',action..'-')
    end
    barrier(action..'-'..owner..'.txt','done')
end
local function rejoin(label,quality,background)
    local prefix=label..'-'
    local count=#sent
    if slot==12 then
        emit('unload')
        baseline('reconnect restore')
        for n=1,11 do barrier(prefix..'ready-'..n..'.txt','active') end
        fresh()
        signal(discovery[1],prefix..'query-')
        for n=1,11 do emit('ipc message',barrier(prefix..'reply-'..n..'.txt')) end
        run(4)
        check(#discovery==1,'joining client echoed a reply')
        signal('joined',prefix..'done-')
    else
        local total,before=#discovery,writes()
        signal('active',prefix..'ready-')
        local query=barrier(prefix..'query-12.txt')
        emit('ipc message',query)
        check(#discovery==total+1 and discovery[#discovery]:match('^BattleDim:2:state:'),'expected one reply')
        signal(discovery[#discovery],prefix..'reply-')
        barrier(prefix..'done-12.txt','joined')
        run(4)
        check(writes()==before and #discovery==total+1,'joining changed an active client')
    end
    steady(label..' in background',quality,background)
    selectWindow(12)
    run(4)
    steady(label..' in foreground',quality,background)
    selectWindow(3)
    run(4)
    steady(label..' on focus loss',quality,background)
    check(#sent==count,'unexpected profile broadcast during rejoin')
end
selectWindow(3)
cold('factory',high,'low')
broadcast('medium',medium,'low')
broadcast('bg:high',medium,'high')
defaults('save',medium,'high')
emit('unload')
baseline('restore after save')
cold('saved',medium,'high')
broadcast('low',low,'low')
rejoin('emergency',low,'low')
broadcast('high',high,'low')
broadcast('bg:effects',high,'effects')
rejoin('custom',high,'effects')
emit('unload')
baseline('restore after joins')
cold('saved-again',medium,'high')
defaults('reset',medium,'high')
emit('unload')
baseline('restore after reset')
cold('factory-again',high,'low')
emit('unload')
baseline('restore after defaults tests')
check(soundWrites==6,'startup profile sync affected audio')
print(('PASS multi slot=%d audio=ok name=%s set=%s original=0x%05X visible=0x%05X filtered=0x%05X show=%d partial=%d apply=%d restore=%d visual=%d originalWeather=%d simulated=%ds'):format(
    slot,p.name,mixed and 'mixed' or 'varied',original,visible,filtered,shown,partialWrites,applied,restored,visualWrites,baseVisual[59],clock/1000))
