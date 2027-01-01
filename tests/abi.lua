-- SPDX-License-Identifier: GPL-3.0-or-later
package.cpath = './libs/?.dll'
local m = require('_battledim060')
assert(m.version == '0.6.0' and type(m.ms())=='number')
-- The test process has no game. No attempts to change settings.
local allowed={self=true,other=true,none=true,unknown=true}
local win,gui,changed=m.focus()
assert(allowed[win] and allowed[gui] and (changed==0 or changed==1))
local a,b=m.probe()
assert(a==nil and b=='no-ffxi',tostring(b))
assert(m.menu()=='unknown')
assert(m.summary()=='G0 S0 I0 P0')
assert(type(m.apply)=='function' and type(m.show)=='function'
       and type(m.bgshow)=='function' and type(m.bgpartial)=='function'
       and type(m.restore)=='function' and type(m.hide)=='function' and type(m.partial)=='function')
print('PASS x86 LuaCore module load, clock, no-ffxi and exported interface')
for _,fn in ipairs({m.apply,m.show,m.hide,m.partial,m.bgshow,m.bgpartial,m.restore}) do
    for _,x in ipairs({false, '0', -1, 262144, 1.5, 0/0, math.huge}) do
        local v,e,called=fn(x)
        assert(v==nil and e=='invalid-original' and called==0)
        v,e,called=fn(0,x)
        assert(v==nil and e=='invalid-expected' and called==0)
    end
    local v,e,called=fn()
    assert(v==nil and e=='invalid-original' and called==0)
    for _,x in ipairs({0,1,0x1dc00,131070,131072,0x3dc00,262143}) do
        v,e,called=fn(x)
        assert(v==nil and e=='invalid-expected' and called==0)
        v,e,called=fn(x,x)
        assert(v==nil and e=='no-ffxi' and called==0)
    end
end
print('PASS native binding and argument validation')
local function failed(expected, fn, ...)
    local v,e,called=fn(...)
    assert(v==nil and e==expected, tostring(e)..' expected '..expected)
    if fn==m.visual or fn==m.volume then assert(called==nil) else assert(called==0) end
end
assert(type(m.visual)=='function' and type(m.front)=='function'
       and type(m.medium)=='function' and type(m.low)=='function'
       and type(m.bghigh)=='function' and type(m.bgmedium)=='function'
       and type(m.back)=='function' and type(m.reset)=='function')
local setters={m.front,m.medium,m.low,m.back,m.bghigh,m.bgmedium,m.reset}
for _,fn in ipairs({m.visual,m.front,m.medium,m.low,m.back,m.bghigh,m.bgmedium,m.reset}) do
    failed('invalid-id',fn)
    for _,key in ipairs({false,'58',0,9,10,57,61,65,146,199,201,58.5,-1,math.huge,0/0}) do
        failed('invalid-id',fn,key,0,0)
    end
end
for _,spec in ipairs({{58,0,2},{60,25,51},{62,0,25},{63,0,1},{64,0,3},{200,0,1},{59,0,1}}) do
    local key,low,high=spec[1],spec[2],spec[3]
    failed('no-ffxi',m.visual,key)
    for _,fn in ipairs(setters) do
        failed('invalid-original',fn,key)
        failed('invalid-expected',fn,key,low)
        for _,x in ipairs({false,tostring(low),low-1,high+1,low+0.5,0/0,math.huge}) do
            failed('invalid-original',fn,key,x,low)
            failed('invalid-expected',fn,key,low,x)
        end
        for original=low,high do
            failed('no-ffxi',fn,key,original,original)
        end
    end
end
for _,fn in ipairs(setters) do
    failed('invalid-expected',fn,60,25,51)
    failed('invalid-expected',fn,60,32,33)
    failed('no-ffxi',fn,60,51,50)
    failed('no-ffxi',fn,60,51,38)
    failed('no-ffxi',fn,60,51,25)
    failed('no-ffxi',fn,58,2,0)
    failed('no-ffxi',fn,62,25,13)
    failed('invalid-expected',fn,62,25,12)
end
print('PASS visual ABI - high, medium and low in both focus states, blur, weather, model 51 restore and no game')
assert(type(m.volume)=='function' and type(m.setvolume)=='function'
       and type(m.resetvolume)=='function')
for _,fn in ipairs({m.volume,m.setvolume,m.resetvolume}) do
    failed('invalid-id',fn)
    for _,key in ipairs({false,'9',-1,0,8,9.5,11,58,59,64,72,146,168,175,200,math.huge,0/0}) do
        failed('invalid-id',fn,key,0,100)
    end
end
for _,key in ipairs({9,10}) do
    failed('no-ffxi',m.volume,key)
    for _,fn in ipairs({m.setvolume,m.resetvolume}) do
        failed('invalid-expected',fn,key)
        failed('invalid-target',fn,key,0)
        for _,x in ipairs({false,'0','100',-1,101,1.5,0/0,math.huge}) do
            failed('invalid-expected',fn,key,x,100)
            failed('invalid-target',fn,key,0,x)
        end
        for value=0,100 do
            failed('no-ffxi',fn,key,value,100-value)
        end
    end
end
print('PASS audio ABI - only effects and music, integer levels 0-100 and no game')
