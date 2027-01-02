-- SPDX-License-Identifier: GPL-3.0-or-later
-- BattleDim by Imoq and Teo (ChatGPT).
_addon.name='BattleDim'
_addon.author='Imoq & Teo (ChatGPT)'
_addon.version='0.9.1'
_addon.commands={'bdim'}

-- Profiles are native FFXI settings. Old Effects-only journals remain recoverable.
local native_version='0.6.0'
local root=windower.addon_path..'data/'
local native,session
-- Load and login share one delayed startup. Zoning never starts a session.
local boot
local leaving=false
local settle=0
-- Local display only. Mode 1 follows the player's Say log window. Inline
-- colors are independent of routing and never enter the diagnostic logs.
local badge=string.char(0x1F,6)..'[BattleDim] '
local versionBadge=string.char(0x1F,6)..'[BattleDim '.._addon.version..'] '
local body,plain=string.char(0x1F,36),string.char(0x1E,1)
local function say(s,versioned)
    windower.add_to_chat(1,(versioned and versionBadge or badge)..body..s..plain)
end
local function fmt(v) return type(v)=='number' and ('0x%05X'):format(v) or '?' end
local function valid(v) return type(v)=='number' and v>=0 and v<=0x3ffff and v==math.floor(v) end
local function visible(v) return v>=0x20000 and 0x20000 or 0 end
local function dim(v) return 0x1fffe+visible(v) end
-- Filter other players -> monsters or other players. Keep every action
-- from the local player and monsters, and anything aimed at the local player.
local function partial(v) return 0x1dc00+visible(v) end
-- Journals append fields, keeping 030's five, 041's blur and 050's weather.
-- Only AUTO controls these seven native options. The DLL independently
-- validates the allowed keys, ranges, profile targets and focus.
local options={
    {id=58,name='shadow', min=0,max=2, front=2,medium=0,back=1},
    {id=60,name='models', min=25,max=51,front=50,medium=38,back=25},
    {id=62,name='clip',   min=0,max=25,front=25,medium=13,back=0},
    {id=63,name='steps',  min=0,max=1, front=0,medium=0,back=1},
    {id=64,name='motion', min=0,max=3, front=3,medium=3,back=0},
    {id=200,name='blur',  min=0,max=1, front=1,medium=0,back=0},
    {id=59,name='weather',min=0,max=1, front=1,medium=0,back=0},
}
local function allowed(o,x)
    return type(x)=='number' and x>=o.min and x<=o.max and x==math.floor(x)
end
local function describe(t,labels)
    if not t then return '' end
    local names={}
    for n,o in ipairs(options) do
        local v=t[n]
        if v==nil then break end -- error report for a legacy snapshot
        if labels and o.id==58 then v=({[0]='Normal','Off','High'})[v] end
        if labels and o.id==63 then v=v==0 and 'On' or 'Off' end
        if labels and (o.id==200 or o.id==59) then v=v==1 and 'On' or 'Off' end
        names[n]=o.name..'='..v
    end
    return ' '..table.concat(names,' ')
end
local function read_view()
    local t={}
    for n,o in ipairs(options) do
        local v,why=native.visual(o.id)
        if not allowed(o,v) or why~='ready' then return nil,o.name..' '..tostring(why) end
        t[n]=v
    end
    return t
end
local function snapshot(c,base)
    local live,err=read_view()
    if not live then return false,err end
    -- An older journal does not own new fields. Capture their live values.
    c.view,c.current={},live
    for n,o in ipairs(options) do
        local v=live[n]
        if base and base[n]~=nil and v~=base[n] and v~=o.front and v~=o.medium and v~=o.back then
            return false,o.name..' changed to '..v..', original '..base[n]
        end
        c.view[n]=base and base[n] or v
    end
    return true
end
-- Only AUTO owns a background choice. Tests still filter Effects for one cycle.
-- The 'effects' control leaves all seven non-Effects options at minimum.
local function profile(c,front)
    if front then return c.quality end
    return c.background or 'low'
end
local function view_target(o,level,c,front)
    if front and o.id==59 and c.weather~=nil then return c.weather end
    if level=='high' then return o.front end
    if level=='medium' then return o.medium end
    return o.back
end
local function effect_target(c,front)
    local level=profile(c,front)
    if level=='high' or level=='effects' then return visible(c.original) end
    if level=='medium' then return partial(c.original) end
    return dim(c.original)
end
local function level_label(c)
    if not c.quality then return '' end
    local temp=c.weather~=nil and (' weatherOverride='..c.weather) or ''
    return ' level='..c.quality..' bg='..c.background..temp
end
local profile_names={high='High',medium='Medium',low='Low',effects='Effects only'}
local function profile_notice(c)
    return 'Foreground: '..profile_names[c.quality]..' | Background: '..profile_names[c.background]
end
local function check_view(c,front)
    if not c.view then return true,false end
    local t,err=read_view()
    if not t then return false,err end
    local different=false
    local level=profile(c,front)
    for n,o in ipairs(options) do
        if t[n]~=c.current[n] then return false,o.name..' changed to '..t[n] end
        if t[n]~=view_target(o,level,c,front) then different=true end
    end
    return true,different
end
local function set_view(c,front)
    local level=profile(c,front)
    local fn
    if front then
        fn=level=='high' and native.front or level=='medium' and native.medium or native.low
    else
        fn=level=='high' and native.bghigh or level=='medium' and native.bgmedium or native.back
    end
    for n,o in ipairs(options) do
        local target=view_target(o,level,c,front)
        if c.current[n]~=target then
            c.tryIndex,c.tryValue=n,target
            -- A local weather choice uses the same focus-checked setters.
            local apply=fn
            if front and o.id==59 and c.weather~=nil then
                apply=target==1 and native.front or native.low
            end
            local v,why,called=apply(o.id,c.view[n],c.current[n])
            if v~=target then
                if called==0 then
                    c.tryIndex,c.tryValue=nil,nil
                    if why=='focus-changed' then return false,'retry' end
                end
                return false,o.name..' '..tostring(why)
            end
            c.current[n],c.tryIndex,c.tryValue=v,nil,nil
        end
    end
    return true
end
-- Best effort for every owned setting, including a partially applied
-- switch. Keep the journal until all entries and Effects are restored.
local function reset_view(c)
    if not c.view then return true end
    local problem
    for n,o in ipairs(options) do
        local base=c.view[n]
        local v,err=native.visual(o.id)
        if v~=base then
            if allowed(o,v) and (v==c.current[n] or (n==c.tryIndex and v==c.tryValue)) then
                v,err=native.reset(o.id,base,v)
            end
            if v~=base then
                problem=problem or (o.name..' '..tostring(v or err)..', original '..base)
            end
        end
        if v==base then c.current[n]=base end
    end
    c.tryIndex,c.tryValue=nil,nil
    return not problem,problem
end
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
-- Keep diagnostic records stable even when the notice is shorter.
local function report(c,msg,notice) record(c,msg); say(notice or msg) end
local function load_native()
    if native then return true end
    local prev=package.cpath
    package.cpath=windower.addon_path..'libs/?.dll;'..prev
    local ok,m=pcall(require,'_battledim060')
    package.cpath=prev
    if not ok or type(m)~='table' or m.version~=native_version then
        say('BLOCKED - module load/version. No change.');return false
    end
    native=m
    return true
end
-- One journal per world, character ID and name. Never overwrite a pending
-- record on startup. A write is allowed only after read-back from disk.
local function read_note(c,optional)
    local f,_,code=io.open(c.note,'r')
    if not f and optional then
        if code==2 then return 'clean' end
        return nil
    end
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
-- A single marker covers all temporary targets, even if FFXI exits
-- between the native call and its readback. No file writes while steady.
local function tag(c,v,view,version)
    local tail=c.key..' '..v..' '..visible(v)..' '..dim(v)
    if view then return 'pending '..(version or '050')..' '..tail..' '..table.concat(view,' ') end
    return 'pending 021 '..tail
end
local function mark(c,s)
    local f=io.open(c.note,'w')
    if not f then return false end
    local ok=f:write(s..'\n')
    local closed=f:close()
    return ok and closed and read_note(c)==s
end
-- Audio changes are local, opt-in and independent of the graphics profiles.
-- Only a visible HUD samples levels. One small recovery file per used fader
-- keeps a problem with one channel from blocking the other or the visuals.
local channels={music=10,effects=9}
local faders={'music','effects'}
local function percent(n)
    return type(n)=='number' and n>=0 and n<=100 and math.floor(n)==n
end
local function mix_file(c,name)
    return {note=root..c.key..'.'..name..'.txt'}
end
local function mix_tag(c,name,base,before,target)
    return ('audio 060 %s %s %d %d %d'):format(c.key,name,base,before,target)
end
local function mix_parse(c,name,s)
    local a,b,t=s:match('^audio 060 %S+ %S+ (%d+) (%d+) (%d+)$')
    a,b,t=tonumber(a),tonumber(b),tonumber(t)
    if percent(a) and percent(b) and percent(t) and s==mix_tag(c,name,a,b,t) then
        return {base=a,target=t,saved=s}
    end
end
local function audio_ready(c)
    local i=same(c)
    return usable(i) and (not c.zone or c.zone==i.zone) and native.ms()>=settle
        and windower.has_focus()==true
        and (i.menu_open==false or (i.menu_open==true and native.menu()=='other'))
end
local function mix_level(id)
    local n,why=native.volume(id)
    if not percent(n) or why~='ready' then return nil,tostring(why) end
    return n
end
local function mix_reset(c,name,manual)
    local st=c.mix and c.mix[name]
    if not st and not manual then return true end
    if not same(c) then return false,'character changed' end
    local f=mix_file(c,name)
    local s=read_note(f,true)
    if not st and s=='clean' then return true end
    -- After a crash only the final target is unambiguous. Never change
    -- audio at startup. Only an explicit reset can recover an old record.
    if not st and s then st=mix_parse(c,name,s) end
    if not st or s~=st.saved then return false,'check audio journal' end
    local id=channels[name]
    local current,reason=mix_level(id)
    if not current then return false,reason end
    local result='restored'
    if current~=st.base then
        if current==st.target or current==st.before then
            local i=same(c)
            if not i or (i.menu_open~=false and
                (i.menu_open~=true or native.menu()=='gameplay' or native.menu()=='unknown')) then
                return false,'check the character and close Config > Gameplay'
            end
            if manual and not audio_ready(c) then return false,'focus or menu changed' end
            local reset=manual and native.setvolume or native.resetvolume
            local after,err=reset(id,current,st.base)
            if after~=st.base then return false,err or 'reset failed' end
            current=after
        else
            result='kept external edit'
        end
    end
    if not mark(f,'clean') then return false,'check audio journal' end
    if c.mix then c.mix[name]=nil end
    record(c,('AUDIO %s %s %d'):format(name,result,current))
    return true,result
end
local function reset_audio(c,which,manual)
    if not which then c.shush=nil end
    for _,name in ipairs(faders) do
        if not which or name==which then
            local ok,done,reason=pcall(mix_reset,c,name,manual)
            if not ok or not done then
                report(c,'AUDIO PENDING '..name..' - '..tostring(ok and reason or 'reset error')..
                    '. Check //bdim audio then //bdim '..name..' reset.')
            elseif manual and reason=='kept external edit' then
                say(name..' changed outside BattleDim. Kept that level.')
            end
        end
    end
end
local function audio_summary(c,which)
    local out={}
    for _,name in ipairs(faders) do
        if not which or name==which then
            local level,why=mix_level(channels[name])
            local value=level and level..'%' or 'unavailable ('..why..')'
            local st=c.mix and c.mix[name]
            if st then value=value..' (original '..st.base..'%)'
            else
                local pending=read_note(mix_file(c,name),true)
                if pending and pending~='clean' then
                    local old=mix_parse(c,name,pending)
                    value=value..(old and (' (pending, original '..old.base..'%, target '..old.target..'%)')
                        or ' (invalid journal)')
                end
            end
            out[#out+1]=name..' '..value
        end
    end
    local state=c.shush and (c.shush.retry and 'restore pending' or 'shushed')
    local suffix=state and ' ('..state..', //bdim unmute)'
    report(c,'AUDIO '..table.concat(out,' / ')..(suffix or ' (local)'),
        table.concat(out,' | ')..(suffix or ''))
end
local function audio_input(c,name)
    local current,reason=mix_level(channels[name])
    if not current then return say('Audio unavailable - '..reason) end
    local f=mix_file(c,name)
    local s=read_note(f,true)
    local prev=c.mix and c.mix[name]
    if not s or s~=(prev and prev.saved or 'clean') then
        return report(c,'AUDIO PENDING '..name..'. Check //bdim audio and use //bdim '..name..' reset.')
    end
    if prev and prev.target~=current then
        return report(c,'AUDIO '..name..' changed externally. Use //bdim '..name..' reset to keep that level.')
    end
    return {current=current,prev=prev,file=f,saved=s}
end
local function set_audio(c,name,request,pair)
    local input=pair or audio_input(c,name)
    if not input then return end
    local current,prev,f,s=input.current,input.prev,input.file,input.saved
    local id=channels[name]
    local target=request
    if request=='off' then target=0 end
    if request=='on' then
        target=current>0 and current or (prev and prev.last)
        if not target then return say('No previous nonzero '..name..' level. Choose a number from 1 to 100.') end
    end
    if target==current then
        if not pair then audio_summary(c,name) end
        return true
    end
    local base=prev and prev.base or current
    local st={base=base,before=current,target=target,last=current>0 and current or nil}
    st.saved=mix_tag(c,name,base,current,target)
    if not mark(f,st.saved) then
        if prev and read_note(f,true)~=s then
            report(c,'AUDIO PENDING '..name..' journal error. Original '..base..'%.')
        else report(c,'AUDIO '..name..' journal unavailable. No change.') end
        return
    end
    c.mix=c.mix or {}
    c.mix[name]=st
    local value,why,called
    if audio_ready(c) then value,why,called=native.setvolume(id,current,target)
    else why,called='focus or menu changed',0 end
    if value~=target then
        if called==0 and mark(f,s) then
            c.mix[name]=prev
            return report(c,'AUDIO '..name..' unchanged - '..tostring(why))
        end
        return report(c,'AUDIO PENDING '..name..' - '..tostring(why)..'. Check //bdim audio then //bdim '..name..' reset.')
    end
    st.before=nil -- only the verified level is ours during this session
    local message=('AUDIO %s %d%% -> %d%% verified (original %d%%, local)'):format(name,current,target,base)
    -- Shush and HUD steps provide their own feedback. Still log every change.
    if pair then record(c,message)
    else report(c,message,(name=='music' and 'Music: ' or 'Effects: ')..target..'%') end
    return true
end

-- Restore the exact mix that preceded shush, including the old journal
-- and the channel's own off/on history. The normal audio reset still
-- reaches the original session levels. Keep the mute marker until verified.
local function unshush_channel(c,name,input)
    local st=c.mix and c.mix[name]
    if st==input.prev then return true end -- already silent or never written
    if not st or st.target~=0 or read_note(input.file,true)~=st.saved then return false end
    local id=channels[name]
    local live=mix_level(id)
    if not live then return false end
    if live==0 then
        if not audio_ready(c) or native.setvolume(id,0,input.current)~=input.current then return false end
    elseif live~=input.current then
        -- The player moved this fader in the menu while muted.
        if not mark(input.file,'clean') then return false end
        c.mix[name]=nil
        record(c,'AUDIO '..name..' kept external edit '..live)
        return true,live
    end
    if not mark(input.file,input.saved) then return false end
    c.mix[name]=input.prev
    return true
end
local function unshush(c,rollback)
    local saved=c.shush
    local pending=false
    for _,name in ipairs(faders) do
        local input=saved[name]
        if input then
            local ok,done,edit=pcall(unshush_channel,c,name,input)
            if ok and done then
                if edit then saved.edited=true end
                saved[name]=nil
            else pending=true end
        end
    end
    if pending then
        saved.retry=true
        return report(c,'AUDIO restore pending. Retry //bdim unmute in front or use //bdim audio reset.')
    end
    c.shush=nil
    local result=rollback and 'Shush cancelled' or 'Sound back'
    if saved.edited then result=result..' (kept menu edits)' end
    local music,effects=mix_level(channels.music),mix_level(channels.effects)
    if not music or not effects then return audio_summary(c) end
    local notice=rollback and 'Shush cancelled.' or 'Sound restored!'
    if saved.edited then notice=notice..' (kept menu edits)' end
    report(c,('AUDIO %s. Music %d%% / effects %d%% (local)'):format(result,music,effects),
        ('%s Music: %d%% | Effects: %d%%'):format(notice,music,effects))
end
local function shush(c,restoreOnly)
    if c.shush then return unshush(c) end
    if restoreOnly then return say('Not shushed. No change.') end
    local saved={}
    for _,name in ipairs(faders) do
        saved[name]=audio_input(c,name)
        if not saved[name] then return end
    end
    c.shush=saved
    for _,name in ipairs(faders) do
        local ok,done=pcall(set_audio,c,name,0,saved[name])
        if not ok or not done then return unshush(c,true) end
    end
    report(c,('AUDIO Shushed. //bdim unmute brings back music %d%% / effects %d%% (local)'):
        format(saved.music.current,saved.effects.current),'Shhh... Music and sound effects muted.')
end
local hush={shush=true,mute=true,unmute=true,unshush=true}
local function audio_command(cmd,...)
    local arg=select(1,...)
    if type(arg)=='string' then arg=arg:lower() end
    local which=channels[cmd] and cmd or nil
    local level=type(arg)=='string' and arg:match('^%d%d?%d?$') and tonumber(arg)
    if hush[cmd] and select('#',...)>0 then return say('Use //bdim '..cmd..' without arguments.') end
    if select('#',...)>1 or (arg~=nil and arg~='reset' and
        (not which or (arg~='on' and arg~='off' and not percent(level)))) then
        return say(which and ('Use //bdim '..cmd..' [0-100|off|on|reset]') or 'Use //bdim audio [reset]')
    end
    local c=session or identity()
    if not c or not load_native() or not audio_ready(c) then
        return say('Audio needs the character in front. Finish zoning and close settings.')
    end
    if hush[cmd] then
        if c.mode~='auto' then return say('Wait until BattleDim is ready before changing audio.') end
        return shush(c,cmd=='unmute' or cmd=='unshush')
    end
    if arg==nil then return audio_summary(c,which) end
    if c.shush and which then return say('Use //bdim unmute first, or //bdim audio reset for the original mix.') end
    if arg=='reset' then
        reset_audio(c,which,true)
        return audio_summary(c,which)
    end
    if c.mode~='auto' then return say('Wait until BattleDim is ready before changing audio.') end
    set_audio(c,which,level or arg)
end

-- One optional panel per client. Drawing never issues commands. Only a
-- deliberate selection in the focused panel can change a setting.
local hud={enabled=false}
do
    local rows,last,sample,music,effects={}
    local prevState,prevFront,prevBack,prevWeather
    local homeX,homeY=16,160
    local pad,edge,inset=2,2,8
    local px,py,pitch=homeX,homeY,20
    local width,hover,picker,press,dirty,bound
    local ignoreUntil=0
    -- Keep the preferred coordinates separate from the current screen position.
    -- A smaller window can clamp the panel without overwriting its usual home.
    local layout
    local function encode(p)
        return ('hud 1 %s %d %d %d'):format(p.key,p.show and 1 or 0,p.x,p.y)
    end
    function hud.restore(c)
        local p={key=c.key,note=root..c.key..'.hud.txt',show=false,x=homeX,y=homeY}
        local ok,s=pcall(read_note,p,true)
        if ok and s=='clean' then
            p.saved=encode(p) -- No file until the player changes a preference.
        elseif ok and s then
            local key,on,x,y=s:match('^hud 1 (%S+) ([01]) (%d+) (%d+)$')
            if key==c.key and #x<=5 and #y<=5 then
                p.show,p.x,p.y,p.saved=on=='1',tonumber(x),tonumber(y),s
            else
                record(c,'HUD ignored invalid layout. Starting hidden.')
            end
        else
            record(c,'HUD layout unavailable. Starting hidden.')
        end
        layout,hud.enabled,px,py=p,p.show,p.x,p.y
    end
    local function save(c)
        local p=layout
        if not p or not c or p.key~=c.key then return end
        local line=encode(p)
        if line==p.saved then return end
        local ok,written=pcall(mark,p,line)
        if ok and written then p.saved=line;return end
        p.saved=nil
        report(c,'HUD layout write or verification failed.','HUD change is temporary. Check the data folder.')
    end
    local choices={
        front={{'high',9},{'medium',9},{'low',9}},
        back={{'high',6},{'medium',7},{'effects',8},{'low',6}}
    }
    local steps={['music-']=-5,['music+']=5,['effects-']=-5,['effects+']=5}
    local white='\\cs(233,236,243)'
    local aqua='\\cs(125,237,210)'
    local inactive='\\cs(194,202,217)'
    local muted='\\cs(159,168,183)'
    local amber='\\cs(255,198,106)'
    local names={FOREGROUND='Foreground',BACKGROUND='Background',SWITCHING='Switching',WAITING='Waiting'}
    local reset='\\cr'
    local function value(s,color)
        return (color or white)..s..reset
    end
    local function level(n)
        return n and (n..'%') or '--'
    end
    local function center(s,n)
        local left=math.floor((n-#s)/2)
        return (' '):rep(left)..s..(' '):rep(n-left-#s)
    end
    local function cell(label,s,color)
        return label..value(('%'..(12-#label)..'s'):format(s),color)
    end
    local function profileRow(c,front,back)
        if picker then
            local selected=picker=='front' and c.quality or c.background
            local list={}
            for n,option in ipairs(choices[picker]) do
                local key=option[1]
                local label=key=='effects' and 'Effects' or profile_names[key]
                list[n]=value(center(label,option[2]),hover==key and amber or selected==key and aqua or white)
            end
            return table.concat(list)
        end
        local bg=c.background=='effects' and 'Effects' or profile_names[c.background]
        return cell('Front',profile_names[c.quality],hover=='front' and amber or front and aqua or inactive)
            ..'   '..cell('Back',bg,hover=='back' and amber or back and aqua or inactive)
    end
    local function volume(label,key,n,locked)
        if not locked and n and (hover==key..'-' or hover==key..'+') then
            return value('-',hover==key..'-' and amber or inactive)..value(center(level(n),10))
                ..value('+',hover==key..'+' and amber or inactive)
        end
        return cell(label,level(n))
    end
    local function content(c,state)
        local front,back=state=='FOREGROUND',state=='BACKGROUND'
        local applied=front or back
        local title=picker and (picker=='front' and 'Pick Front' or 'Pick Back') or names[state]
        local weather=applied and (c.current[7]==1 and 'On' or 'Off') or '--'
        local temp=front and c.weather~=nil and value(' TEMP',amber) or '     '
        local sound=front and 'Shush' or ''
        if c.shush then
            if c.shush.retry then sound='Retry'
            elseif music==0 and effects==0 then sound=hover=='shush' and 'Unmute' or 'Shushed'
            elseif music and effects then sound='Edited'
            else sound='Shush?' end
        end
        return {
            value('BattleDim')..value(('%18s'):format(title),picker and aqua or applied and muted or amber),
            profileRow(c,front,back),
            volume('Music','music',music,c.shush)..'   '..volume('SFX','effects',effects,c.shush),
            cell('Weather',weather,hover=='weather' and amber or white)..temp
                ..value(('%10s'):format(sound),hover=='shush' and aqua or c.shush and amber or muted)
        }
    end
    -- Like RahvinGS's Lattice display, fit the background to the measured
    -- text. The fixed-width title sets the pitch and width for all rows.
    local pieces,plainOnly,awaitSize={}
    local function removeFrame()
        for name in pairs(pieces) do pcall(windower.prim.delete,name) end
        pieces={}
        for _,t in ipairs(rows) do pcall(t.bg_visible,t,true) end
    end
    local function frame(x,y,w,h)
        local p=windower.prim
        local function rect(id,left,top,width,height,a,r,g,b,visible)
            local name='BattleDimHUD_'..id
            local part=pieces[name]
            if not part then
                p.create(name)
                part={visible=false}
                pieces[name]=part
                p.set_visibility(name,false)
                p.set_color(name,a,r,g,b)
            end
            if part.x~=left or part.y~=top then
                p.set_position(name,left,top)
                part.x,part.y=left,top
            end
            if part.w~=width or part.h~=height then
                p.set_size(name,width,height)
                part.w,part.h=width,height
            end
            visible=visible~=false
            if part.visible~=visible then
                p.set_visibility(name,visible)
                part.visible=visible
            end
        end
        local ix,iy,iw,ih=x+edge,y+edge,w-2*edge,h-2*edge
        local a,b,c=iy+pitch,iy+2*pitch,iy+3*pitch
        local mid=x+math.floor(w/2)
        local front,back=not picker and prevState=='FOREGROUND',not picker and prevState=='BACKGROUND'
        local selected=back and mid+1 or ix
        -- Draw fills first, then the hairlines. The last row is unbroken
        -- to leave room for a weather override and Shush at the same time.
        rect('body',x,y,w,h,214,5,8,13)
        rect('title',ix,iy,iw,pitch,215,28,31,47)
        rect('active',selected,a+1,(back and ix+iw or mid)-selected,pitch-1,165,15,55,55,front or back)
        rect('accent',selected,a+1,2,pitch-1,241,105,219,192,front or back)
        rect('audio',ix,b+1,iw,pitch-1,42,35,43,59)
        local split=picker and b or a
        rect('divider',mid,split+1,1,c-split-1,74,114,127,143)
        rect('section',ix,a,iw,1,98,102,113,136)
        rect('row2',ix,b,iw,1,50,110,116,136)
        rect('row3',ix,c,iw,1,50,110,116,136)
        rect('top',x,y,w,edge,175,123,134,155)
        rect('left',x,iy,edge,ih,165,114,126,147)
        rect('right',ix+iw,iy,edge,ih,148,79,88,110)
        rect('bottom',x,iy+ih,w,edge,148,79,88,110)
        for _,t in ipairs(rows) do if t:bg_visible() then t:bg_visible(false) end end
    end
    local function hideFrame()
        awaitSize=false
        for name,part in pairs(pieces) do
            if part.visible then pcall(windower.prim.set_visibility,name,false) end
            part.visible=false
        end
    end
    local function place(x,y)
        local ui=windower.get_windower_settings()
        local measured,height=rows[1]:extents()
        -- Allow for the previous, empty measurement at 1 FPS. Reserve
        -- space immediately, then fit on the existing focus timer.
        awaitSize=not measured or not height or measured<=2*pad+27*3 or height<=2*pad+7
        if not awaitSize then pitch=math.floor(height) end
        local w=awaitSize and 236 or math.floor(measured)+2*inset
        width=w
        local h=4*pitch+2*edge
        px=math.max(0,math.min(x,ui.ui_x_res-w))
        py=math.max(0,math.min(y,ui.ui_y_res-h))
        for n,t in ipairs(rows) do
            local left,top=px+inset,py+edge+(n-1)*pitch
            local oldX,oldY=t:pos()
            if oldX~=left or oldY~=top then t:pos(left,top) end
        end
        if awaitSize then return end
        if not plainOnly and windower.prim then
            local ok,why=pcall(frame,px,py,w,h)
            if not ok then
                plainOnly=true
                removeFrame()
                record(session,'HUD using plain background: '..tostring(why))
            end
        end
    end
    local function newRow(n)
        local t=require('texts').new('',{
            pos={x=px+inset,y=py+edge+(n-1)*pitch},padding=pad,
            flags={bold=true,draggable=false},
            bg={alpha=214,red=5,green=8,blue=13},
            text={font='Consolas',size=10,red=159,green=168,blue=183,
                stroke={width=1,alpha=165,red=0,green=0,blue=0}}
        })
        rows[n]=t
        return t
    end
    local function cancel()
        if press and press.drag and layout then
            px,py,dirty=layout.x,layout.y,true
        end
        if hover or picker then dirty=true end
        hover,picker,press=nil,nil,nil
    end
    function hud.focus()
        if not hud.enabled then return end
        cancel()
        -- The click that brings a background window forward is not input.
        if native then ignoreUntil=native.ms()+150 end
    end
    local function hide()
        cancel()
        hideFrame()
        for _,t in ipairs(rows) do pcall(t.hide,t) end
        last,sample,music,effects=nil,nil,nil,nil
    end
    local function draw(c,refresh)
        if not c or c.mode~='auto' or leaving or native.ms()<settle then return hide() end
        local front=windower.has_focus()
        local wanted=type(front)=='boolean' and (front and 'FOREGROUND' or 'BACKGROUND')
        local state=(wanted==c.active and wanted) or (c.held and 'WAITING' or 'SWITCHING')
        if state~='FOREGROUND' then cancel() end
        -- Reuse the regular verified settings check for manual sound edits.
        -- Never open audio journals or change settings to populate the panel.
        if refresh or not last or sample~=c.verify then
            local i=same(c)
            if not usable(i) or i.zone~=c.zone then return hide() end
            music,effects=mix_level(channels.music),mix_level(channels.effects)
            sample=c.verify
        elseif not dirty and state==prevState and c.quality==prevFront and c.background==prevBack
            and c.weather==prevWeather then
            if awaitSize then place(layout.x,layout.y) end
            return
        end
        prevState,prevFront,prevBack,prevWeather=state,c.quality,c.background,c.weather
        local text,changed=content(c,state),false
        for n,lineText in ipairs(text) do
            local t=rows[n] or newRow(n)
            if not last or last[n]~=lineText then
                t:text(lineText)
                changed=true
            end
            if not last then t:show() end
        end
        if changed or awaitSize or dirty then
            if press and press.drag then place(px,py) else place(layout.x,layout.y) end
        end
        last,dirty=text,false
        if not bound then
            windower.register_event('mouse',hud.mouse)
            bound=true
        end
    end
    function hud.update(refresh)
        if not hud.enabled then return end
        local ok,why=pcall(draw,session,refresh)
        if ok then return end
        hud.enabled=false
        hide()
        record(session,'HUD disabled: '..tostring(why))
        say('HUD unavailable. Check the BattleDim log. Profiles are unaffected.')
    end
    -- Use the same 27 measured columns for drawing and hit testing. The
    -- profile list replaces one row, so it never extends beyond the frame.
    local function hit(x,y)
        if x<px or x>=px+width or y<py or y>=py+4*pitch+2*edge then return end
        local row=1+math.floor((y-py-edge)/pitch)
        local col=(x-px-inset-pad)*27/(width-2*(inset+pad))
        if row==2 then
            if not picker then return col<13.5 and 'front' or 'back' end
            for _,option in ipairs(choices[picker]) do
                col=col-option[2]
                if col<0 then return option[1] end
            end
        elseif row==3 then
            if col<13.5 then return col<6 and 'music-' or 'music+' end
            return col<21 and 'effects-' or 'effects+'
        elseif row==4 then
            return col<17 and 'weather' or 'shush'
        end
        return 'header'
    end
    local function highlight(target)
        if hover==target then return end
        hover,dirty=target,true
        hud.update()
    end
    local function activate(target,delta)
        local side=picker
        picker,hover,dirty=nil,nil,true
        if target=='front' or target=='back' then
            picker=target
        elseif steps[target] then
            hover=target
            hud.apply(target:sub(1,-2),delta or steps[target])
        elseif target=='weather' or target=='shush' then
            hud.apply(target)
        elseif side and target~='header' then
            hud.apply(side,target)
        end
        hud.update()
    end
    local function pointer(kind,x,y,delta,blocked)
        if blocked then
            local kept=kind==0 and press
            cancel()
            if kept then press={ignore=true} end
            return
        end
        if leaving or prevState~='FOREGROUND' or not session or session.active~='FOREGROUND'
            or windower.has_focus()~=true or native.ms()<ignoreUntil then
            cancel()
            return
        end
        local target=hit(x,y)
        if kind==0 or kind==2 then
            local held=press
            if not held then
                if kind==0 then highlight(target) end
                return
            end
            if kind==2 then press=nil end
            if held.ignore then return kind==2 end
            local dx,dy=x-held.x,y-held.y
            if held.drag or math.abs(dx)>4 or math.abs(dy)>4 then
                held.drag=true
                if picker or hover then
                    picker,hover,dirty=nil,nil,true
                    hud.update()
                end
                if last then
                    place(held.px+dx,held.py+dy)
                    if kind==2 and not awaitSize and usable(same(session)) then
                        layout.x,layout.y=math.floor(px),math.floor(py)
                        save(session)
                    end
                end
            elseif kind==2 and held.target==target and held.side==picker then
                activate(target)
            end
            return true
        elseif kind==1 or kind==3 then
            press=nil
            if not target then
                cancel()
                if dirty then hud.update() end
                return
            end
            -- A double click on Front or Back must not also select a profile.
            if kind==3 and not steps[target] then press={ignore=true};return true end
            press={x=x,y=y,px=px,py=py,target=target,side=picker}
            return true
        elseif kind==10 and steps[target] and not press and delta and delta~=0 then
            activate(target,delta>0 and 5 or -5)
            return true
        end
    end
    function hud.mouse(kind,x,y,delta,blocked)
        if not hud.enabled or not last or awaitSize or not x or not y then return end
        if kind~=0 and kind~=1 and kind~=2 and kind~=3 and kind~=10 then return end
        if not press and not hover and not picker and not hit(x,y) then return end
        local ok,consumed=pcall(pointer,kind,x,y,delta,blocked)
        if ok then return consumed end
        hud.enabled=false
        hide()
        record(session,'HUD mouse disabled: '..tostring(consumed))
        say('HUD input unavailable. You can still use //bdim commands.')
    end
    function hud.hide()
        if rows[1] then pcall(hide) end
    end
    function hud.close(unload)
        hud.enabled=false
        hud.hide()
        layout=nil
        px,py=homeX,homeY
        if unload then
            removeFrame()
            for _,t in ipairs(rows) do pcall(t.destroy,t) end
            rows={}
        end
    end
    function hud.command(...)
        local arg=select(1,...)
        if type(arg)=='string' then arg=arg:lower() end
        if select('#',...)>1 or (arg and arg~='on' and arg~='off' and arg~='reset') then
            return say('Use //bdim hud [on|off|reset]')
        end
        local c,i=identity()
        if not c or not usable(i) or (session and session.key~=c.key) then
            return say('Wait for login and zoning to finish before changing the HUD.')
        end
        if not layout or layout.key~=c.key then hud.restore(c) end
        cancel()
        if arg=='reset' then
            layout.x,layout.y,dirty=homeX,homeY,true
            px,py=homeX,homeY
            if last then hud.update() end
            say('HUD position reset.')
            return save(c)
        end
        hud.enabled=arg=='on' or (arg==nil and not hud.enabled)
        if not hud.enabled then
            hud.hide()
            say('HUD off.')
        else
            hud.update(true)
            if not hud.enabled then return end
            say(last and 'HUD on. Click to change. Drag to move. //bdim hud to hide.' or 'HUD on. Waiting for BattleDim.')
        end
        layout.show=hud.enabled
        save(c)
    end
end

local function from_note(c,s)
    local version,mask,fields=(s or ''):match('^pending (%d+) %S+ (%d+) %d+ %d+ ([%d ]+)$')
    if version=='030' or version=='041' or version=='050' then
        local count=version=='030' and 5 or version=='041' and 6 or #options
        local original=tonumber(mask)
        if not valid(original) then return end
        local view={}
        for field in fields:gmatch('%d+') do
            local n,x=#view+1,tonumber(field)
            if n>count or not allowed(options[n],x) then return end
            view[n]=x
        end
        if #view==count and s==tag(c,original,view,version) then return original,version,view end
        return
    end
    local v=tonumber((s or ''):match('^pending 02[01] %S+ (%d+) '))
    if not valid(v) then return end
    if s==tag(c,v) then return v,'021' end
    if s=='pending 020 '..c.key..' '..v..' '..dim(v) and v~=dim(v) then return v,'020' end
end
-- Older versions could not have applied the partial foreground mask.
local function owned_effect(value,base,version)
    return value==base or value==dim(base)
        or (version~='020' and value==visible(base))
        or ((version=='041' or version=='050') and value==partial(base))
end
local function restore(c,why)
    if not c.saved then return true end
    if not same(c) then return false,'cannot verify owner' end
    local ok,problem=reset_view(c)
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
    if not ok then return false,problem end
    if read_note(c)~=c.saved or not mark(c,'clean') then return false,'check journal' end
    c.saved,c.attempt=nil,nil
    record(c,'RESTORED '..fmt(c.original)..' verified ('..why..')'..describe(c.view))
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
-- Identify the three FFXI editors only when a menu is up. A text draft
-- should never delay a transition.
local function menu_reason(i)
    if i.menu_open==false then return end
    if i.menu_open==true then
        local state=native.menu()
        if state=='other' or state=='gameplay' then return end
        if state=='effects' or state=='misc' or state=='misc2' then return state end
    end
    return 'menu-unknown'
end
local function wait_reason(i)
    if not usable(i) then return 'zone-or-login' end
    return menu_reason(i)
end
-- Explicit, time-limited observation for testing inside the client. Only the
-- classification and two booleans are logged. No user input or raw UI data.
local watching
local function watch_menus()
    if watching then watching=nil;say('MENU WATCH stopped.');return end
    local c,i=identity()
    if not c or not usable(i) or not load_native() then return end
    local v,reason=native.probe()
    if not valid(v) or reason~='ready' then say('MENU WATCH unavailable.');return end
    watching=c
    local deadline=native.ms()+30000
    local previous
    local function sample()
        if watching~=c then return end
        local info=same(c)
        if not usable(info) or info.zone~=i.zone or native.ms()>=deadline then
            watching=nil;record(c,'MENU WATCH ended');return
        end
        local key=table.concat({tostring(info.menu_open),tostring(info.chat_open),native.menu()},'/')
        if key~=previous then
            record(c,'MENU WATCH open/chat/class='..key)
            previous=key
        end
        coroutine.schedule(sample,0.25)
    end
    say('MENU WATCH for 30s. Log only. Auto mode unchanged.')
    sample()
end
local function release(c,why)
    hud.hide()
    -- An unavailable diagnostic clock must never prevent restoration.
    if c.held then pcall(end_wait,c,why) end
    c.stable,c.last,c.active,c.verify,c.weather=nil,nil,nil,nil,nil
    if c.mix or c.shush then reset_audio(c,nil,false) end
    local ok,done,err=pcall(restore,c,why)
    if ok and done then return true end
    session=nil
    local action='Check Effects and Misc. Use //bdim restore on this character in front.'
    report(c,'PENDING - '..tostring(ok and err or 'restore exception')..'. '..action,
        'PENDING - Settings could not be restored. '..action)
    return false
end
local function stop(why)
    local c=session
    if c or why~='new login' then hud.close(why=='unload') end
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
    if not c or not usable(i) or windower.has_focus()~=true then
        say('Return to the character in front, logged in.');return
    end
    local s=read_note(c)
    if s=='clean' then report(c,'No pending recovery.');return end
    local original,version,view=from_note(c,s)
    if not original then report(c,'BLOCKED - unknown journal. Check Effects manually.');return end
    if not load_native() then return end
    local v=native.probe()
    if not valid(v) then say('Cannot read Effects. No change.');return end
    if menu_reason(i) then say('Close Effects, Misc. or the unidentified menu before recovery.');return end
    if not owned_effect(v,original,version) then
        local rows='Original On rows (1-18) = '..positions(original)..'.'
        report(c,'BLOCKED - different setting '..fmt(v)..'. Saved original '..fmt(original)..'. '..rows,
            'BLOCKED - Effects changed. '..rows);return
    end
    if view then
        local ok,err=snapshot(c,view)
        if not ok then report(c,'BLOCKED - '..err..'. Original'..describe(view,true));return end
    end
    c.saved,c.original,c.expected=s,original,v
    if release(c,'manual recovery') then say('Settings restored. Idle.') end
end
local function inspect(mode,loginKey)
    local c,i=identity()
    if not c or not usable(i) then say('Wait for login and zoning to finish.');return end
    if loginKey and c.key~=loginKey then say('BLOCKED - login changed. No change.');return end
    if not load_native() then return end
    local v,why=native.probe()
    if not valid(v) or why~='ready' then
        report(c,'BLOCKED - '..tostring(why)..' ['..native.summary()..']. No change.',
            'BLOCKED - Cannot verify Effects. No change. Check the BattleDim log.');return
    end
    if session then
        if session.key~=c.key then stop('character changed');return end
        local front=windower.has_focus()
        local desired=type(front)=='boolean' and (front and 'FOREGROUND' or 'BACKGROUND')
        local state=session.active
        if not state or state~=desired then
            local reason=menu_reason(i)
            if native.ms()<settle or i.zone~=session.zone then state='WAITING (zone)'
            elseif reason then state='WAITING ('..reason..')'
            else state='WAITING (focus)' end
        end
        local label=session.mode:upper()..' '..state
        local summary=label..' '..fmt(v)..' original '..fmt(session.original)..level_label(session)
        if session.view then
            local live,whyView=read_view()
            local notice=state..' | '..profile_notice(session)
            if not live then report(c,summary..' (unavailable '..whyView..')',notice..' | Settings unavailable');return end
            record(c,summary..describe(live))
            say(notice..' |'..describe(live,true),true)
        else report(c,summary,label) end
        return
    end
    local s=read_note(c)
    if s~='clean' then
        local base,format,view=from_note(c,s)
        -- Continue only a fully verified journal for this identity. Keep
        -- the original on disk until normal verified restoration. There
        -- is no special startup setter, even if the old mask was saved.
        if mode=='auto' and loginKey==c.key and base and format~='020'
            and owned_effect(v,base,format) and read_note(c)==s then
            local ok,err=snapshot(c,view)
            if not ok then report(c,'PENDING - '..err..'. Check //bdim restore.');return end
            c.saved,c.original,c.expected=s,base,v
            c.mode,c.zone=mode,i.zone
            record(c,'RESUME verified journal original '..fmt(base)..' current '..fmt(v)..describe(c.view))
            return c
        end
        if base then
            report(c,'PENDING '..fmt(v)..' original '..fmt(base)..'. Bring forward and use //bdim restore.',
                'PENDING - Bring this window forward and use //bdim restore.')
        else report(c,'BLOCKED - cannot verify journal. No change.') end
        return
    end
    if not mode then
        report(c,'READY '..fmt(v)..' ['..native.summary()..']. Idle. //lua reload BattleDim to restart.',
            'Idle. //lua reload BattleDim to restart.');return
    end
    if mode=='auto' then
        local ok,err=snapshot(c)
        if not ok then report(c,'BLOCKED - '..err..'. No change.');return end
    end
    c.mode,c.zone,c.original,c.expected=mode,i.zone,v,v
    return c
end
local function eligible(c,i,front)
    return usable(i) and i.zone==c.zone and not menu_reason(i)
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
    local target=effect_target(c,front)
    local ok,needs=check_view(c,front)
    if not ok then stop(needs);return end
    if target~=v or needs then
        local s=tag(c,c.original,c.view)
        if read_note(c)~=(c.saved or 'clean') then stop('journal changed');return end
        if c.saved~=s then
            -- Promote a verified earlier journal before using new targets.
            if not mark(c,s) then stop('check recovery journal');return end
            c.saved=s
        end
        -- A slow disk write, a new window or a menu can invalidate the choice.
        local w,g,ch=native.focus()
        local wanted=front and 'self' or 'other'
        if w~=wanted or g~=wanted or ch~=0 or not eligible(c,same(c),front) then
            c.stable=nil;return
        end
        -- A focus change between setters invalidates the previous profile.
        -- The next tick uses per-field readbacks and finishes in either direction.
        c.active=nil
    end
    if target~=v then
        local level=profile(c,front)
        local fn
        if front then
            fn=level=='high' and native.show or level=='medium' and native.partial or native.hide
        else
            fn=level=='low' and native.apply or level=='medium' and native.bgpartial or native.bgshow
        end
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
    if needs then
        local applied,whyView=set_view(c,front)
        if not applied then
            if whyView~='retry' then stop('switch '..whyView) end
            c.stable=nil;return
        end
    end
    c.active,c.stable,c.last=state,nil,nil
    c.verify=native.ms()+2000
    record(c,state..' verified '..fmt(target)..' original '..fmt(c.original)..describe(c.current)..level_label(c)..(v==target and not needs and ' (unchanged)' or ''))
end
-- Weather overrides last for this foreground visit only. Also handle a
-- missed focus event and a very short trip through another window.
local function clear_weather(c)
    if c.weather==nil then return end
    c.weather=nil
    c.active,c.stable,c.last=nil,nil,nil
end
local function poll(c)
    if leaving then return end
    local now=native.ms()
    local front=windower.has_focus()
    if front==false and c.weather~=nil then clear_weather(c) end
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
        elseif native.probe()~=c.expected then stop('setting changed')
        elseif c.view then
            local checked,why=check_view(c,front)
            if not checked then stop(why) end
        end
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
        if hud.enabled and session==c then hud.update() end
        if session==c and not pcall(schedule,c) then stop('scheduler error') end
    end, c.active=='BACKGROUND' and 0.5 or 0.25)
end
-- Keep ordinary profile changes compatible with earlier clients. Startup
-- requests and replies have a separate namespace and never select a profile
-- on a running client. Only the two profile names are shared or saved.
local wire={high='BattleDim:1:high',medium='BattleDim:1:medium',low='BattleDim:1:low'}
local bgwire={high='BattleDim:1:bg:high',medium='BattleDim:1:bg:medium',
    low='BattleDim:1:bg:low',effects='BattleDim:1:bg:effects'}
local startup={}
do
    local file={note=root..'defaults.txt'}
    local function saved()
        local ok,s=pcall(read_note,file,true)
        if ok and s=='clean' then return 'high','low','factory' end
        if ok and s then
            local front,back=s:match('^profiles 1 (%l+) (%l+)$')
            if wire[front] and bgwire[back] then return front,back,'saved' end
        end
        return 'high','low','fallback'
    end
    function startup.command(action,...)
        if type(action)=='string' then action=action:lower() end
        if select('#',...)~=0 or (action and action~='save' and action~='reset') then
            return say('Use //bdim defaults | defaults save | defaults reset')
        end
        local front,back='high','low'
        if not action then
            local source
            front,back,source=saved()
            local prefix=source=='fallback' and 'Cannot read defaults. Fallback: ' or 'Startup: '
            return say(prefix..profile_notice({quality=front,background=back}))
        elseif action=='save' then
            if not session or session.mode~='auto' or not usable(same(session)) then
                return say('Wait for an active BattleDim session before saving profiles.')
            end
            front,back=session.quality,session.background
        end
        local ok,written=pcall(mark,file,'profiles 1 '..front..' '..back)
        if not ok or not written then return say('Cannot save startup profiles. Check the data folder.') end
        say((action=='save' and 'Startup saved. ' or 'Startup reset. ')..
            profile_notice({quality=front,background=back})..'. Current session unchanged.')
    end

    -- Use the existing one-second login stability check as the reply window.
    -- A new request invalidates replies from an interrupted login or zone.
    local sequence=0
    function startup.ask(token)
        sequence=sequence+1
        token.id=('%d-%d-%d'):format(os.time(),math.floor(os.clock()*1000),sequence)
        token.votes={}
        pcall(windower.send_ipc_message,'BattleDim:2:ask:'..token.id)
    end
    function startup.receive(message)
        if type(message)~='string' or #message>96 or message:sub(1,12)~='BattleDim:2:' then return end
        local c=session
        if c and c.mode=='auto' then
            local id=message:match('^BattleDim:2:ask:(%d+%-%d+%-%d+)$')
            if id and usable(same(c)) then
                pcall(windower.send_ipc_message,'BattleDim:2:state:'..id..':'..c.quality..':'..c.background)
            end
        elseif boot and boot.id then
            local id,front,back=message:match('^BattleDim:2:state:(%d+%-%d+%-%d+):(%l+):(%l+)$')
            if id~=boot.id or not wire[front] or not bgwire[back] then return end
            local pair=front..':'..back
            boot.votes[pair]=(boot.votes[pair] or 0)+1
        end
    end
    function startup.resolve(token)
        -- Prefer the most common complete pair. Break ties consistently,
        -- starting with the emergency setting. Never mix unrelated replies.
        local front,back,source
        local best=0
        for _,f in ipairs({'low','medium','high'}) do
            for _,b in ipairs({'low','effects','medium','high'}) do
                local votes=token.votes[f..':'..b] or 0
                if votes>best then front,back,best,source=f,b,votes,'peer' end
            end
        end
        if not front then front,back,source=saved() end
        -- Explicit commands during startup win on the side(s) they changed.
        if token.quality or token.background then source=source..'+command' end
        return token.quality or front,token.background or back,source
    end
end
local function start(mode,loginKey,quality,background)
    local c=inspect(mode,loginKey)
    if not c then return end
    if mode=='auto' then
        c.quality=quality or 'high'
        c.background=background or 'low'
        hud.restore(c)
    end
    session=c
    local settings=mode=='auto' and (' front '..fmt(effect_target(c,true))..' back '..fmt(effect_target(c,false))..level_label(c)) or ''
    local ready=mode:upper()..' READY '..c.name..' original '..fmt(c.original)..settings
    record(c,ready..describe(c.view)..'. //bdim stop')
    say(mode=='auto' and ('Ready! '..profile_notice(c)) or (mode:upper()..' ready. //bdim stop'),true)
    if mode=='auto' then
        for name in pairs(channels) do
            local s=read_note(mix_file(c,name),true)
            if s and s~='clean' then
                report(c,'AUDIO PENDING '..name..'. Check //bdim audio and use //bdim '..name..' reset.')
            end
        end
    end
    schedule(c)
end
local function queue_login(name)
    if boot or session then return end
    local token={}
    boot=token
    local attempts,key,zone=0
    local function check()
        if boot~=token or session then return end
        attempts=attempts+1
        local ok,c,i=pcall(identity)
        if ok and c and usable(i) and (not name or name=='' or name==c.name) then
            if key==c.key and zone==i.zone then
                boot=nil
                local front,back,source=startup.resolve(token)
                record(c,'STARTUP '.._addon.version..' - stable login profiles='..source)
                local good=pcall(start,'auto',key,front,back)
                if not good then
                    if session then stop('startup error') end
                    report(c,'BLOCKED - startup error. Check //bdim status.')
                end
                return
            end
            key,zone=c.key,i.zone
            startup.ask(token)
        else
            key,zone=nil,nil
            token.id,token.votes=nil,nil
        end
        if attempts>=120 or not pcall(coroutine.schedule,check,1) then
            boot=nil
            say('No stable login. Once in game, check //bdim status or //lua reload BattleDim.')
        end
    end
    coroutine.schedule(check,4)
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
-- Never forward a received choice or restart an explicitly stopped client.
local profiles,backgrounds={},{}
for level,message in pairs(wire) do profiles[message]=level end
for level,message in pairs(bgwire) do backgrounds[message]=level end

-- A normal High or Medium request only changes the active window. Low is
-- the emergency shortcut and clears any background override, even on repeat.
local function select_profile(c,level,back)
    if back then c.background=level
    else
        c.quality=level
        if level=='low' then c.background='low' end
    end
end
local function choose(level,back,remote)
    local c=session
    if not c then
        if boot then select_profile(boot,level,back)
        elseif not remote then
            local initial={}
            select_profile(initial,level,back)
            start('auto',nil,initial.quality,initial.background)
        end
        return
    end
    if c.mode~='auto' then return end
    local prevFront,prevBack=c.quality,c.background
    local hadWeather=not back and c.weather~=nil
    if hadWeather then clear_weather(c) end
    select_profile(c,level,back)
    record(c,'PROFILE requested'..level_label(c)..' source='..(remote and 'ipc' or 'local')..
        ' scope='..(back and 'background' or 'foreground'))
    if not hadWeather and prevFront==c.quality and prevBack==c.background then return end
    -- Invalidate only the affected side. A pending transition reads the
    -- newest choice after the existing menu, zone and stable-focus checks.
    if (c.active=='FOREGROUND' and prevFront~=c.quality) or
       (c.active=='BACKGROUND' and prevBack~=c.background) then
        c.active,c.stable,c.last=nil,nil,nil
    end
    if not c.active then poll(c) end
end
listen('ipc message',function(message)
    if profiles[message] then choose(profiles[message],false,true)
    elseif backgrounds[message] then choose(backgrounds[message],true,true)
    else startup.receive(message) end
end)
-- Local visibility shortcut. Never broadcast it or write outside the
-- normal switch path (including the journal, menu and focus checks).
local function weather(...)
    local arg=select(1,...)
    if type(arg)=='string' then arg=arg:lower() end
    if select('#',...)>1 or (arg~=nil and arg~='on' and arg~='off') then
        say('Use //bdim weather [on|off]');return
    end
    local c=session
    if not c or c.mode~='auto' or windower.has_focus()~=true or not eligible(c,same(c),true) then
        say('Weather needs an active client in front. Wait for login and close settings.');return
    end
    local normal=c.quality=='high' and 1 or 0
    local desired=arg=='on' and 1 or arg=='off' and 0 or 1-(c.weather or normal)
    if desired~=(c.weather or normal) then
        c.weather=desired~=normal and desired or nil
        c.active,c.stable,c.last=nil,nil,nil
        record(c,'WEATHER requested '..desired..level_label(c)..' local')
        poll(c)
    end
    if session~=c then return end
    local label=desired==1 and 'On' or 'Off'
    local reason=c.weather~=nil and 'temporary in this window' or 'profile'
    say('Weather '..label..' ('..reason..(c.active=='FOREGROUND' and ').' or ', waiting for focus).'))
end
local function command(cmd,...)
    cmd=(cmd or 'status'):lower()
    -- Old startup scripts may still send this, even during login or recovery.
    if cmd=='auto' then return end
    if cmd=='defaults' then startup.command(...);return end
    if cmd=='hud' then
        if not pcall(hud.command,...) then say('HUD command failed. Try //bdim hud off.') end
        return
    end
    if cmd=='weather' then weather(...);return end
    if channels[cmd] or cmd=='audio' or hush[cmd] then
        if not pcall(audio_command,cmd,...) then
            report(session,'AUDIO error. Check //bdim audio and use //bdim audio reset.')
        end
        if hud.enabled then hud.update(true) end
        return
    end
    if cmd=='status' and boot then
        say('STARTING - waiting for a stable login. //bdim stop to cancel.')
        return
    end
    if wire[cmd] or cmd=='bg' then
        local back=cmd=='bg'
        local level=cmd
        if back then
            level=select(1,...)
            if type(level)=='string' then level=level:lower() end
            if select('#',...)~=1 or not bgwire[level] then
                say('Use //bdim bg high | medium | effects | low');return
            end
        elseif select('#',...)>0 then say('Use //bdim high | medium | low');return end
        if session and session.mode~='auto' then say('Finish the diagnostic first. //bdim stop');return end
        choose(level,back,false)
        if not boot and (not session or session.mode~='auto') then return end
        local sent,result=pcall(windower.send_ipc_message,back and bgwire[level] or wire[level])
        say((back and 'Background ' or 'Profile ')..level..
            (sent and result~=false and ' sent to AUTO clients.' or ' local only. IPC failed.'))
        return
    end
    if cmd=='test' or cmd=='focus' or cmd=='stop' or cmd=='restore' then boot=nil end
    if cmd=='menus' then watch_menus()
    elseif cmd=='test' or cmd=='focus' then start(cmd)
    elseif cmd=='stop' then
        if session then stop('manual') else hud.close();inspect() end
    elseif cmd=='restore' then manual()
    elseif cmd=='status' then inspect()
    else say('//bdim high | medium | low | bg | defaults | hud | weather | music | effects | shush | unmute | audio | stop | status | restore | test | focus | menus') end
end
listen('addon command',command)
-- Mouse and keyboard share all validation, IPC and restoration logic.
function hud.apply(key,arg)
    local c=session
    if not c or c.mode~='auto' or c.active~='FOREGROUND' or not eligible(c,same(c),true) then return end
    if key=='front' then command(arg)
    elseif key=='back' then command('bg',arg)
    elseif key=='weather' or key=='shush' then command(key)
    elseif channels[key] and not c.shush and audio_ready(c) then
        local input=audio_input(c,key)
        if not input then return end
        local target=math.max(0,math.min(100,input.current+arg))
        if target~=input.current then
            set_audio(c,key,target,input)
            hud.update(true)
        end
    end
end
listen('load',function()
    local i=windower.ffxi.get_info()
    if i and i.logged_in then queue_login() end
end)
listen('gain focus',function()
    hud.focus()
    if not session then return end
    session.stable=nil
    if session.mode~='auto' then clear_cycle('focus')
    elseif windower.has_focus()==true then poll(session) end
end)
listen('lose focus',function()
    hud.focus()
    if session then session.stable=nil;clear_weather(session) end
end)
-- Observe transitions only. Never modify, send or cancel packets.
windower.register_event('outgoing chunk',function(id,original,modified,injected,blocked)
    if injected then return end
    -- Windower's logout request is visible before the logout callback
    -- can lose the player's identity. Observe only, never edit the chunk.
    if id==0x0E7 and not blocked then
        local bytes=type(modified)=='string' and modified or original
        local kind=type(bytes)=='string' and bytes:byte(7)
        if kind==1 or kind==3 then
            boot=nil
            stop(kind==3 and 'shutdown request' or 'logout request')
        end
    elseif id==0x00D then
        leaving=true
        clear_cycle('leaving zone')
    elseif id==0x00C and leaving then arrival('loaded') end
end)
windower.register_event('incoming chunk',function(id,_,_,injected)
    if id==0x00A and leaving and not injected then arrival('incoming zone') end
end)
listen('zone change',function() arrival('zone') end)
listen('logout',function() watching=nil;boot=nil;stop('logout');leaving=true end)
listen('unload',function() watching=nil;boot=nil;stop('unload') end)
listen('login',function(name)
    boot=nil
    watching=nil
    stop('new login')
    leaving=false
    if native then settle=native.ms()+2000 end
    queue_login(name)
end)
