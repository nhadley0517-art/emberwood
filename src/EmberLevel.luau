-- Emberwood level: a 232 x 56 tile map (16 px tiles) and everything standing in it.
local Art = require('EmberArt')
export type Stamp = { x: number, y: number, pix: Art.Pix, front: boolean }
export type Thing = { kind: string, x: number, y: number, a: number, b: number, s: string }
export type Level = { W: number, H: number, solid: { [number]: number }, back: { [number]: number }, plank: { [number]: boolean }, stamps: { Stamp }, things: { Thing } }

local Level = {}
local W, H = 232, 56

function Level.build(S: { [string]: Art.Spr }): Level
  local L: Level = { W = W, H = H, solid = {}, back = {}, plank = {}, stamps = {}, things = {} }
  local function fill(x0: number, x1: number, y0: number, y1: number, m: number)
    for y = y0, y1 - 1 do for x = x0, x1 - 1 do L.solid[y * W + x] = m end end
  end
  local function back(x0: number, x1: number, y0: number, y1: number, m: number)
    for y = y0, y1 - 1 do for x = x0, x1 - 1 do L.back[y * W + x] = m end end
  end
  local function ground(x0: number, x1: number, y: number, m: number) fill(x0, x1, y, H, m) end
  local function plat(x0: number, x1: number, y: number)
    for x = x0, x1 - 1 do L.plank[y * W + x] = true end
  end
  local function add(kind: string, tx: number, ty: number, a: number?, b: number?, s: string?)
    table.insert(L.things, { kind = kind, x = math.floor(tx * 16), y = math.floor(ty * 16), a = a or 0, b = b or 0, s = s or "" })
  end
  -- stamp with its bottom centre standing on (tx, ty)
  local function stamp(p: Art.Pix, tx: number, ty: number, front: boolean?)
    table.insert(L.stamps, { x = math.floor(tx * 16 - p.w / 2), y = math.floor(ty * 16 - p.h), pix = p, front = front or false })
  end
  local function sparks(x0: number, y0: number, n: number, dx: number, arc: number)
    for i = 0, n - 1 do
      local t = if n > 1 then i / (n - 1) else 0
      add("spark", x0 + i * dx, y0 - math.sin(t * math.pi) * arc)
    end
  end

  ------------------------------------------------------------ 1: The Sunlit Ruins
  ground(0, 14, 50, 1)
  ground(14, 22, 48, 1)
  fill(0, 1, 30, 50, 1)
  ground(25, 40, 49, 1)
  plat(29, 33, 46)
  plat(34, 38, 43)
  ground(40, 46, 46, 1)
  ground(46, 64, 50, 1)
  fill(50, 56, 44, 49, 1)
  ground(64, 88, 48, 1)
  plat(65, 69, 42)
  plat(70, 74, 39)
  back(27, 39, 45, 49, 1)
  back(58, 61, 45, 50, 1)
  add("start", 4, 50)
  add("sign", 6.2, 50, 0, 0, "[A] [D] RUN    [SPACE] JUMP / ARROW KEYS WORK TOO")
  add("sign", 9.4, 50, 0, 0, "[CLICK] OR [J] ATTACK / HIT 3 TIMES IN A ROW. THE THIRD HIT IS THE BIG ONE")
  add("dummy", 11.4, 50)
  add("sign", 19, 48, 0, 0, "[SPACE] AGAIN IN THE AIR / DOUBLE JUMP. HOLD IT LONGER TO GO HIGHER")
  add("sign", 27, 49, 0, 0, "[W] + ATTACK HITS UPWARD / IN THE AIR, [S] + ATTACK STRIKES DOWN AND BOUNCES YOU")
  add("sign", 47.4, 50, 0, 0, "[SHIFT] SLIDE / FITS THROUGH LOW GAPS. NOTHING CAN HURT YOU MID-SLIDE")
  add("sign", 82, 48, 0, 0, "4 EMBERS WILL RELIGHT / THE GREAT BRAZIER")
  sparks(9, 48.6, 4, 1, 0)
  sparks(21.5, 46, 5, 1, 1.6)
  sparks(30, 45, 3, 1, 0)
  sparks(52, 49.4, 4, 1, 0)
  sparks(51, 43, 5, 1, 0)
  sparks(66, 41, 3, 1, 0)
  sparks(77, 46.4, 5, 1, 0)
  add("ember", 36, 42)
  add("ember", 72, 37.6)
  add("slime", 34, 49)
  add("slime", 44, 46)
  add("shroom", 62.4, 50)
  add("moss", 76, 48)
  add("fire", 85.5, 48)

  ------------------------------------------------------------ 2: The Drowned Bridge
  ground(88, 94, 48, 2)
  fill(94, 110, 47, 49, 2)
  fill(112, 114, 49, H, 2)
  fill(124, 134, 47, 49, 2)
  fill(127, 137, 51, H, 2)
  ground(145, 153, 45, 2)
  plat(155, 158, 38)
  plat(159, 163, 36)
  ground(166, 176, 48, 2)
  add("sign", 91, 48, 0, 0, "MIND THE WATER / IT IS COLD AND RUDE")
  add("moss", 103, 47)
  add("slime", 108, 47)
  add("mover", 116, 47, 122 * 16, 0)
  add("slime", 127, 47)
  add("bat", 131, 43)
  add("crumble", 136, 46)
  add("crumble", 139.2, 45.5)
  add("crumble", 142.4, 45)
  add("shroom", 151, 45)
  add("slime", 147.5, 45)
  add("mover", 156, 48, 0, 45 * 16)
  add("mover", 161.5, 46, 0, 49 * 16)
  add("bat", 160, 43)
  add("fire", 173, 48)
  sparks(96, 45.6, 6, 1.2, 0)
  sparks(109.5, 45.5, 5, 1, 1.6)
  sparks(116, 45, 5, 1.5, 0)
  sparks(136, 44, 3, 3.2, 0)
  sparks(130, 50.2, 4, 1, 0)
  sparks(156, 37, 3, 2.4, 0)
  sparks(155, 43, 5, 1.6, 0.6)
  add("ember", 128.4, 50)
  add("ember", 161, 34.8)

  ------------------------------------------------------------ 3: The Cold Tower
  ground(176, 232, 48, 3)
  fill(188, 190, 0, 45, 3)
  fill(226, 228, 0, 48, 3)
  back(188, 228, 12, 48, 3)
  -- floor A
  fill(190, 213, 39, 41, 3)
  plat(221, 226, 45)
  plat(216, 220, 42)
  fill(201, 206, 34, 38, 3)
  plat(190, 193, 35)
  plat(194, 197, 32)
  -- floor B
  fill(197, 206, 30, 32, 3)
  fill(214, 226, 30, 32, 3)
  -- floor C
  fill(190, 214, 21, 23, 3)
  plat(222, 226, 17)
  plat(190, 194, 17)
  plat(195, 198, 14)
  -- roof
  fill(202, 226, 11, 13, 3)
  plat(198, 202, 11)
  add("sign", 180, 48, 0, 0, "THE COLD TOWER / IT FORGOT ITS FIRE")
  add("moss", 206, 48)
  add("bat", 200, 44)
  sparks(194, 46.6, 5, 1.2, 0)
  sparks(217, 41, 3, 1, 0)
  add("moss", 196, 39)
  add("slime", 209, 39)
  sparks(202, 38.4, 4, 1, 0)
  add("bat", 195, 35)
  add("fire", 199, 30)
  add("slime", 203, 30)
  add("crumble", 208, 30)
  add("crumble", 211.6, 29.6)
  sparks(207, 28.4, 5, 1.4, 0.8)
  add("moss", 220, 30)
  add("ember", 224.6, 28.6)
  add("mover", 217.5, 29.6, 0, 20.6 * 16)
  sparks(217.5, 28, 4, 0, 0)
  for i = 0, 3 do add("spark", 217.5, 27.6 - i * 1.7) end
  add("ember", 224.6, 15.6)
  add("fire", 209, 21)
  add("moss", 199, 21)
  add("bat", 204, 18)
  add("bat", 194, 14)
  sparks(191, 16, 3, 1, 0)
  sparks(195.6, 13, 2, 1, 0)
  add("brazier", 214, 11)

  ------------------------------------------------------------ scenery
  local r = Art.hash
  -- trees and columns behind the path
  local trees = { { 3, 50, 74, 96 }, { 12, 50, 58, 78 }, { 17.5, 48, 86, 112 }, { 43, 46, 66, 86 }, { 48, 50, 48, 70 }, { 66.5, 48, 80, 104 }, { 79, 48, 92, 118 }, { 86, 48, 60, 84 } }
  for i, t in trees do stamp(Art.tree(1, t[3], t[4], i), t[1], t[2] + 0.3) end
  local cols = { { 8, 50, 12, 62, 1 }, { 10.4, 50, 12, 40, 1 }, { 28, 49, 14, 74, 0 }, { 38.6, 49, 14, 74, 0 }, { 60, 50, 12, 50, 1 }, { 71.9, 48, 16, 140, 0 }, { 83.6, 48, 12, 44, 1 } }
  for i, c in cols do stamp(Art.column(1, c[3], c[4], c[5] == 1, i), c[1], c[2]) end
  stamp(Art.arch(1, 96, 92, 14, 22, 3), 33.4, 49)
  stamp(Art.arch(1, 72, 74, 13, 18, 5), 76, 48)
  for i, t in { { 89.5, 48, 90, 120 }, { 148, 45, 96, 128 }, { 168, 48, 84, 116 }, { 175, 48, 74, 104 } } do stamp(Art.tree(2, t[3], t[4], i + 20), t[1], t[2] + 0.3) end
  -- the bridge stands on arches
  for i = 0, 1 do stamp(Art.arch(2, 128, 118, 12, 20, i + 8), 98 + i * 8, 56.3) end
  stamp(Art.arch(2, 160, 118, 14, 22, 12), 129, 56.3)
  for _, x in { 95, 101.5, 109, 125, 133 } do stamp(Art.column(2, 8, 22, x == 109, x), x, 47) end
  stamp(Art.column(2, 14, 88, true, 4), 118, 56)
  stamp(Art.column(2, 12, 100, true, 9), 141, 56)
  -- tower windows, banners and torches
  for i, w in { { 195, 46, 0 }, { 202, 46, 1 }, { 211, 46, 0 }, { 219, 39.8, 1 }, { 209, 37, 0 }, { 199, 37.6, 0 }, { 200.5, 28.6, 1 }, { 220, 28.6, 0 }, { 210.5, 27.6, 0 }, { 196, 19.8, 0 }, { 204, 19.8, 1 }, { 212, 18.6, 0 }, { 221, 24.6, 0 } } do
    stamp(Art.window(w[3] == 1), w[1], w[2])
  end
  for _, b in { { 198.4, 45 }, { 206.6, 45 }, { 215, 45 }, { 194.5, 28 }, { 204, 28.4 }, { 200, 19 }, { 208, 19 }, { 216.4, 36 } } do stamp(S.banner.pix, b[1], b[2]) end
  for _, t in { { 186.6, 45.2 }, { 192, 45.4 }, { 208.8, 45.4 }, { 222, 42.6 }, { 214.6, 37 }, { 206, 36.8 }, { 192, 33 }, { 199, 28 }, { 206.6, 28 }, { 223, 28 }, { 214.8, 25 }, { 210, 19 }, { 201.6, 19 }, { 192, 19 }, { 192, 14.6 }, { 209, 8.6 }, { 219, 8.6 } } do
    if t[2] < 10 then stamp(Art.column(3, 6, 28, false, 2), t[1], 11) end
    stamp(S.torch.pix, t[1], t[2] + 0.4)
    add("torch", t[1], t[2] - 0.35)
  end
  stamp(Art.column(3, 10, 40, true, 5), 178, 48)
  stamp(Art.column(3, 10, 66, false, 6), 186.6, 48)
  -- undergrowth on every open surface, kept inside the ledge it grows on
  local function open(x: number, y: number): boolean return x >= 0 and x < W and L.solid[y * W + x] ~= nil and L.solid[(y - 1) * W + x] == nil end
  local function room(x: number, y: number): (number, number)
    local a, b = x, x + 1
    while x - a < 5 and open(a - 1, y) do a -= 1 end
    while b - x < 6 and open(b, y) do b += 1 end
    return a, b
  end
  local function grow(p: Art.Pix, tx: number, x: number, y: number, dy: number, front: boolean?)
    local a, b = room(x, y)
    local half = p.w / 32 + 0.07
    if half * 2 > b - a then return end
    stamp(p, math.max(a + half, math.min(b - half, tx)), y + dy, front)
  end
  local function bush(m: number, w: number, h: number, tx: number, x: number, y: number)
    local a, b = room(x, y)
    grow(Art.bush(m, math.min(w, (b - a) * 16 - 4), h, x), tx, x, y, 0.15)
  end
  for x = 1, W - 2 do
    for y = 1, H - 1 do
      local m = L.solid[y * W + x]
      if m and not L.solid[(y - 1) * W + x] and not (m == 3 and L.back[(y - 1) * W + x]) then
        local h, px = r(x, y + 77), x + 0.2 + r(x, y) * 0.6
        if m == 1 then
          if h < 0.2 then bush(1, 22 + math.floor(r(x, 5) * 26), 12 + math.floor(r(x, 6) * 12), px, x, y)
          elseif h < 0.36 then grow(S.fern.pix, px, x, y, 0.1)
          elseif h < 0.52 then grow(S.sprig.pix, px, x, y, 0.1, true)
          elseif h < 0.86 then grow((if h < 0.64 then S.flower1 elseif h < 0.76 then S.flower2 else S.flower3).pix, px, x, y, 0.1, h < 0.7) end
        elseif m == 2 then
          if h < 0.22 then bush(2, 24 + math.floor(r(x, 5) * 24), 10 + math.floor(r(x, 6) * 10), px, x, y)
          elseif h < 0.5 then grow(S.reed.pix, px, x, y, 0.1)
          elseif h < 0.66 then grow(S.fern.pix, px, x, y, 0.1, true) end
        elseif h < 0.3 then bush(3, 20, 8, px, x, y) end
      end
    end
  end
  return L
end

return Level
