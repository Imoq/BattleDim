-- SPDX-License-Identifier: GPL-3.0-or-later
-- BattleDim by Alex and Teo (ChatGPT). Per-character, session-only Windower 4 addon.
_addon.name='BattleDim'
_addon.author='Alex & Teo (ChatGPT)'
_addon.version='0.2.2'
_addon.commands={'bdim'}

-- The native interface and journal format are unchanged from 0.2.1.
local native_version='0.2.1'
local root=windower.addon_path..'data/'
local native,session
local leaving=false
local settle=0
local function say(s) windower.add_to_chat(207,'BattleDim '.._addon.version..': '..s) end
local function fmt(v) return type(v)=='number' and ('0x%05X'):format(v) or '?' end
local function valid(v) return type(v)=='number' and v>=0 and v<=0x3ffff and v==math.floor(v) end
local function visible(v) return v>=0x20000 and 0x20000 or 0 end
local function dim(v) return 0x1fffe+visible(v) end
local function identity()
    local p=windower.ffxi.get_player()
    local i=windower.ffxi.get_info()
    if not p or not i or type(p.name)~='string' or not p.name:match('^[A-Za-z]+$')
        or type(p.id)~='number' or p.id<=0 or p.id~=math.floor(p.id)
        or not i.server or not tostring(i.server):match('^[a-zA-Z0-9]+$') then return end
    local key=tostring(i.server)..'-'..p.id..'-'..p.name
    return {key=key,name=p.name,log=root..key..'.log',note=root..key..'.txt'},i
end
local function same(c)
    local now,info=identity()
    if now and c.key==now.key then return info end
end
local function usable(i)
    return i and i.logged_in==true and type(i.zone)=='number' and i.zone>0
        and not i.zoning and not leaving
end
local function record(c,msg)
    if not c then return end
    pcall(function()
        local f=io.open(c.log,'a')
        if f then
            f:write(os.date('%Y-%m-%d %H:%M:%S')..' '..msg..'\n')
            f:close()
        end
    end)
end
local function report(c,msg) record(c,msg); say(msg) end
local function load_native()
    if native then return true end
    local prev=package.cpath
    package.cpath=windower.addon_path..'libs/?.dll;'..prev
    local ok,m=pcall(require,'_battledim021')
    package.cpath=prev
    if not ok or type(m)~='table' or m.version~=native_version then
        say('BLOCKED - module load/version. No change.');return false
    end
    native=m
    return true
end
-- One journal per world, character ID and name. Never overwrite a pending
-- record on startup. A write is allowed only after read-back from disk.
local function read_note(c)
    local f=io.open(c.note,'r')
    if not f then
        local first=io.open(c.note,'a')
        if not first then return end
        first:close()
        f=io.open(c.note,'r')
    end
    if not f then return end
    local s=f:read('*a')
    f:close()
    if not s then return end
    if s=='' then return 'clean' end
    return (s:gsub('[\r\n]+$',''))
end
-- The baseline belongs to the auto session, never to a focus cycle.
-- A single marker covers both temporary targets, even if FFXI exits
-- between the native call and its readback. No file writes while steady.
local function tag(c,v)
    return 'pending 021 '..c.key..' '..v..' '..visible(v)..' '..dim(v)
end
local function mark(c,s)
    local f=io.open(c.note,'w')
    if not f then return false end
    local ok=f:write(s..'\n')
    local closed=f:close()
    return ok and closed and read_note(c)==s
end
local function from_note(c,s)
    local v=tonumber((s or ''):match('^pending 02[01] %S+ (%d+) '))
    if not valid(v) then return end
    if s==tag(c,v) then return v,'021' end
    if s=='pending 020 '..c.key..' '..v..' '..dim(v) and v~=dim(v) then return v,'020' end
end
local function restore(c,why)
    if not c.saved then return true end
    if not same(c) then return false,'cannot verify owner' end
    local actual,err=native.probe()
    if not valid(actual) then return false,err or 'cannot read Effects' end
    if actual~=c.original and actual~=c.expected and actual~=c.attempt then
        return false,'different setting '..fmt(actual)..', saved '..fmt(c.original)
    end
    if actual~=c.original then
        local after,reason=native.restore(c.original,actual)
        if after~=c.original then return false,reason or 'restore readback' end
    end
    c.expected=c.original
    if read_note(c)~=c.saved or not mark(c,'clean') then return false,'check journal' end
    c.saved,c.attempt=nil,nil
    record(c,'RESTORED '..fmt(c.original)..' verified ('..why..')')
    return true
end
-- Bound each observed deferral even if focus returns before any write.
-- Elapsed time is between observations, not the OS window switch times.
local function end_wait(c,outcome,now)
    local h=c.held
    if not h then return end
    c.held=nil
    record(c,('WAIT_END target=%s reason=%s elapsed_ms=%.0f outcome=%s'):format(
        h.target,h.reason,(now or native.ms())-h.since,outcome))
end
local function wait_reason(i)
    if not usable(i) then return 'zone-or-login' end
    if i.menu_open==true and i.chat_open==true then return 'menu+chat' end
    if i.menu_open==true then return 'menu' end
    if i.chat_open==true then return 'chat' end
    if i.menu_open~=false or i.chat_open~=false then return 'unknown' end
end
local function release(c,why)
    -- An unavailable diagnostic clock must never prevent restoration.
    if c.held then pcall(end_wait,c,why) end
    c.stable,c.last,c.active,c.verify=nil,nil,nil,nil
    local ok,done,err=pcall(restore,c,why)
    if ok and done then return true end
    session=nil
    report(c,'PENDING - '..tostring(ok and err or 'restore exception')..
        '. Check Effects. Use //bdim restore on this character in front.')
    return false
end
local function stop(why)
    local c=session
    session=nil
    if not c then return end
    if release(c,why) then report(c,'STOP ('..why..'). Idle.') end
end
local function clear_cycle(why)
    local c=session
    if not c then return end
    local completed=c.active
    if not release(c,why) then return end
    if completed and c.mode~='auto' then stop(why) end
end
-- Config > Effects has 18 rows in bit order, including the two end rows.
local function positions(value)
    local on={}
    for n=1,18 do
        if value%2==1 then on[#on+1]=tostring(n) end
        value=math.floor(value/2)
    end
    return #on==0 and 'none' or (#on==18 and 'all' or table.concat(on,','))
end
local function manual()
    if session then stop('manual');return end
    local c,i=identity()
    if not c or not usable(i) or windower.has_focus()~=true or i.menu_open~=false then
        say('Return to the character in front, logged in, with menus closed.');return
    end
    local s=read_note(c)
    if s=='clean' then report(c,'No pending recovery.');return end
    local original,version=from_note(c,s)
    if not original then report(c,'BLOCKED - unknown journal. Check Effects manually.');return end
    if not load_native() then return end
    local v=native.probe()
    if v~=original and v~=dim(original) and (version~='021' or v~=visible(original)) then
        report(c,'BLOCKED - different setting '..fmt(v)..'. Saved original '..fmt(original)..
            '. Original On rows (1-18) = '..positions(original)..'.');return
    end
    c.saved,c.original,c.expected=s,original,v
    if release(c,'manual recovery') then say('RESTORED '..fmt(original)..' verified. Idle.') end
end
local function inspect(mode)
    local c,i=identity()
    if not c or not usable(i) then say('Wait for login and zoning to finish.');return end
    if not load_native() then return end
    local v,why=native.probe()
    if not valid(v) or why~='ready' then
        report(c,'BLOCKED - '..tostring(why)..' ['..native.summary()..']. No change.');return
    end
    if session then
        if session.key~=c.key then stop('character changed');return end
        local front=windower.has_focus()
        local desired=type(front)=='boolean' and (front and 'FOREGROUND' or 'BACKGROUND')
        local state=session.active
        if not state or state~=desired then
            if native.ms()<settle or i.zone~=session.zone then state='WAITING (zone)'
            elseif i.menu_open~=false or i.chat_open~=false then state='WAITING (menu/chat)'
            else state='WAITING (focus)' end
        end
        report(c,session.mode:upper()..' '..state..' '..fmt(v)..' original '..fmt(session.original))
        return
    end
    local s=read_note(c)
    if s~='clean' then
        local base=from_note(c,s)
        report(c,base and ('PENDING '..fmt(v)..' original '..fmt(base)..'. Bring forward and use //bdim restore.')
            or 'BLOCKED - cannot verify journal. No change.');return
    end
    if not mode then
        report(c,'READY '..fmt(v)..' ['..native.summary()..']. Idle. //bdim auto');return
    end
    c.mode,c.zone,c.original,c.expected=mode,i.zone,v,v
    return c
end
local function eligible(c,i,front)
    return usable(i) and i.zone==c.zone and i.menu_open==false and i.chat_open==false
        and windower.has_focus()==front and native.ms()>=settle
end
local function switch(c,front,state)
    local info=same(c)
    if not info then stop('character unavailable or changed');return end
    if not eligible(c,info,front) then c.stable=nil;return end
    local v,why=native.probe()
    if not valid(v) or why~='ready' then stop('probe '..tostring(why));return end
    if v~=c.expected then stop('setting changed');return end
    if c.mode=='focus' then
        c.active=state
        report(c,'FOCUS stable. No change.')
        return
    end
    local target=front and visible(c.original) or dim(c.original)
    if target~=v then
        if not c.saved then
            local s=tag(c,c.original)
            if read_note(c)~='clean' or not mark(c,s) then stop('check recovery journal');return end
            c.saved=s
        elseif read_note(c)~=c.saved then
            stop('journal changed');return
        end
        -- A slow disk write, a new window or a menu can invalidate the choice.
        local w,g,ch=native.focus()
        local wanted=front and 'self' or 'other'
        if w~=wanted or g~=wanted or ch~=0 or not eligible(c,same(c),front) then
            c.stable=nil;return
        end
        local fn=front and native.show or native.apply
        c.attempt=target
        local after,reason,called=fn(c.original,c.expected)
        if after~=target then
            if called==0 then
                c.attempt=nil
                if reason=='focus-changed' then c.stable=nil;return end
            end
            stop('switch '..tostring(reason));return
        end
        c.expected,c.attempt=target,nil
    end
    c.active,c.stable,c.last=state,nil,nil
    c.verify=native.ms()+2000
    record(c,state..' verified '..fmt(target)..' original '..fmt(c.original)..(v==target and ' (unchanged)' or ''))
end
local function poll(c)
    if leaving then return end
    local now=native.ms()
    local front=windower.has_focus()
    if now<settle or type(front)~='boolean' then c.stable=nil;return end
    local state=front and 'FOREGROUND' or 'BACKGROUND'
    if c.held and state~=c.held.target then end_wait(c,'focus-returned',now) end
    if front and c.mode~='auto' then
        if c.active or c.saved then clear_cycle('focus') end
        c.stable=nil;return
    end
    if c.active==state and (not c.verify or now<c.verify) then return end
    local w,g,ch=native.focus()
    local wanted=front and 'self' or 'other'
    if w~=wanted or g~=wanted then c.stable=nil;return end
    if c.active==state then
        c.verify=now+2000
        local i=same(c)
        if not i then stop('cannot verify character');return end
        if not usable(i) or i.zone~=c.zone then
            clear_cycle('zone poll')
            c.zone=i.zone
            settle=now+2000
        elseif native.probe()~=c.expected then stop('setting changed') end
        return
    end
    local info=windower.ffxi.get_info()
    local reason=wait_reason(info)
    if reason then
        if c.held and c.held.reason~=reason then end_wait(c,'reason-changed',now) end
        if not c.held then
            c.held={target=state,reason=reason,since=now}
            record(c,'WAIT target='..state..' reason='..reason)
        end
        c.stable=nil;return
    end
    end_wait(c,'cleared',now)
    if info.zone~=c.zone then
        clear_cycle('zone poll')
        c.zone=info.zone;settle=now+2000;return
    end
    if not front then
        if ch~=0 or (c.last and now-c.last>1200) then c.stable=nil end
        c.last=now
        c.stable=c.stable or now
        if now-c.stable<750 then return end
    end
    switch(c,front,state)
end
local function schedule(c)
    if session~=c then return end
    coroutine.schedule(function()
        if session~=c then return end
        local ok=pcall(poll,c)
        if not ok then stop('timer error');return end
        if session==c and not pcall(schedule,c) then stop('scheduler error') end
    end, c.active=='BACKGROUND' and 0.5 or 0.25)
end
local function start(mode)
    local c=inspect(mode)
    if not c then return end
    session=c
    local settings=mode=='auto' and (' front '..fmt(visible(c.original))..' back '..fmt(dim(c.original))) or ''
    report(c,mode:upper()..' READY '..c.name..' original '..fmt(c.original)..settings..'. //bdim stop')
    schedule(c)
end
local function arrival(why)
    leaving=false
    clear_cycle(why)
    if session then
        settle=native.ms()+2000
        session.zone=(windower.ffxi.get_info() or {}).zone
        record(session,'ZONE waiting for stable character')
    end
end
local function listen(key,fn)
    windower.register_event(key,function(...)
        local ok=pcall(fn,...)
        if not ok then
            if session then stop('event error '..key)
            else say('BLOCKED - '..key..' error. Check //bdim status.') end
        end
    end)
end
listen('addon command',function(cmd)
    cmd=(cmd or 'status'):lower()
    if cmd=='auto' or cmd=='test' or cmd=='focus' then start(cmd)
    elseif cmd=='stop' then
        if session then stop('manual') else inspect() end
    elseif cmd=='restore' then manual()
    elseif cmd=='status' then inspect()
    else say('//bdim auto | stop | status | restore | test | focus') end
end)
listen('load',function() inspect() end)
listen('gain focus',function()
    if not session then return end
    session.stable=nil
    if session.mode~='auto' then clear_cycle('focus')
    elseif windower.has_focus()==true then poll(session) end
end)
listen('lose focus',function() if session then session.stable=nil end end)
-- Observe transitions only. Never modify, send or cancel packets.
windower.register_event('outgoing chunk',function(id,_,_,injected)
    if injected then return end
    if id==0x00D then
        leaving=true
        clear_cycle('leaving zone')
    elseif id==0x00C and leaving then arrival('loaded') end
end)
windower.register_event('incoming chunk',function(id,_,_,injected)
    if id==0x00A and leaving and not injected then arrival('incoming zone') end
end)
listen('zone change',function() arrival('zone') end)
listen('logout',function() stop('logout');leaving=true end)
listen('unload',function() stop('unload') end)
listen('login',function()
    stop('new login')
    leaving=false
    if native then settle=native.ms()+2000 end
end)
