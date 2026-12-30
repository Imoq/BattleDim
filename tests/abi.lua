-- SPDX-License-Identifier: GPL-3.0-or-later
package.cpath = './libs/?.dll'
local m = require('_battledim023')
assert(m.version == '0.2.3' and type(m.ms())=='number')
-- The test process has no game. No attempts to change settings.
local allowed={self=true,other=true,none=true,unknown=true}
local win,gui,changed=m.focus()
assert(allowed[win] and allowed[gui] and (changed==0 or changed==1))
local a,b=m.probe()
assert(a==nil and b=='no-ffxi',tostring(b))
assert(m.menu()=='unknown')
assert(m.summary()=='G0 S0 I0 P0')
assert(type(m.apply)=='function' and type(m.show)=='function' and type(m.restore)=='function')
print('PASS x86 LuaCore module load, clock, no-ffxi and exported interface')
for _,fn in ipairs({m.apply,m.show,m.restore}) do
    for _,x in ipairs({false, '0', -1, 262144, 1.5, 0/0, math.huge}) do
        local v,e,called=fn(x)
        assert(v==nil and e=='invalid-original' and called==0)
        v,e,called=fn(0,x)
        assert(v==nil and e=='invalid-expected' and called==0)
    end
    local v,e,called=fn()
    assert(v==nil and e=='invalid-original' and called==0)
    for _,x in ipairs({0,1,131070,131072,262143}) do
        v,e,called=fn(x)
        assert(v==nil and e=='invalid-expected' and called==0)
        v,e,called=fn(x,x)
        assert(v==nil and e=='no-ffxi' and called==0)
    end
end
print('PASS native binding and argument validation')
