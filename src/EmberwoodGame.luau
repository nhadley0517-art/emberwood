-- Emberwood: a small pixel platformer that runs entirely inside Rive.
local Art = require('EmberArt')
local Level = require('EmberLevel')

type Spr = Art.Spr
type Body = { x: number, y: number, vx: number, vy: number, hw: number, h: number, ground: boolean, wall: boolean }
type Enemy = { kind: string, x: number, y: number, vx: number, vy: number, hw: number, h: number, ground: boolean, wall: boolean, hp: number, face: number, t: number, mode: number, flash: number, hx: number, hy: number, dead: boolean, lx: number, ly: number, hitId: number, show: number, full: number }
type Plat = { kind: string, x: number, y: number, hw: number, x0: number, y0: number, x1: number, y1: number, t: number, dx: number, dy: number, mode: number, lx: number, ly: number }
type Item = { kind: string, x: number, y: number, got: boolean, t: number, s: string, a: number }
type Part = { x: number, y: number, vx: number, vy: number, life: number, t: number, col: number, size: number, g: number }
type Popup = { text: string, x: number, y: number, t: number, col: number }
type Keys = { left: boolean, right: boolean, up: boolean, down: boolean, jump: boolean, attack: boolean, slide: boolean, mouse: boolean, pause: boolean }
type Job = () -> ()
type Chunk = { img: Image? }
type TextImg = { img: Image?, w: number }
type State = {
  ctx: Context, S: { [string]: Spr }, L: Level.Level, sampler: ImageSampler,
  jobs: { Job }, jobTotal: number, chunks: { [number]: Chunk }, bg: { [string]: Image? }, glow: { [string]: Image? },
  dots: { [number]: Image? }, relics: { Art.Pix }, titles: { [string]: TextImg }, urgent: number, texts: { [string]: TextImg },
  mode: string, time: number, clock: number, acc: number, banner: string, bannerSub: string, bannerT: number,
  p: Body, face: number, coyote: number, buffer: number, air: number, slideT: number, sliding: boolean, inv: number,
  atk: number, atkT: number, atkBuf: number, atkHit: boolean, atkAim: boolean, atkId: number, combo: number, comboT: number, slideBuf: number, slideCd: number, slideAge: number, getUp: number, stun: number, flip: number, ghostT: number,
  ghosts: { { x: number, y: number, f: number, t: number } }, hits: { { x: number, y: number, t: number, big: boolean, a: number } }, ghostImg: Image?, slash: { Spr }, slashBig: { Spr },
  grump: { Spr }, boss: Boss?, B: { robe: { Spr }, helm: Spr, bell: Spr, fist: Spr, ice: Spr }, wall: number, gleam: number, practice: boolean,
  waves: { { x: number, dir: number, t: number } }, ice: { { x: number, y: number, vy: number, t: number } }, orbs: { { x: number, y: number, vx: number, vy: number, t: number, back: boolean } },
  aimX: number, aimY: number, alpha: number, plx: number, ply: number, pcx: number, pcy: number, dlx: number, dly: number, lead: number, camY: number, paused: boolean,
  hearts: number, sparks: number, sparkTotal: number, embers: number, emberTotal: number, run: number, land: number, still: number, drop: number, on: Plat?,
  safeX: number, safeY: number, campX: number, campY: number, fade: number, fadeDir: number, fadeWhy: string,
  enemies: { Enemy }, plats: { Plat }, items: { Item }, parts: { Part }, popups: { Popup }, trail: { { x: number, y: number, f: number } }, dogX: number, dogY: number, dogF: number, dogRun: boolean, dogRide: Plat?, dogOff: number, hopT: number, hopD: number, hopX: number, hopY: number, hopTX: number, hopTY: number,
  cx: number, cy: number, shake: number, freeze: number, zone: number, zoneMix: { number }, endT: number, dawn: number, sfxN: number, lit: boolean,
  keys: Keys, prev: Keys, ext: Keys, pad: Keys, touch: { [number]: string }, touchUI: boolean, seed: number, hint: string, hintT: number,
}
type Boss = { x: number, y: number, hp: number, full: number, show: number, st: string, t: number, n: number, k: number, last: string, face: number, flash: number, rage: boolean, hitId: number, dir: number, sx: number,
  ax: number, ay: number, bx: number, by: number, br: number, lx: number, ly: number, lax: number, lay: number, lbx: number, lby: number, lbr: number }
type Game = { st: State? }

local floor, sin, cos, min, max, abs, sqrt = math.floor, math.sin, math.cos, math.min, math.max, math.abs, math.sqrt
local VW, VH, T, CH = 400, 225, 16, 128
local VIEW = 960 / VW
local DT = 1 / 120
local WATER = 52 * 16 + 3
local NEED = 4
local INK = 0x1B1C30

local function noKeys(): Keys
  return { left = false, right = false, up = false, down = false, jump = false, attack = false, slide = false, mouse = false, pause = false }
end
-- screen pixels per game pixel. Everything is placed on whole screen pixels, so motion is fine-grained and even
local SN = 5
local function sn(v: number): number return floor(v * SN + 0.5) / SN end
local function lerpTo(a: number, b: number, k: number): number return a + (b - a) * k end
local function rnd(g: State): number
  g.seed = (g.seed * 16807 + 11) % 2147483647
  return g.seed / 2147483647
end
local function sfx(g: State, id: number)
  g.sfxN += 1
  local vm = g.ctx:viewModel()
  local n = if vm then vm:getNumber('sfx') else nil
  if n then n.value = (g.sfxN % 900) * 100 + id end
end
local function part(g: State, x: number, y: number, vx: number, vy: number, life: number, col: number, size: number?, grav: number?)
  if #g.parts < 220 then table.insert(g.parts, { x = x, y = y, vx = vx, vy = vy, life = life, t = 0, col = col, size = size or 1, g = grav or 0 }) end
end
local function burst(g: State, x: number, y: number, n: number, cols: { number }, speed: number)
  for i = 1, n do
    local a, v = rnd(g) * 6.283, speed * (0.4 + rnd(g) * 0.8)
    part(g, x, y, cos(a) * v, sin(a) * v - speed * 0.4, 0.3 + rnd(g) * 0.4, cols[i % #cols + 1], if rnd(g) > 0.5 then 2 else 1, 260)
  end
end
local FIRE = { 0xFFF3B0, 0xFFC23D, 0xFF7A2F, 0xD9483B }
local DUST = { { 0xF3E3B4, 0x9BE35F }, { 0xA6A97A, 0xA9CB45 }, { 0x98A8CC, 0x747DA0 } }

---------------------------------------------------------------- collision
local function solidT(g: State, tx: number, ty: number): boolean
  if tx < 0 or tx >= g.L.W then return true end
  if ty >= g.L.H then return false end
  if ty < 0 then ty = 0 end -- a wall that touches the top of the map has no top
  return g.L.solid[ty * g.L.W + tx] ~= nil
end
local function boxHit(g: State, x0: number, y0: number, x1: number, y1: number): boolean
  for ty = floor(y0 / T), floor((y1 - 0.001) / T) do
    for tx = floor(x0 / T), floor((x1 - 0.001) / T) do
      if solidT(g, tx, ty) then return true end
    end
  end
  return false
end
-- moves a body through the map, one axis at a time. y is the feet
local function move(g: State, b: Body, dt: number, planks: boolean): Plat?
  local nx = b.x + b.vx * dt
  b.wall = false
  if boxHit(g, nx - b.hw, b.y - b.h, nx + b.hw, b.y) then
    b.wall = true
    if b.vx > 0 then nx = floor((nx + b.hw) / T) * T - b.hw - 0.01 else nx = (floor((nx - b.hw) / T) + 1) * T + b.hw + 0.01 end
    if boxHit(g, nx - b.hw, b.y - b.h, nx + b.hw, b.y) then nx = b.x end
    b.vx = 0
  end
  b.x = nx
  local oy = b.y
  local ny = b.y + b.vy * dt
  b.ground = false
  local on: Plat? = nil
  if boxHit(g, b.x - b.hw, ny - b.h, b.x + b.hw, ny) then
    if b.vy > 0 then ny = floor(ny / T) * T; b.ground = true else ny = (floor((ny - b.h) / T) + 1) * T + b.h end
    b.vy = 0
  elseif b.vy >= 0 and planks then
    local ty = floor(ny / T)
    if ty * T >= oy - 0.01 then
      for tx = floor((b.x - b.hw) / T), floor((b.x + b.hw - 0.01) / T) do
        if g.L.plank[ty * g.L.W + tx] then ny = ty * T; b.vy = 0; b.ground = true end
      end
    end
    for _, q in g.plats do
      if q.mode < 2 and abs(b.x - q.x) < q.hw + b.hw - 1 and oy <= q.y - min(0, q.dy) + 3 and ny >= q.y - 0.01 then
        ny = q.y; b.vy = 0; b.ground = true; on = q
      end
    end
  end
  b.y = ny
  return on
end

---------------------------------------------------------------- setup
local function spawnThings(g: State, all: boolean)
  g.enemies = {}
  if all then g.plats = {}; g.items = {}; g.sparkTotal = 0; g.emberTotal = 0 end
  for _, t in g.L.things do
    if t.kind == "slime" or t.kind == "moss" or t.kind == "bat" or t.kind == "dummy" then
      local m, b, d = t.kind == "moss", t.kind == "bat", t.kind == "dummy"
      local hp = if m then 4 elseif b then 1 else 2
      table.insert(g.enemies, { kind = t.kind, x = t.x, y = t.y, vx = 0, vy = 0, hw = if m then 11 elseif b then 6 else 7, h = if d then 18 elseif m then 17 elseif b then 9 else 11, ground = false, wall = false, hp = hp, full = hp, lx = t.x, ly = t.y, hitId = 0, show = 0, face = -1, t = Art.hash(t.x, t.y) * 2, mode = 0, flash = 0, hx = t.x, hy = t.y, dead = false })
    elseif all then
      if t.kind == "mover" then
        table.insert(g.plats, { kind = "mover", x = t.x, y = t.y, hw = 20, x0 = t.x, y0 = t.y, x1 = if t.a > 0 then t.a else t.x, y1 = if t.b > 0 then t.b else t.y, lx = t.x, ly = t.y, t = 0, dx = 0, dy = 0, mode = 0 })
      elseif t.kind == "crumble" then
        table.insert(g.plats, { kind = "crumble", x = t.x, y = t.y, hw = 14, x0 = t.x, y0 = t.y, x1 = t.x, y1 = t.y, lx = t.x, ly = t.y, t = 0, dx = 0, dy = 0, mode = 0 })
      elseif t.kind == "start" then
        g.p.x, g.p.y, g.campX, g.campY, g.safeX, g.safeY = t.x, t.y, t.x, t.y, t.x, t.y
        g.dogX, g.dogY = t.x - 18, t.y
      else
        table.insert(g.items, { kind = t.kind, x = t.x, y = t.y, got = false, t = Art.hash(t.x, t.y) * 6, s = t.s, a = 0 })
        if t.kind == "spark" then g.sparkTotal += 1 elseif t.kind == "ember" then g.emberTotal += 1 end
      end
    end
  end
end
-- one leap for the pup, onto a lift or off it again
local function dogHop(g: State, x: number, y: number)
  g.hopT, g.hopX, g.hopY, g.hopTX, g.hopTY = 0, g.dogX, g.dogY, x, y
  g.hopD = max(0.24, min(0.5, sqrt((x - g.dogX) ^ 2 + (y - g.dogY) ^ 2) / 210))
  g.trail = {}
end
-- after a teleport there is nothing to blend from
local function settle(g: State)
  local p = g.p
  g.atk, g.atkBuf, g.comboT, g.stun, g.flip, g.lead, g.camY = 0, 0, 0, 0, 0, 0, p.y
  g.ghosts, g.hits = {}, {}
  g.dogRide, g.hopD = nil, 0
  g.cx = max(0, min(g.L.W * T - VW, p.x - VW / 2))
  g.cy = max(0, min(g.L.H * T - VH, p.y - 138))
  g.plx, g.ply, g.pcx, g.pcy, g.dlx, g.dly = p.x, p.y, g.cx, g.cy, g.dogX, g.dogY
end
local function newRun(g: State)
  spawnThings(g, true)
  g.p.vx, g.p.vy = 0, 0
  g.hearts, g.sparks, g.embers, g.clock, g.endT, g.dawn, g.lit = 4, 0, 0, 0, 0, 0, false
  g.trail, g.parts, g.popups = {}, {}, {}
  g.zone, g.face, g.sliding, g.inv = 0, 1, false, 0
  g.on, g.boss, g.wall, g.gleam = nil, nil, 0, 0
  g.waves, g.ice, g.orbs = {}, {}, {}
  settle(g)
end

local function bakeChunk(g: State, cx: number, cy: number)
  local L = g.L
  local x0, y0 = cx * CH, cy * CH
  local n = CH // T
  local any = false
  for ty = cy * n - 1, cy * n + n do
    for tx = cx * n, cx * n + n - 1 do
      local i = ty * L.W + tx
      if L.solid[i] or L.back[i] or L.plank[i] then any = true end
    end
  end
  local st: { Level.Stamp } = {}
  for _, s in L.stamps do
    if s.x < x0 + CH and s.x + s.pix.w > x0 and s.y < y0 + CH and s.y + s.pix.h > y0 then table.insert(st, s); any = true end
  end
  if not any then g.chunks[cy * 100 + cx] = { img = nil }; return end
  local p = Art.newPix(CH, CH)
  local b = p.b
  for ty = 0, n - 1 do
    for tx = 0, n - 1 do
      local m = L.back[(cy * n + ty) * L.W + cx * n + tx]
      if m then
        for y = 0, T - 1 do
          for x = 0, T - 1 do
            local wx, wy = x0 + tx * T + x, y0 + ty * T + y
            -- meadow ruins have a crumbled top edge
            if m == 3 or L.back[((wy - 14) // T) * L.W + wx // T] or (wy % T) > Art.vnoise(wx, 5, 9) * 15 then
              buffer.writeu32(b, ((ty * T + y) * CH + tx * T + x) * 4, Art.abgr(Art.backStone(m, wx, wy)))
            end
          end
        end
      end
    end
  end
  for _, s in st do if not s.front then Art.blit(p, s.pix, s.x - x0, s.y - y0) end end
  local W = L.W
  for ty = 0, n - 1 do
    for tx = 0, n - 1 do
      local gx, gy = cx * n + tx, cy * n + ty
      local m = L.solid[gy * W + gx]
      if m then
        local up, dn, lf, rt = 0, 0, 0, 0
        while up < 3 and (L.solid[(gy - up - 1) * W + gx]) do up += 1 end
        while dn < 3 and (gy + dn + 1 >= L.H or L.solid[(gy + dn + 1) * W + gx]) do dn += 1 end
        while lf < 3 and (gx - lf - 1 < 0 or L.solid[gy * W + gx - lf - 1]) do lf += 1 end
        while rt < 3 and (gx + rt + 1 >= W or L.solid[gy * W + gx + rt + 1]) do rt += 1 end
        local seam = if gx > 84 and gx < 92 then 88 * T elseif gx > 172 and gx < 180 then 176 * T else 0
        -- open air round the corner lights the stone too, so ground under a wall is still ground
        local near: { { number } } = {}
        local function air(ox: number, oy: number): boolean
          local ax, ay = gx + ox, gy + oy
          return ax >= 0 and ax < W and ay >= 0 and ay < L.H and not L.solid[ay * W + ax]
        end
        for oy = -3, 3 do
          for ox = -3, 3 do
            if ox ~= 0 and oy ~= 0 and air(ox, oy) and not air(ox - math.sign(ox), oy) and not air(ox, oy - math.sign(oy)) then
              table.insert(near, { ox * T, oy * T })
            end
          end
        end
        local function side(dir: number): number
          for i = 1, 2 do
            local ax = gx + i * dir
            if ax < 0 or ax >= W or not L.solid[gy * W + ax] then return 9 end
            local u = 0
            while u < 3 and L.solid[(gy - u - 1) * W + ax] do u += 1 end
            if u < 3 then return u end
          end
          return 9
        end
        local under = if up > 0 and gy > 3 then max(side(-1), side(1)) else 9
        if up + dn + lf + rt >= 12 and seam == 0 and #near == 0 and under == 9 then
          -- buried too deep to see: one flat colour, and now and then a relic
          local c = Art.abgr(Art.mats[m].deep)
          for y = 0, T - 1 do
            for x = 0, T - 1 do buffer.writeu32(b, ((ty * T + y) * CH + tx * T + x) * 4, c) end
          end
          local h = Art.hash(gx * 7 + gy, gy * 13 + 500)
          if h > 0.84 then Art.blit(p, g.relics[m * 4 - 4 + (gx * 3 + gy * 5 + floor(h * 97)) % 4 + 1], tx * T, ty * T + 2) end
          continue
        end
        for y = 0, T - 1 do
          for x = 0, T - 1 do
            if seam > 0 then
              -- one kind of stone crumbles into the next
              local a = if seam == 88 * T then 1 else 2
              m = if (gx * T + x - seam) / 96 + 0.5 + (Art.vnoise(gx * T + x, gy * T + y, 9) - 0.5) * 0.5 > Art.bay(x, y) * 0.6 + 0.2 then a + 1 else a
            end
            local dd = 9999
            for _, q in near do
              local qx = if q[1] < 0 then x - q[1] - T + 1 else q[1] - x
              local qy = if q[2] < 0 then y - q[2] - T + 1 else q[2] - y
              dd = min(dd, qx * qx + qy * qy)
            end
            local c = Art.stone(m, gx * T + x, gy * T + y, if under < 9 then min(up * T + y, max(11, under * T + y)) else up * T + y, lf * T + x, rt * T + T - 1 - x, dn * T + T - 1 - y, sqrt(dd))
            buffer.writeu32(b, ((ty * T + y) * CH + tx * T + x) * 4, Art.abgr(c))
          end
        end
      else
        local below, above = L.solid[(gy + 1) * W + gx], L.solid[(gy - 1) * W + gx]
        for x = 0, T - 1 do
          local wx = gx * T + x
          if below and not (below == 3 and L.back[gy * W + gx]) then
            local hh = floor(Art.hash(wx, 3) * 4.6 * Art.vnoise(wx, 9, 6))
            for q = 0, hh - 1 do Art.pset(p, tx * T + x, ty * T + T - 1 - q, Art.mats[below].top[if q == hh - 1 then 1 else 2]) end
          end
          if above and above < 3 then
            local ln = floor(Art.hash(wx // 2, 13) ^ 4 * 18)
            for q = 0, min(ln, T) - 1 do Art.pset(p, tx * T + x, ty * T + q, Art.mats[above].top[if q > ln - 3 then 3 else 4]) end
          end
        end
      end
      if L.plank[gy * W + gx] then Art.blit(p, g.S.plank.pix, tx * T, ty * T) end
    end
  end
  for _, s in st do if s.front then Art.blit(p, s.pix, s.x - x0, s.y - y0) end end
  -- bake torchlight straight into the stones
  for _, t in L.things do
    if t.kind == "torch" and t.x > x0 - 60 and t.x < x0 + CH + 60 and t.y > y0 - 60 and t.y < y0 + CH + 60 then
      for y = max(0, t.y - 58 - y0), min(CH - 1, t.y + 58 - y0) do
        for x = max(0, t.x - 58 - x0), min(CH - 1, t.x + 58 - x0) do
          local dx, dy = x + x0 - t.x, y + y0 - t.y
          local k = 1 - sqrt(dx * dx + dy * dy) / 58
          if k > 0 then
            local c = buffer.readu32(b, (y * CH + x) * 4)
            if c ~= 0 then
              local q = floor(k * 4 + Art.bay(x, y)) / 4 * 0.42
              local rgb = bit32.band(c, 255) * 65536 + bit32.band(c, 0xFF00) + bit32.band(bit32.rshift(c, 16), 255)
              buffer.writeu32(b, (y * CH + x) * 4, Art.abgr(Art.mix(rgb, 0xFF9A3D, q)))
            end
          end
        end
      end
    end
  end
  g.chunks[cy * 100 + cx] = { img = Art.toImage(p) }
end

local function init(self: Game, context: Context): boolean
  local S = Art.sprites()
  local g: State = {
    ctx = context, S = S, L = Level.build(S), sampler = ImageSampler('clamp', 'clamp', 'nearest'),
    jobs = {}, jobTotal = 0, chunks = {}, bg = {}, glow = {}, dots = {}, relics = {}, titles = {}, urgent = 0, texts = {},
    mode = "load", time = 0, clock = 0, acc = 0, banner = "", bannerSub = "", bannerT = 0,
    p = { x = 0, y = 0, vx = 0, vy = 0, hw = 5, h = 17, ground = true, wall = false }, face = 1, coyote = 0, buffer = 0, air = 0, slideT = 0, sliding = false, inv = 0,
    atk = 0, atkT = 0, atkBuf = 0, atkHit = false, atkAim = false, atkId = 0, combo = 0, comboT = 0, slideBuf = 0, slideCd = 0, slideAge = 0, getUp = 0, stun = 0, flip = 0, ghostT = 0,
    ghosts = {}, hits = {}, ghostImg = Art.ghost(S.slide2, 0xFFC23D), slash = {}, slashBig = {},
    grump = { Art.grump(0), Art.grump(1), Art.grump(2), Art.grump(3), Art.grump(4), Art.grump(5), Art.grump(6), Art.grump(7), Art.grump(8), Art.grump(9), Art.grump(10) }, boss = nil, B = { robe = { Art.robe(0), Art.robe(1), Art.robe(2), Art.robe(3) }, helm = Art.bell(34, 32, true), bell = Art.bell(36, 30, false), fist = Art.fist(), ice = Art.icicle() }, wall = 0, gleam = 0, practice = false,
    waves = {}, ice = {}, orbs = {},
    aimX = 0, aimY = 0, alpha = 1, plx = 0, ply = 0, pcx = 0, pcy = 0, dlx = 0, dly = 0, lead = 0, camY = 0, paused = false,
    hearts = 4, sparks = 0, sparkTotal = 0, embers = 0, emberTotal = 0, run = 0, land = 0, still = 0, drop = 0, on = nil,
    safeX = 0, safeY = 0, campX = 0, campY = 0, fade = 0, fadeDir = 0, fadeWhy = "",
    enemies = {}, plats = {}, items = {}, parts = {}, popups = {}, trail = {}, dogX = 0, dogY = 0, dogF = 1, dogRun = false, dogRide = nil, dogOff = 0, hopT = 0, hopD = 0, hopX = 0, hopY = 0, hopTX = 0, hopTY = 0,
    cx = 0, cy = 0, shake = 0, freeze = 0, zone = 0, zoneMix = { 1, 0, 0 }, endT = 0, dawn = 0, sfxN = 0, lit = false,
    keys = noKeys(), prev = noKeys(), ext = noKeys(), pad = noKeys(), touch = {}, touchUI = false, seed = 4242, hint = "", hintT = 0,
  }
  for m = 1, 3 do for k = 1, 4 do table.insert(g.relics, Art.relic(k, m)) end end
  for i = 1, 3 do
    table.insert(g.slash, Art.slash(32, -0.5, 2.4, 13, i))
    table.insert(g.slashBig, Art.slash(42, -0.9, 2.6, 18, i))
  end
  newRun(g)
  local function job(f: Job) table.insert(g.jobs, f) end
  local function bg(name: string, f: () -> Art.Pix) job(function() g.bg[name] = Art.toImage(f()) end) end
  local last, tall = (g.L.W * T) // CH, (g.L.H * T) // CH
  local function strip(a: number, b: number)
    for cx = a, b do for cy = tall, 0, -1 do job(function() bakeChunk(g, cx, cy) end) end end
  end
  job(function()
    g.glow.warm = Art.glow(56, 0xFF9A3D)
    g.glow.small = Art.glow(22, 0xFFB347)
    g.glow.pale = Art.glow(18, 0xBFE8A0)
    g.glow.cold = Art.glow(44, 0x3A9AE0)
  end)
  bg("sky1", function() return Art.sky(1) end)
  bg("leaf1", function() return Art.foliage(1) end)
  bg("far1", function() return Art.ridge(145, 7, { 0xC9F0C0, 0xA9E0C0, 0x8FD0BE, 0x8FD0BE }, 0xA9DEC4, 3, 5, { 0xF2F3CE, 0xBFE0C6, 0x9CD0C0 }) end)
  bg("mid1", function() return Art.ridge(168, 9, { 0xB5E886, 0x79CC74, 0x4DAF7A, 0x3C9480, 0x3C9480 }, 0x55A88C, 8, 4, { 0xFBEFC6, 0xB9C9A4, 0x6FA596 }) end)
  bg("near1", function() return Art.ridge(205, 10, { 0x5FBF63, 0x37946A, 0x2A7668, 0x215C62, 0x215C62 }, 0x1D4F5A, 15, 2, { 0xE9DBAF, 0x7DA594, 0x3F7F7C }) end)
  strip(0, 4)
  strip(5, 11)
  bg("sky2", function() return Art.sky(2) end)
  bg("leaf2", function() return Art.foliage(2) end)
  bg("far2", function() return Art.trunks(9, 13, 0xB4BE84, 0xA3AE78, 0x98A471, 0xBAC48A, 5, 22) end)
  bg("mid2", function() return Art.trunks(6, 24, 0x8F9C66, 0x748356, 0x64744D, 0x9BA872, 11, 26) end)
  bg("near2", function() return Art.trunks(3, 38, 0x5F7048, 0x46573D, 0x384834, 0x6E7F52, 17, 26) end)
  strip(12, 20)
  bg("sky3", function() return Art.sky(3) end)
  bg("leaf3", function() return Art.foliage(3) end)
  bg("far3", function() return Art.towers(9, 185, 0x5B74A4, 0x4B6294, 0x425786, 0x5B78A2, 3) end)
  bg("mid3", function() return Art.towers(6, 208, 0x43588A, 0x33457A, 0x2A396A, 0x3A4F80, 9) end)
  bg("near3", function() return Art.ridge(213, 9, { 0x3C4E80, 0x2A3868, 0x222C58, 0x1C2348, 0x1C2348 }, 0x1A2042, 21, 3, { 0x4C6094, 0x2E3E70, 0x222E5A }) end)
  strip(21, last)
  -- everything is built up front, so nothing is left to stutter over while playing
  g.jobTotal = #g.jobs
  self.st = g
  return true
end

---------------------------------------------------------------- game rules
local function hurt(g: State, dir: number)
  -- a slide is a dodge: nothing can touch you while it lasts
  if g.inv > 0 or g.mode ~= "play" or g.sliding then return end
  g.hearts -= 1
  g.inv, g.shake, g.freeze, g.stun = 1.3, 3, 0.06, 0.22
  g.p.vx, g.p.vy = dir * 130, -170
  g.sliding, g.atk = false, 0
  g.p.h = 17
  sfx(g, 7)
  burst(g, g.p.x, g.p.y - 9, 10, { 0xD9483B, 0xF6EBC2 }, 90)
  if g.hearts <= 0 then g.fadeDir, g.fadeWhy = 1, "dead" end
end
local CASTLE = 184 * T
local FLAP = { 1, 2, 3, 2 }
local MOTH = { "moth1", "moth2", "moth3", "moth4", "moth5", "moth6" }
local GLOW = { "lamp1", "lamp2", "lamp3", "lamp4", "lamp5", "lamp6" }
local function hitEnemy(g: State, e: Enemy, dir: number, dmg: number, heavy: boolean)
  if e.dead then return end
  e.flash = 0.13
  g.freeze = max(g.freeze, if heavy then 0.075 else 0.035)
  if heavy then g.shake = max(g.shake, 1.6) end
  local ix, iy = e.x - dir * e.hw * 0.5, e.y - e.h * 0.55
  table.insert(g.hits, { x = ix, y = iy, t = 0, big = heavy, a = rnd(g) * 1.5 })
  for i = 1, (if heavy then 9 else 5) do
    local a = (rnd(g) - 0.5) * 1.7 + (if dir < 0 then math.pi elseif dir > 0 then 0 else -1.57)
    local v = (if heavy then 170 else 120) * (0.5 + rnd(g))
    part(g, ix, iy, cos(a) * v, sin(a) * v - 30, 0.18 + rnd(g) * 0.16, FIRE[i % 3 + 1], if i % 3 == 0 then 2 else 1, 200)
  end
  sfx(g, if heavy then 16 else 6)
  if e.kind == "dummy" then
    e.vx, e.t = (if dir == 0 then 1 else dir) * (if heavy then 1 else 0.55), 0
    return
  end
  e.hp -= dmg
  e.show = 2.5
  -- a charging mossback only stops for a heavy hit
  local tough = e.kind == "moss" and e.mode == 2 and not heavy
  if not tough then
    e.vx, e.vy = dir * (if heavy then 190 else 95), if heavy then -150 else -80
    e.mode, e.t = 3, if heavy then 0.7 else 0.38
  end
  if e.hp <= 0 then
    e.dead = true
    sfx(g, 17)
    local cols = if e.kind == "slime" then { 0x4FC9B0, 0xC8FFF0, 0x8FDC5C } elseif e.kind == "moss" then { 0x86B83F, 0xB0A49A, 0xE4F58A } elseif e.hx > CASTLE then { 0x565C8C, 0xFFC23D, 0xFF7A2F } else { 0xF6EBC2, 0xD0B48A, 0xFF7A2F }
    burst(g, e.x, e.y - e.h / 2, 20, cols, 140)
    for _ = 1, (if e.kind == "moss" then 5 else 2) do
      table.insert(g.items, { kind = "drop", x = e.x, y = e.y - 8, got = false, t = 0, s = "", a = (rnd(g) - 0.5) * 120 })
    end
  end
end

-- attacks. 1, 2, 3 = the combo, 4 = upward, 5 = downward in the air, 6 = out of a slide
type Move = { len: number, on: number, off: number, x0: number, x1: number, y0: number, y1: number, dmg: number, heavy: boolean, push: number }
local MOVES: { Move } = {
  { len = 0.24, on = 0.035, off = 0.13, x0 = -6, x1 = 34, y0 = -27, y1 = 5, dmg = 1, heavy = false, push = 60 },
  { len = 0.24, on = 0.035, off = 0.13, x0 = -6, x1 = 34, y0 = -27, y1 = 5, dmg = 1, heavy = false, push = 60 },
  { len = 0.40, on = 0.10, off = 0.21, x0 = -12, x1 = 43, y0 = -36, y1 = 7, dmg = 2, heavy = true, push = 120 },
  { len = 0.28, on = 0.03, off = 0.15, x0 = -24, x1 = 24, y0 = -50, y1 = -8, dmg = 1, heavy = false, push = 0 },
  { len = 0.36, on = 0.03, off = 0.30, x0 = -16, x1 = 16, y0 = -10, y1 = 24, dmg = 1, heavy = false, push = 0 },
  { len = 0.30, on = 0.02, off = 0.18, x0 = -10, x1 = 38, y0 = -20, y1 = 5, dmg = 2, heavy = true, push = 0 },
}

---------------------------------------------------------------- the Snuffer
local GY, AX0, AX1, ACX = 11 * T, 202 * T, 226 * T, 214 * T
local COLD = { 0xE8FDFF, 0x7FE8FF, 0x3AA0D8, 0x2B4E9A }

local function newBoss(y: number): Boss
  return { x = ACX, y = y, hp = 150, full = 150, show = 150, st = "enter", t = 0, n = 0, k = 0, last = "", face = -1, flash = 0, rage = false, hitId = 0, dir = 1, sx = ACX,
    ax = ACX - 40, ay = y - 30, bx = ACX, by = y - 70, br = 0, lx = ACX, ly = y, lax = ACX - 40, lay = y - 30, lbx = ACX, lby = y - 70, lbr = 0 }
end
local function clearShots(g: State) g.waves, g.ice, g.orbs = {}, {}, {} end
local function startScene(g: State, at: number)
  g.mode, g.endT, g.lit, g.boss = "scene", at, false, nil
  g.sliding, g.p.h, g.atk = false, 17, 0
  clearShots(g)
end
local function bossGo(b: Boss, st: string) b.st, b.t, b.n = st, 0, 0 end

local function hurtBoss(g: State, b: Boss, dmg: number, x: number, y: number, heavy: boolean)
  if b.hp <= 0 or b.st == "enter" or b.st == "roar" or b.st == "die" then return end
  b.hp = max(0, b.hp - dmg)
  b.flash = 0.08
  g.freeze = max(g.freeze, if heavy then 0.06 else 0.025)
  if heavy then g.shake = max(g.shake, 1.6) end
  table.insert(g.hits, { x = x, y = y, t = 0, big = heavy, a = rnd(g) * 1.5 })
  burst(g, x, y, if heavy then 9 else 5, { 0xFFFFFF, 0xFFC23D, 0x7FE8FF }, 120)
  sfx(g, if heavy then 16 else 6)
  if b.hp <= 0 then
    bossGo(b, "die")
    clearShots(g)
    g.freeze, g.shake = 0.25, 5
    sfx(g, 22)
  elseif not b.rage and b.hp <= b.full * 0.5 then
    b.rage = true
    bossGo(b, "roar")
    clearShots(g)
    sfx(g, 22)
  end
end
-- called while a swing is live, with its reach in world space
local function swingBoss(g: State, x0: number, x1: number, y0: number, y1: number, m: Move): boolean
  local b = g.boss
  if not b then return false end
  for _, o in g.orbs do
    if not o.back and o.x + 7 > x0 and o.x - 7 < x1 and o.y + 7 > y0 and o.y - 7 < y1 then
      o.back, o.t = true, 0
      g.freeze = max(g.freeze, 0.05)
      table.insert(g.hits, { x = o.x, y = o.y, t = 0, big = true, a = rnd(g) })
      sfx(g, 24)
    end
  end
  if b.hitId ~= g.atkId and b.x + 19 > x0 and b.x - 19 < x1 and b.y > y0 and b.y - 74 < y1 then
    b.hitId = g.atkId
    hurtBoss(g, b, m.dmg, max(x0 + 4, min(x1 - 4, b.x + (rnd(g) - 0.5) * 12)), max(b.y - 66, min(b.y - 8, (y0 + y1) / 2)), m.heavy)
    return b.st ~= "enter" and b.st ~= "die"
  end
  return false
end

local function stepBoss(g: State, dt: number)
  local b, p = g.boss, g.p
  if not b then return end
  b.lx, b.ly, b.lax, b.lay, b.lbx, b.lby, b.lbr = b.x, b.y, b.ax, b.ay, b.bx, b.by, b.br
  b.t += dt
  b.flash = max(0, b.flash - dt)
  b.show += (b.hp - b.show) * min(1, dt * 3)
  local function to(a: number, z: number, k: number): number return a + (z - a) * (1 - math.exp(-dt * k)) end
  local st, t, R = b.st, b.t, b.rage
  local fighting = g.mode == "play" and g.fadeDir <= 0
  if (st == "idle" or st == "orbs" or st == "slam") and abs(p.x - b.x) > 6 then b.face = math.sign(p.x - b.x) end
  local f = b.face
  -- where everything wants to be. Hands and bell are free-floating and chase these points
  local tx: number, ty: number, k: number = b.x, GY - 9 + sin(g.time * 2.2) * 3, 3
  local hk: number, own: boolean = 9, false
  if st == "idle" then
    tx = max(AX0 + 40, min(AX1 - 40, p.x - f * 58))
    if t > (if R then 0.55 else 0.95) and fighting then
      local all = { "slam", "sweep", "orbs", "rain" }
      local n = all[floor(rnd(g) * 4) + 1]
      if n == b.last then n = all[(table.find(all, n) or 1) % 4 + 1] end
      b.last, b.k = n, 0
      bossGo(b, n)
      b.sx = b.bx
      if n == "sweep" then b.dir = if p.x > ACX then 1 else -1 end
      sfx(g, 19)
    end
  end
  local fx: number, fy: number = b.x + f * 25, b.y - 27 + sin(g.time * 2.2 + 1) * 3
  local hx: number, hy: number, hr: number = b.x - f * 33, b.y - 14 + sin(g.time * 2.2 + 2) * 3, -f * 0.12
  if st == "enter" then
    tx, ty = ACX, b.y
    own = true
  elseif st == "slam" then
    local wind = if R then 0.62 else 0.82
    if t < wind then
      if t < wind - 0.2 then b.sx = to(b.sx, max(AX0 + 18, min(AX1 - 18, p.x)), 10) end
      tx, k = b.sx - f * 46, 6
      hx, hy, hr, hk = b.sx, GY - 84 - sin(t / wind * 3.14) * 10, 0, 14
    elseif t < wind + 0.11 then
      own = true
      local q = (t - wind) / 0.11
      b.bx, b.by, b.br = b.sx, GY - 84 + 84 * q * q, 0
      if abs(p.x - b.bx) < 19 and p.y > b.by - 24 and p.y - p.h < b.by then hurt(g, if p.x < b.bx then -1 else 1) end
      b.n = 0
    else
      own = true
      b.bx, b.by, b.br = b.sx, GY, 0
      ty = GY
      if b.n == 0 then
        b.n = 1
        g.shake, g.freeze = 4, 0.05
        sfx(g, 20)
        if abs(p.x - b.bx) < 19 and p.y > GY - 24 then hurt(g, if p.x < b.bx then -1 else 1) end
        for i = -1, 1, 2 do table.insert(g.waves, { x = b.sx + i * 14, dir = i, t = 0 }) end
        for i = 1, 16 do part(g, b.sx + (rnd(g) - 0.5) * 30, GY - 1, (rnd(g) - 0.5) * 190, -40 - rnd(g) * 110, 0.5, if i % 3 == 0 then 0x7FE8FF else 0xC9D8F2, 2, 320) end
      end
      if R and b.k == 0 and t > wind + 0.5 then
        b.k = 1
        bossGo(b, "slam")
      elseif t > wind + (if R then 1.05 else 1.25) then bossGo(b, "idle") end
    end
  elseif st == "sweep" then
    local wind = if R then 0.62 else 0.8
    local from = if b.dir > 0 then AX0 + 16 else AX1 - 16
    tx, ty, k = ACX - b.dir * 118, GY - 3, 5
    b.face = b.dir
    if b.n == 0 then
      fx, fy, hk = from, GY - 9, 8
      if t > wind * 0.55 then fx += sin(t * 70) * 2 end
      if t >= wind then b.n = 1; sfx(g, 18) end
    elseif b.n == 1 then
      b.ay = GY - 9
      b.ax += b.dir * (if R then 385 else 330) * dt
      if abs(p.x - b.ax) < 15 and p.y > GY - 17 then hurt(g, b.dir) end
      if rnd(g) < 0.5 then part(g, b.ax - b.dir * 9, GY - 2 - rnd(g) * 14, -b.dir * 40, -20 - rnd(g) * 30, 0.3, COLD[floor(rnd(g) * 3) + 1], 2) end
      if (b.dir > 0 and b.ax > AX1 - 14) or (b.dir < 0 and b.ax < AX0 + 14) then
        g.shake = max(g.shake, 2.5)
        sfx(g, 3)
        burst(g, b.ax, GY - 9, 10, COLD, 110)
        if R and b.k == 0 then b.k, b.dir, b.n, b.t = 1, -b.dir, 0, wind - 0.42
        else b.n, b.t = 2, 0 end
      end
    else
      if t > 0.55 then bossGo(b, "idle") end
    end
  elseif st == "rain" then
    local count = if R then 12 else 8
    tx, ty = ACX, GY - 14 + sin(g.time * 3) * 3
    fx, fy = b.x + f * 34, b.y - 74
    hx, hy, hr = b.x - f * 34, b.y - 52, sin(t * 9) * 0.25
    if t > 0.7 + b.n * (if R then 0.17 else 0.24) and b.n < count then
      b.n += 1
      local x = if b.n % 3 == 1 then p.x else AX0 + 14 + rnd(g) * (AX1 - AX0 - 28)
      table.insert(g.ice, { x = max(AX0 + 8, min(AX1 - 8, x)), y = GY - 168, vy = 0, t = 0 })
    end
    if b.n >= count and t > 1.5 + count * (if R then 0.17 else 0.24) then bossGo(b, "idle") end
  elseif st == "orbs" then
    local count = if R then 5 else 3
    tx, ty = (if p.x < ACX then ACX + 104 else ACX - 104), GY - 12 + sin(g.time * 3) * 3
    fx, fy = b.x + f * 28, b.y - 44
    if t > 0.65 + b.n * 0.5 and b.n < count then
      b.n += 1
      local a = (b.n % 3 - 1) * 0.7
      table.insert(g.orbs, { x = b.x + f * 24, y = b.y - 48, vx = f * 110 * cos(a), vy = 110 * sin(a) - 20, t = 0, back = false })
      sfx(g, 23)
    end
    if b.n >= count and t > 1.6 + count * 0.5 then bossGo(b, "idle") end
  elseif st == "stun" then
    ty, k = GY + 5, 8
    fx, fy = b.x + f * 24, GY - 7
    hx, hy, hr = b.x - f * 30, GY, 0
    if t > 1.8 then bossGo(b, "idle") end
  elseif st == "roar" then
    tx, ty, k = ACX, GY - 22, 4
    fx, fy = b.x + f * 40 + sin(t * 50) * 1.5, b.y - 62
    hx, hy, hr = b.x - f * 40 + sin(t * 47) * 1.5, b.y - 34, 0
    if t > 0.55 and b.n == 0 then
      b.n = 1
      g.shake, g.gleam = 5, 1
      sfx(g, 19)
      burst(g, b.x, b.y - 50, 40, COLD, 230)
      p.vx = math.sign(p.x - b.x) * 220
      p.vy = min(p.vy, -110)
    end
    if t > 1.7 then
      table.insert(g.items, { kind = "heart", x = if p.x < ACX then ACX + 60 else ACX - 60, y = GY - 70, got = false, t = 0, s = "", a = 0 })
      bossGo(b, "idle")
    end
  elseif st == "die" then
    tx, ty, k = b.x, GY - 6 + t * 5, 3
    fx, fy = b.x + f * 24, min(GY - 7, b.y - 20 + t * 30)
    hx, hy, hr = b.x - f * 34, GY, 0
    if rnd(g) < 0.16 then
      burst(g, b.x + (rnd(g) - 0.5) * 44, b.y - rnd(g) * 70, 8, if rnd(g) > 0.5 then FIRE else COLD, 120)
      g.shake = max(g.shake, 1.8)
      if rnd(g) < 0.6 then sfx(g, 6) end
    end
    if t > 2.5 then
      burst(g, b.x, b.y - 36, 90, FIRE, 260)
      burst(g, b.x, b.y - 36, 40, COLD, 190)
      g.shake, g.gleam = 6, 1
      sfx(g, 17)
      g.boss = nil
      for i, it in g.items do if it.kind == "heart" then it.got = true end end
      g.mode, g.endT = "end", 0.9
      return
    end
  end
  b.x, b.y = to(b.x, tx, k), to(b.y, ty, if st == "enter" then 0 else 7)
  if not (st == "sweep" and b.n == 1) and st ~= "enter" then b.ax, b.ay = to(b.ax, fx, hk), to(b.ay, fy :: number, hk) end
  if not own then b.bx, b.by, b.br = to(b.bx, hx, hk), to(b.by, hy, hk), to(b.br, hr, hk) end

  -- shockwaves along the ground
  for i = #g.waves, 1, -1 do
    local w = g.waves[i]
    w.t += dt
    w.x += w.dir * (if R then 190 else 160) * dt
    if rnd(g) < 0.4 then part(g, w.x, GY - 2, -w.dir * 30, -30 - rnd(g) * 50, 0.3, COLD[floor(rnd(g) * 3) + 1], 2, 160) end
    if abs(p.x - w.x) < 9 and p.y > GY - 11 then hurt(g, w.dir) end
    if w.x < AX0 + 4 or w.x > AX1 - 4 then table.remove(g.waves, i) end
  end
  -- icicles: a warning line first, then the drop
  for i = #g.ice, 1, -1 do
    local q = g.ice[i]
    q.t += dt
    if q.t > 0.62 then
      q.vy = min(420, q.vy + 1300 * dt)
      q.y += q.vy * dt
      if abs(p.x - q.x) < 9 and p.y > q.y - 14 and p.y - p.h < q.y then hurt(g, if p.x < q.x then -1 else 1); q.y = GY end
      if q.y >= GY then
        burst(g, q.x, min(q.y, GY) - 4, 7, { 0xE8FDFF, 0x9FD4F2, 0x7FE8FF }, 90)
        sfx(g, 21)
        table.remove(g.ice, i)
      end
    end
  end
  -- cold wisps: hit one to send it home
  for i = #g.orbs, 1, -1 do
    local o = g.orbs[i]
    o.t += dt
    local gx, gy = (if o.back then b.x else p.x) - o.x, (if o.back then b.y - 40 else p.y - 9) - o.y
    local d = max(1, sqrt(gx * gx + gy * gy))
    local sp = if o.back then 340 else (if R then 104 else 86)
    local turn = min(1, dt * (if o.back then 14 else 1.9))
    o.vx += (gx / d * sp - o.vx) * turn
    o.vy += (gy / d * sp - o.vy) * turn
    o.x += o.vx * dt
    o.y += o.vy * dt
    if rnd(g) < 0.25 then part(g, o.x, o.y, (rnd(g) - 0.5) * 16, (rnd(g) - 0.5) * 16, 0.35, if o.back then FIRE[floor(rnd(g) * 3) + 1] else COLD[floor(rnd(g) * 3) + 1], 2) end
    local gone = false
    if o.back then
      if d < 22 then
        gone = true
        hurtBoss(g, b, 4, o.x, o.y, true)
        if b.st == "orbs" or b.st == "idle" or b.st == "rain" then bossGo(b, "stun") end
      end
    else
      if d < 11 and g.inv <= 0 and not g.sliding then gone = true; hurt(g, if o.vx < 0 then -1 else 1) end
      if o.t > 6 then gone = true end
    end
    if gone then
      burst(g, o.x, o.y, 10, if o.back then FIRE else COLD, 100)
      -- a returned wisp can end the fight and clear this list
      if g.orbs[i] == o then table.remove(g.orbs, i) end
    end
    if #g.orbs == 0 then break end
  end
end

-- the brazier is lit, and something above does not like it
local function stepScene(g: State, dt: number)
  local p, was = g.p, g.endT
  g.endT += dt
  local t = g.endT
  local function at(s: number): boolean return was < s and t >= s end
  if t < 2.2 and g.time * 12 % 1 < dt * 12 then
    local a = t * 5
    part(g, p.x, p.y - 12, (ACX - p.x) * 1.1 + cos(a) * 30, -60 + sin(a) * 20, 0.8, FIRE[2], 3, 60)
  end
  if at(2.2) then
    g.lit, g.shake, g.freeze = true, 3, 0.08
    burst(g, ACX, GY - 18, 60, FIRE, 200)
    sfx(g, 15)
  end
  if g.lit then g.dawn = min(0.4, g.dawn + dt * 0.2) else g.dawn = max(0, g.dawn - dt * 0.8) end
  if t > 3.3 and not g.boss then
    g.boss = newBoss(GY - 200)
    sfx(g, 19)
  end
  local b = g.boss
  if t > 3.3 and b then
    -- the keeper backs away
    local side = if p.x < ACX then -1 else 1
    g.face = -side
    if abs(p.x - ACX) < 92 then p.vx = side * 84 end
    b.lx, b.ly, b.lax, b.lay, b.lbx, b.lby, b.lbr = b.x, b.y, b.ax, b.ay, b.bx, b.by, b.br
    b.face = side
    local q = min(1, (t - 3.3) / 1.5)
    q = 1 - (1 - q) ^ 3
    b.x, b.y = ACX + -side * 40 * q, GY - 200 + 188 * q
    b.ax, b.ay = b.x + side * 26, b.y - 28
    if t < 4.9 then b.bx, b.by, b.br = ACX, b.y - 62, 0
    else
      local z = min(1, (t - 4.9) / 0.1)
      b.by = GY - 74 + 74 * z * z
      if at(5) then
        g.lit, g.shake, g.freeze = false, 6, 0.12
        sfx(g, 20)
        burst(g, ACX, GY - 14, 40, { 0x9A8F88, 0x5A5F88, 0x7FE8FF, 0xC9D8F2 }, 170)
      end
      if t > 5 then
        b.by = GY
        if rnd(g) < 0.3 then part(g, ACX + (rnd(g) - 0.5) * 26, GY - 26, (rnd(g) - 0.5) * 12, -26 - rnd(g) * 20, 0.8, 0x747DA0, 2) end
      end
    end
  end
  if t > 7 and b then
    b.st, b.t = "idle", 0
    g.mode, g.hearts = "play", 4
  end
end

local function startAttack(g: State, want: number)
  local p, k = g.p, g.keys
  local up, down = k.up, k.down and not p.ground
  if g.atkAim then
    -- mouse attacks go where you point
    local dx, dy = g.aimX - (p.x - g.cx), g.aimY - (p.y - 10 - g.cy)
    if abs(dx) > 4 then g.face = math.sign(dx) end
    up = dy < -abs(dx) * 1.5 and dy < -18
    down = not p.ground and dy > abs(dx) * 1.5 and dy > 14
  elseif want ~= 0 then g.face = want end
  local n = 1
  if g.sliding then n = 6
  elseif down then n = 5
  elseif up then n = 4
  elseif g.comboT > 0 and g.combo < 3 then n = g.combo + 1 end
  g.combo = if n <= 3 then n else 0
  g.atk, g.atkT, g.atkBuf, g.atkHit = n, 0, 0, false
  g.atkId += 1
  g.comboT = MOVES[n].len + 0.28
  if g.sliding then g.sliding, p.h, p.vx = false, 17, g.face * 170 end
  if n <= 3 and p.ground then
    local v = p.vx * g.face
    if v < MOVES[n].push then p.vx = MOVES[n].push * g.face end
  end
  if not p.ground and n ~= 5 and p.vy > 40 then p.vy = 40 end
  sfx(g, if n == 3 or n == 6 then 18 else 13)
end

local function stepPlayer(g: State, dt: number)
  local p, k = g.p, g.keys
  g.stun = max(0, g.stun - dt)
  local free = g.stun <= 0 and g.fadeDir <= 0 and g.mode == "play"
  local want = (if k.right then 1 else 0) - (if k.left then 1 else 0)
  if not free then want = 0 end
  -- every press is remembered for a moment, so nothing gets eaten
  if k.jump and not g.prev.jump then g.buffer = 0.13 end
  if k.attack and not g.prev.attack then g.atkBuf, g.atkAim = 0.2, false end
  if k.mouse and not g.prev.mouse then g.atkBuf, g.atkAim = 0.2, true end
  if (k.slide and not g.prev.slide) or (k.down and not g.prev.down and p.ground and want ~= 0) then g.slideBuf = 0.13 end
  g.buffer, g.atkBuf, g.slideBuf = max(0, g.buffer - dt), max(0, g.atkBuf - dt), max(0, g.slideBuf - dt)
  g.comboT, g.slideCd, g.getUp = max(0, g.comboT - dt), max(0, g.slideCd - dt), max(0, g.getUp - dt)
  g.coyote = if p.ground then 0.1 else max(0, g.coyote - dt)
  if p.ground then g.air = 1 end
  g.inv, g.land, g.drop = max(0, g.inv - dt), max(0, g.land - dt), max(0, g.drop - dt)
  if want ~= 0 and not g.sliding and g.atk == 0 then g.face = want end

  -- attacks: the next one can start before the last has finished
  if g.atk > 0 then
    g.atkT += dt
    if g.atkT >= MOVES[g.atk].len then g.atk = 0 end
  end
  if g.atkBuf > 0 and free and (g.atk == 0 or g.atkT > MOVES[g.atk].len * 0.62) then startAttack(g, want) end
  local busy = g.atk > 0 and g.atk ~= 5

  -- slide: cancels an attack, dodges everything
  if g.slideBuf > 0 and p.ground and not g.sliding and g.slideCd <= 0 and free and (g.atk == 0 or g.atkT > 0.1) then
    if want ~= 0 then g.face = want end
    g.sliding, g.slideT, g.slideBuf, g.slideAge, g.atk = true, 0.4, 0, 0, 0
    p.h = 9
    p.vx = g.face * 245
    sfx(g, 8)
    for i = 1, 7 do part(g, p.x - g.face * 4, p.y - 1, -g.face * (20 + rnd(g) * 60), -10 - rnd(g) * 40, 0.35, DUST[max(1, g.zone)][i % 2 + 1], 2, 120) end
  end
  if g.sliding then
    g.slideT -= dt
    g.slideAge += dt
    local roof = boxHit(g, p.x - p.hw, p.y - 17, p.x + p.hw, p.y - 9)
    if roof then
      if want ~= 0 then g.face = want end
      if abs(p.vx) < 95 then p.vx = g.face * 95 end
    end
    p.vx -= math.sign(p.vx) * min(abs(p.vx), (if g.slideT > 0.2 then 90 else 420) * dt)
    if p.ground and rnd(g) < 0.35 then part(g, p.x - g.face * 9, p.y - 1, -g.face * 30, -14 - rnd(g) * 26, 0.3, DUST[max(1, g.zone)][1], 2, 80) end
    if rnd(g) < 0.3 then part(g, p.x - g.face * 15, p.y - 2, -g.face * 50, -20 - rnd(g) * 30, 0.25, FIRE[floor(rnd(g) * 3) + 1], 1, 200) end
    g.ghostT -= dt
    if g.ghostT <= 0 then g.ghostT = 0.035; table.insert(g.ghosts, { x = p.x, y = p.y, f = g.face, t = 0 }) end
    if not roof and (g.slideT <= 0 or not p.ground) then
      g.sliding, g.slideCd, g.getUp = false, 0.12, 0.14
      p.h = 17
      if want ~= g.face then p.vx *= 0.45 end
    end
  else
    local top = 122
    local acc = if p.ground then 1150 else 800
    if busy and p.ground then acc *= 0.5; top = 78 end
    if want ~= 0 then
      if abs(p.vx) > top and math.sign(p.vx) == want then p.vx -= want * (if p.ground then 520 else 90) * dt
      else
        if p.vx * want < 0 then acc *= 1.7 end
        p.vx = max(-top, min(top, p.vx + want * acc * dt))
      end
    elseif g.stun <= 0 then p.vx -= math.sign(p.vx) * min(abs(p.vx), (if p.ground then 1100 else 480) * dt) end
  end

  -- jumping
  if g.buffer > 0 and free then
    local roof = g.sliding and boxHit(g, p.x - p.hw, p.y - 17, p.x + p.hw, p.y - 9)
    if k.down and p.ground and not g.sliding and not boxHit(g, p.x - p.hw, p.y, p.x + p.hw, p.y + 2) then
      g.drop, g.buffer = 0.16, 0
      p.y += 2
    elseif g.coyote > 0 and not roof then
      p.vy, g.coyote, g.buffer = -308, 0, 0
      if g.atk <= 3 or g.atk == 6 then g.atk = 0 end
      if g.sliding then g.sliding = false; p.h = 17; p.vx = g.face * 195 end
      if g.on then p.vx += g.on.dx * 60 end
      sfx(g, 1)
      for _ = 1, 5 do part(g, p.x + (rnd(g) - 0.5) * 8, p.y, (rnd(g) - 0.5) * 50, -rnd(g) * 20, 0.3, DUST[max(1, g.zone)][1], 2) end
    elseif g.air > 0 and g.coyote <= 0 and not g.sliding then
      p.vy, g.air, g.buffer, g.flip = -268, 0, 0, 0.32
      sfx(g, 2)
      for i = 0, 7 do part(g, p.x, p.y - 2, cos(i * 0.785) * 60, sin(i * 0.785) * 22 + 20, 0.35, FIRE[i % 3 + 1], 2) end
    end
  end
  g.flip = max(0, g.flip - dt)
  if not k.jump and p.vy < -110 and g.still ~= -1 then p.vy += 1500 * dt end
  p.vy = min(340, p.vy + (if abs(p.vy) < 40 and k.jump then 520 else 900) * dt)
  if p.vy >= 0 then g.still = 0 end
  if g.atk == 5 and g.atkT > 0.05 then p.vy = max(p.vy, 230) end

  -- does the swing connect? each enemy can be hit once per swing
  if g.atk > 0 then
    local m = MOVES[g.atk]
    if g.atkT >= m.on and g.atkT <= m.off then
      local x0, x1 = p.x + m.x0, p.x + m.x1
      if g.face < 0 then x0, x1 = p.x - m.x1, p.x - m.x0 end
      if g.atk == 3 and not g.atkHit and p.ground then
        g.atkHit = true
        for i = 1, 8 do part(g, p.x + g.face * (22 + rnd(g) * 14), p.y - 1, (rnd(g) - 0.3) * g.face * 90, -30 - rnd(g) * 70, 0.35, if i % 2 == 0 then FIRE[i % 3 + 1] else DUST[max(1, g.zone)][1], 2, 260) end
      end
      if swingBoss(g, x0, x1, p.y + m.y0, p.y + m.y1, m) then
        if g.atk == 5 then p.vy, g.air, g.still, g.atk = -285, 1, -1, 0
        elseif not p.ground then p.vy = min(p.vy, -50) end
      end
      for _, e in g.enemies do
        if not e.dead and e.hitId ~= g.atkId and e.x + e.hw > x0 and e.x - e.hw < x1 and e.y > p.y + m.y0 and e.y - e.h < p.y + m.y1 then
          e.hitId = g.atkId
          hitEnemy(g, e, if g.atk >= 4 and g.atk < 6 then 0 else g.face, m.dmg, m.heavy)
          if g.atk == 4 then e.vy = -210 end
          if g.atk == 5 then
            p.vy, g.air, g.still, g.atk = -285, 1, -1, 0
          elseif not p.ground then p.vy = min(p.vy, -50) end
        end
      end
    end
  end

  -- ride moving ground
  local was, fall = p.ground, p.vy
  if g.on and p.ground then
    local nx = p.x + g.on.dx
    if not boxHit(g, nx - p.hw, p.y - p.h, nx + p.hw, p.y - 1) then p.x = nx end
    if g.on.mode < 2 then p.y = g.on.y end
  end
  g.on = move(g, p, dt, g.drop <= 0)
  if p.ground and not was then
    if g.atk == 5 then g.atk = 0 end
    if fall > 120 then
      g.land = 0.13
      sfx(g, 3)
      for i = 1, 6 do part(g, p.x + (i - 3.5) * 2, p.y - 1, (i - 3.5) * 14, -14 - rnd(g) * 14, 0.3, DUST[max(1, g.zone)][i % 2 + 1], 2) end
    end
  end
  if p.ground then
    local o = floor(g.run * 2)
    g.run += abs(p.vx) * dt / 34
    if not g.sliding and abs(p.vx) > 90 and floor(g.run * 2) ~= o then part(g, p.x - g.face * 3, p.y - 1, -p.vx * 0.15, -12 - rnd(g) * 10, 0.28, DUST[max(1, g.zone)][1], 2) end
  end
  if g.on and g.on.kind == "crumble" and g.on.mode == 0 then g.on.mode, g.on.t = 1, 0.55; sfx(g, 11) end

  -- remember the last solid footing
  if p.ground and not g.on and not g.sliding and solidT(g, floor((p.x - 9) / T), floor((p.y + 4) / T)) and solidT(g, floor((p.x + 9) / T), floor((p.y + 4) / T)) then
    local ok = true
    for _, e in g.enemies do if not e.dead and abs(e.x - p.x) < 40 and abs(e.y - p.y) < 30 then ok = false end end
    if ok then g.safeX, g.safeY = p.x, p.y end
  end
  -- water and pits
  local wet = p.x > 94 * T and p.x < 166 * T
  if g.fadeDir <= 0 and (p.y > g.L.H * T + 10 or (wet and p.y > WATER + 8)) then
    if wet then
      sfx(g, 12)
      for i = 1, 16 do part(g, p.x + (rnd(g) - 0.5) * 12, WATER, (rnd(g) - 0.5) * 90, -70 - rnd(g) * 110, 0.6, if i % 2 == 0 then 0xDCDCA6 else 0x8FB58A, 2, 400) end
    end
    g.hearts -= 1
    sfx(g, 7)
    g.fadeDir, g.fadeWhy = 1, if g.hearts <= 0 then "dead" else "fall"
  end
end

local function stepEnemy(g: State, e: Enemy, dt: number)
  if e.dead then return end
  local p = g.p
  e.flash, e.show = max(0, e.flash - dt), max(0, e.show - dt)
  if e.kind == "dummy" then e.t += dt; return end
  e.t -= dt
  local dx, dy = p.x - e.x, p.y - e.y
  if abs(dx) > 260 or abs(dy) > 200 then return end
  local function ledge(d: number): boolean return e.ground and not solidT(g, floor((e.x + d * (e.hw + 3)) / T), floor((e.y + 3) / T)) end
  if e.kind == "bat" then
    if e.mode == 0 then
      e.vx, e.vy = (e.hx + cos(g.time * 1.3 + e.hx) * 22 - e.x) * 2, (e.hy + sin(g.time * 2.1) * 8 - e.y) * 2
      if abs(dx) > 4 then e.face = math.sign(dx) end
      if abs(dx) < 96 and abs(dy) < 80 and e.t <= 0 then e.mode, e.t = 1, 0.4 end
    elseif e.mode == 1 then
      e.vx, e.vy = 0, -26
      if e.t <= 0 then
        local d = max(1, sqrt(dx * dx + (dy - 8) ^ 2))
        e.vx, e.vy, e.mode, e.t = dx / d * 118, (dy - 8) / d * 118, 2, 0.95
      end
    else
      if e.mode == 3 then local f = 0.94 ^ (dt * 60); e.vx *= f; e.vy *= f end
      if e.t <= 0 then e.mode, e.t = 0, 1.5 end
    end
    e.x += e.vx * dt
    e.y += e.vy * dt
  else
    e.vy = min(330, e.vy + 900 * dt)
    if e.kind == "slime" then
      if e.ground and e.mode == 3 then e.vx *= 0.86 ^ (dt * 60) end
      if e.ground and e.mode ~= 3 then
        e.vx = 0
        if e.t <= 0 then
          if abs(dx) < 110 and abs(dy) < 50 then e.face = math.sign(dx) end
          if ledge(e.face) or not solidT(g, floor((e.x + e.face * 26) / T), floor((e.y + 3) / T)) then e.face = -e.face end
          e.vx, e.vy, e.t = e.face * 52, -170, 1.05 + rnd(g) * 0.5
        end
      end
    else
      if e.mode == 0 then
        if e.wall or ledge(e.face) then e.face = -e.face end
        e.vx = e.face * 20
        if abs(dx) < 104 and abs(dy) < 26 and e.t <= 0 and g.fadeDir <= 0 then e.mode, e.t, e.face = 1, 0.5, math.sign(dx) end
      elseif e.mode == 1 then
        e.vx = -e.face * 14
        if rnd(g) < 0.12 then part(g, e.x + e.face * 14, e.y - 8, e.face * (30 + rnd(g) * 30), -8 - rnd(g) * 10, 0.4, 0xE8E4F0, 2) end
        if rnd(g) < 0.12 then part(g, e.x + e.face * 6, e.y - 1, -e.face * 60, -30 - rnd(g) * 20, 0.35, DUST[max(1, g.zone)][1], 2, 160) end
        if e.t <= 0 then e.mode, e.t = 2, 1.1 end
      elseif e.mode == 2 then
        e.vx = e.face * 152
        if rnd(g) < 0.25 then part(g, e.x - e.face * 9, e.y - 1, -e.face * 30, -20, 0.3, DUST[max(1, g.zone)][1], 2) end
        if ledge(e.face) or e.t <= 0 then e.mode, e.t, e.vx = 3, 0.8, 0 end
      else
        if e.ground then e.vx *= 0.8 ^ (dt * 60) end
        if e.t <= 0 then e.mode, e.t = 0, 0.6 end
      end
    end
    if e.mode == 3 and e.kind == "slime" and e.t <= 0 and e.ground then e.mode = 0 end
    local v = e.vx
    move(g, e :: any, dt, true)
    if e.wall and e.mode == 2 then e.mode, e.t, e.vy, g.shake = 3, 1.1, -110, 2; e.vx = -v * 0.3; sfx(g, 6) end
    if e.y > g.L.H * T + 40 then e.dead = true end
  end
  -- contact
  if g.mode == "play" and g.fadeDir <= 0 and abs(dx) < e.hw + p.hw and p.y > e.y - e.h and p.y - p.h < e.y then
    if p.vy > 30 and p.y < e.y - e.h * 0.35 then
      hitEnemy(g, e, 0, 2, false)
      e.vy = 0
      p.vy, g.air = if g.keys.jump then -300 else -215, 1
      g.still = -1
    elseif e.flash <= 0 and e.mode ~= 3 then hurt(g, if dx < 0 then -1 else 1) end
  end
end

local ZONES = { { "THE SUNLIT RUINS", "SOMETHING USED TO BE WARM HERE" }, { "THE DROWNED BRIDGE", "KEEP YOUR SOCKS DRY" }, { "THE COLD TOWER", "CLIMB. BRING THE FIRE HOME" } }

local function stepItems(g: State, dt: number)
  local p = g.p
  for _, it in g.items do
    if it.got then continue end
    it.t += dt
    local dx, dy = p.x - it.x, p.y - 9 - it.y
    local near = abs(dx) < 260 and abs(dy) < 200
    if not near then continue end
    if it.kind == "spark" or it.kind == "drop" then
      local d = sqrt(dx * dx + dy * dy)
      if it.kind == "drop" then
        if it.t < 0.4 then it.x += it.a * dt; it.y -= (0.4 - it.t) * 200 * dt
        else it.x += dx / max(d, 1) * 260 * dt; it.y += dy / max(d, 1) * 260 * dt end
      elseif d < 30 then it.x += dx * dt * 9; it.y += dy * dt * 9 end
      if d < 12 and it.t > 0.25 and g.fadeDir <= 0 then
        it.got = true
        g.sparks += 1
        sfx(g, 4)
        burst(g, it.x, it.y, 4, { 0xFFF3B0, 0xFFC23D }, 60)
        if g.sparks % 40 == 0 and g.hearts < 4 then g.hearts += 1; table.insert(g.popups, { text = "+1 HEART", x = p.x, y = p.y - 30, t = 0, col = 0xFF8A7A }) end
      end
    elseif it.kind == "heart" then
      it.y = min(GY - 6, it.y + 60 * dt)
      if abs(dx) < 14 and abs(dy) < 18 then
        it.got = true
        g.hearts = min(4, g.hearts + 1)
        sfx(g, 5)
        burst(g, it.x, it.y, 14, { 0xFF8A7A, 0xD9483B, 0xFFF3B0 }, 100)
      end
    elseif it.kind == "ember" then
      if rnd(g) < 0.1 then part(g, it.x + (rnd(g) - 0.5) * 8, it.y, 0, -16 - rnd(g) * 16, 0.6, FIRE[floor(rnd(g) * 3) + 1], 1) end
      if abs(dx) < 14 and abs(dy) < 17 then
        it.got = true
        g.embers += 1
        g.freeze, g.shake = 0.08, 1.5
        sfx(g, 5)
        burst(g, it.x, it.y, 26, FIRE, 150)
        table.insert(g.popups, { text = "EMBER " .. g.embers .. "/" .. g.emberTotal, x = it.x, y = it.y - 14, t = 0, col = 0xFFC23D })
      end
    elseif it.kind == "torch" then
      if rnd(g) < 0.11 then part(g, it.x + (rnd(g) - 0.5) * 3, it.y - 3, (rnd(g) - 0.5) * 8, -22 - rnd(g) * 20, 0.5, FIRE[floor(rnd(g) * 4) + 1], if rnd(g) > 0.6 then 2 else 1) end
    elseif it.kind == "fire" then
      if it.a > 0 and rnd(g) < 0.2 then part(g, it.x + (rnd(g) - 0.5) * 9, it.y - 6, (rnd(g) - 0.5) * 8, -24 - rnd(g) * 30, 0.7, FIRE[floor(rnd(g) * 4) + 1], if rnd(g) > 0.5 then 2 else 1) end
      if abs(dx) < 16 and abs(p.y - it.y) < 20 and (it.a == 0 or g.campX ~= it.x) and g.fadeDir <= 0 then
        it.a = 1
        g.campX, g.campY, g.hearts = it.x, it.y, 4
        sfx(g, 9)
        burst(g, it.x, it.y - 8, 20, FIRE, 120)
        table.insert(g.popups, { text = "RESTED", x = it.x, y = it.y - 30, t = 0, col = 0xFFF3B0 })
      end
    elseif it.kind == "shroom" then
      it.a = max(0, it.a - dt * 3)
      if abs(dx) < 14 and p.vy > 0 and p.y > it.y - 13 and p.y < it.y + 2 then
        p.vy, g.air, it.a, g.still = -500, 1, 1, -1
        g.sliding = false
        p.h = 17
        sfx(g, 10)
        burst(g, it.x, it.y - 12, 8, { 0xF6EBC2, 0xD9483B }, 70)
      end
    elseif it.kind == "sign" then
      if abs(dx) < 22 and abs(p.y - it.y) < 20 then g.hint, g.hintT = it.s, 0.25 end
    elseif it.kind == "brazier" then
      if g.lit and rnd(g) < 0.45 then part(g, it.x + (rnd(g) - 0.5) * 22, it.y - 17, (rnd(g) - 0.5) * 14, -40 - rnd(g) * 60, 0.9, FIRE[floor(rnd(g) * 4) + 1], if rnd(g) > 0.4 then 3 else 2) end
      if abs(dx) < 24 and abs(p.y - it.y) < 24 and g.mode == "play" and not g.boss then
        if g.embers >= NEED then
          startScene(g, 0)
          sfx(g, 14)
        else g.hint, g.hintT = "THE BRAZIER NEEDS " .. NEED .. " EMBERS / YOU CARRY " .. g.embers, 0.25 end
      end
    end
  end
end

local function stepCamera(g: State, dt: number)
  local p = g.p
  if g.mode == "title" or g.mode == "load" then
    g.cx = 40 + sin(g.time * 0.22 - 1.5) * 40 + 40
    g.cy = 50 * T - 158
  else
    -- look ahead by speed, not by facing, so turning in a fight never swings the view
    g.lead += (max(-150, min(150, p.vx)) * 0.36 - g.lead) * min(1, dt * 1.9)
    -- the height only follows footing, so jumps do not bob the screen
    if p.ground then g.camY = p.y
    elseif p.y < g.camY - 62 then g.camY = p.y + 62
    elseif p.y > g.camY + 6 then g.camY = p.y - 6 end
    local tx, ty = p.x + g.lead - VW / 2, g.camY - 138 + g.zoneMix[2] * 26
    if g.mode == "end" or g.mode == "scene" or g.boss then tx, ty = ACX - VW / 2, GY - 150 end
    g.cx += (tx - g.cx) * (1 - math.exp(-dt * (if g.mode == "end" or g.mode == "scene" or g.boss then 3 else 9)))
    g.cy += (ty - g.cy) * (1 - math.exp(-dt * (if p.vy > 200 then 9 else 4.5)))
  end
  g.cx, g.cy = max(0, min(g.L.W * T - VW, g.cx)), max(0, min(g.L.H * T - VH, g.cy))
end
local function step(g: State, dt: number)
  g.time += dt
  -- where everything was, so frames can be drawn between steps
  g.plx, g.ply, g.pcx, g.pcy, g.dlx, g.dly = g.p.x, g.p.y, g.cx, g.cy, g.dogX, g.dogY
  for _, e in g.enemies do e.lx, e.ly = e.x, e.y end
  for _, q in g.plats do q.lx, q.ly = q.x, q.y end
  for i = #g.ghosts, 1, -1 do g.ghosts[i].t += dt; if g.ghosts[i].t > 0.22 then table.remove(g.ghosts, i) end end
  for i = #g.hits, 1, -1 do g.hits[i].t += dt; if g.hits[i].t > 0.16 then table.remove(g.hits, i) end end
  g.shake = max(0, g.shake - dt * 14)
  if g.fadeDir ~= 0 then
    g.fade += g.fadeDir * dt * 3.4
    if g.fade >= 1.15 then
      local p = g.p
      p.vx, p.vy, p.h, g.sliding, g.on = 0, 0, 17, false, nil
      if g.fadeWhy == "dead" then
        g.hearts = 4
        p.x, p.y = g.campX, g.campY
        spawnThings(g, false)
        if g.boss then
          -- straight back into the fight
          for _, it in g.items do if it.kind == "heart" then it.got = true end end
          p.x, p.y, g.face = ACX - 110, GY, 1
          startScene(g, 4.2)
          g.boss = newBoss(GY - 120)
        end
      elseif g.fadeWhy == "again" then newRun(g); g.mode = "play"
      else p.x, p.y = g.safeX, g.safeY end
      g.inv, g.fadeDir, g.trail = 1, -1, {}
      g.dogX, g.dogY = p.x - 12, p.y
      settle(g)
    elseif g.fade <= 0 then g.fade, g.fadeDir = 0, 0 end
  end
  if g.freeze > 0 then g.freeze -= dt; stepCamera(g, dt); return end
  for _, q in g.plats do
    local ox, oy = q.x, q.y
    if q.kind == "mover" then
      q.t += dt
      local len = sqrt((q.x1 - q.x0) ^ 2 + (q.y1 - q.y0) ^ 2)
      local s = (1 - cos(q.t * math.pi / max(1.5, len / 40))) / 2
      q.x, q.y = q.x0 + (q.x1 - q.x0) * s, q.y0 + (q.y1 - q.y0) * s
    elseif q.mode == 1 then
      q.t -= dt
      if q.t <= 0 then q.mode, q.t = 2, 2.6; burst(g, q.x, q.y + 4, 12, { 0xD8C495, 0x8289A6 }, 60) end
    elseif q.mode == 2 then
      q.t -= dt
      q.y += (2.6 - q.t) * 260 * dt
      if q.t <= 0 then q.mode, q.y = 0, q.y0 end
    end
    q.dx, q.dy = q.x - ox, q.y - oy
  end
  if g.mode == "play" or g.mode == "end" or g.mode == "scene" then
    if g.mode == "scene" then stepScene(g, dt) end
    stepPlayer(g, dt)
    if g.boss then
      if g.p.x < AX0 + 11 then g.p.x = AX0 + 11; g.p.vx = max(0, g.p.vx) elseif g.p.x > AX1 - 11 then g.p.x = AX1 - 11; g.p.vx = min(0, g.p.vx) end
    end
    if g.mode == "play" then stepBoss(g, dt) end
    for _, e in g.enemies do stepEnemy(g, e, dt) end
    if g.mode == "play" then g.clock += dt end
  end
  stepItems(g, dt)
  local p = g.p
  -- the pup follows the exact path you took
  local n = #g.trail
  if n == 0 or abs(p.x - g.trail[n].x) + abs(p.y - g.trail[n].y) > 2 then table.insert(g.trail, { x = p.x, y = p.y, f = g.face }) end
  local on = if p.ground and g.on and g.on.kind == "mover" then g.on else nil
  if on and g.dogRide ~= on then
    -- pick a seat beside you
    local s = if g.dogX < p.x then -1 else 1
    if abs(p.x + s * 15 - on.x) > on.hw - 4 then s = -s end
    g.dogRide, g.dogOff = on, max(-on.hw + 6, min(on.hw - 6, p.x + s * 15 - on.x))
    dogHop(g, on.x + g.dogOff, on.y)
  elseif g.dogRide and p.ground and not on then
    g.dogRide = nil
    dogHop(g, p.x, p.y)
  end
  local ride = g.dogRide
  if g.hopD > 0 then
    g.hopT += dt
    if ride then g.hopTX, g.hopTY = ride.x + g.dogOff, ride.y end
    local q = min(1, g.hopT / g.hopD)
    if abs(g.hopTX - g.hopX) > 1 then g.dogF = math.sign(g.hopTX - g.hopX) end
    g.dogX, g.dogY = g.hopX + (g.hopTX - g.hopX) * q, g.hopY + (g.hopTY - g.hopY) * q - (14 + max(0, g.hopY - g.hopTY) * 0.25) * 4 * q * (1 - q)
    g.dogRun = true
    if q >= 1 then g.hopD = 0 end
  elseif ride then
    -- riding: feet stay on the boards
    g.trail = {}
    local want = g.dogOff
    if on and abs(p.x - g.dogX) > 26 then want = max(-ride.hw + 6, min(ride.hw - 6, p.x - math.sign(p.x - g.dogX) * 15 - ride.x)) end
    local d = want - g.dogOff
    g.dogRun = abs(d) > 0.5
    if g.dogRun then g.dogF = math.sign(d); g.dogOff += math.sign(d) * min(abs(d), 120 * dt) end
    g.dogX, g.dogY = ride.x + g.dogOff, ride.y
  else
    local long, qx, qy = 0, g.dogX, g.dogY
    for _, q in g.trail do long += sqrt((q.x - qx) ^ 2 + (q.y - qy) ^ 2); qx, qy = q.x, q.y end
    local v = max(0, long - 20) * 9
    if p.ground and abs(g.dogY - p.y) > 2 then v = max(v, 330) end
    g.dogRun = v > 12
    local go = v * dt
    while go > 0 and #g.trail > 0 do
      local q = g.trail[1]
      local dx, dy = q.x - g.dogX, q.y - g.dogY
      local d = sqrt(dx * dx + dy * dy)
      if abs(dx) > 0.2 then g.dogF = math.sign(dx) end
      if d <= go then g.dogX, g.dogY = q.x, q.y; table.remove(g.trail, 1)
      else g.dogX += dx / d * go; g.dogY += dy / d * go end
      go -= d
    end
  end
  for i = #g.parts, 1, -1 do
    local q = g.parts[i]
    q.t += dt
    q.vy += q.g * dt
    q.x += q.vx * dt
    q.y += q.vy * dt
    if q.t > q.life then g.parts[i] = g.parts[#g.parts]; table.remove(g.parts) end
  end
  for i = #g.popups, 1, -1 do
    g.popups[i].t += dt
    if g.popups[i].t > 1.4 then table.remove(g.popups, i) end
  end
  g.hintT, g.bannerT = max(0, g.hintT - dt), max(0, g.bannerT - dt)
  -- zones
  local z = if p.x < 88 * T then 1 elseif p.x < 176 * T then 2 else 3
  if z ~= g.zone and g.mode == "play" then
    g.zone = z
    g.banner, g.bannerSub, g.bannerT = ZONES[z][1], ZONES[z][2], 3.4
  end
  for i = 1, 3 do
    local to = if i == max(1, g.zone) then 1 else 0
    g.zoneMix[i] += math.sign(to - g.zoneMix[i]) * min(abs(to - g.zoneMix[i]), dt * 0.8)
  end
  stepCamera(g, dt)
  g.gleam = max(0, g.gleam - dt * 2.5)
  g.wall = max(0, min(1, g.wall + (if g.boss and (g.mode == "play" or g.endT > 4.9) then dt * 2 else -dt * 1.5)))
  -- ending
  if g.mode == "end" then
    g.endT += dt
    if g.endT < 2.2 and g.time * 12 % 1 < dt * 12 then
      local a = g.endT * 5
      part(g, p.x, p.y - 12, (214 * T - p.x) * 1.1 + cos(a) * 30, -60 + sin(a) * 20, 0.8, FIRE[2], 3, 60)
    end
    if g.endT > 2.2 and not g.lit then
      g.lit, g.shake, g.freeze = true, 5, 0.12
      burst(g, 214 * T, 11 * T - 18, 90, FIRE, 240)
      sfx(g, 15)
    end
    if g.lit then g.dawn = min(1, g.dawn + dt * 0.28) end
  end
end

local THUMBS = false -- true while the page shows its touch controls
local function readInput(g: State)
  local k = g.keys
  local vm = g.ctx:viewModel()
  local function held(n: string): boolean
    local v = if vm then vm:getBoolean(n) else nil
    if v and v.value then g.touchUI = false; return true end
    for _, t in g.touch do if t == n then return true end end
    return false
  end
  k.left = held("left") or g.ext.left or g.pad.left
  k.right = held("right") or g.ext.right or g.pad.right
  k.up = held("up") or g.ext.up or g.pad.up
  k.down = held("down") or g.ext.down or g.pad.down
  k.jump = held("jump") or g.ext.jump or g.pad.jump
  k.attack = held("attack") or g.ext.attack or g.pad.attack
  k.slide = held("slide") or g.ext.slide or g.pad.slide
  k.mouse = held("mouse")
  local th = if vm then vm:getBoolean("touch") else nil
  THUMBS = th ~= nil and th.value
  local pr = if vm then vm:getBoolean("boss") else nil
  g.practice = pr ~= nil and pr.value
  k.pause = held("pause") or g.ext.pause or g.pad.pause
  if vm then
    local ax, ay, sc = vm:getNumber('aimX'), vm:getNumber('aimY'), vm:getNumber('scale')
    if ax then g.aimX = ax.value end
    if ay then g.aimY = ay.value end
    if sc and sc.value >= 1 then SN = floor(sc.value) end
  end
end

local function advance(self: Game, seconds: number): boolean
  local g = self.st
  if not g then return false end
  for _ = 1, 6 do
    local j = table.remove(g.jobs, 1)
    if j then j() end
  end
  if #g.jobs <= g.urgent and g.mode == "load" then g.mode = "title" end
  if g.mode == "load" then g.time += min(seconds, 0.05); return true end
  g.acc = min(g.acc + seconds, 0.07)
  while g.acc >= DT do
    g.acc -= DT
    readInput(g)
    local k, was = g.keys, g.prev
    local go = (k.jump and not was.jump) or (k.attack and not was.attack) or (k.mouse and not was.mouse)
    if k.pause and not was.pause and g.mode == "play" then g.paused = not g.paused
    elseif g.paused then
      if go then g.paused = false end
      g.prev = table.clone(k)
      g.plx, g.ply, g.pcx, g.pcy, g.dlx, g.dly = g.p.x, g.p.y, g.cx, g.cy, g.dogX, g.dogY
      continue
    end
    if g.mode == "title" and go then
      g.mode, g.bannerT = "play", 0
      if g.practice then
        -- straight to the roof
        g.p.x, g.p.y, g.dogX, g.dogY, g.embers = ACX - 90, GY, ACX - 108, GY, NEED
        g.campX, g.campY, g.safeX, g.safeY, g.zone, g.zoneMix = g.p.x, GY, g.p.x, GY, 3, { 0, 0, 1 }
        startScene(g, 3.2)
      end
      settle(g)
      g.prev = table.clone(k)
      sfx(g, 9)
    elseif g.mode == "end" and g.endT > 6 and go and g.fadeDir == 0 then g.fadeDir, g.fadeWhy = 1, "again" end
    if not g.paused then step(g, DT) end
    g.prev = table.clone(k)
  end
  g.alpha = g.acc / DT
  local vm = g.ctx:viewModel()
  if vm then
    local px, py, em, st = vm:getNumber('px'), vm:getNumber('py'), vm:getNumber('embers'), vm:getNumber('hearts')
    local mu = vm:getNumber('music')
    if mu then
      -- 1-2 boss, 3 ruins and forest, 4 castle, 5 upper castle, 6 only rain, +10 while paused
      local b, v = g.boss, 3
      if g.mode == "end" then v = if g.endT > 3.2 then 3 else 0
      elseif g.mode == "scene" then v = 6
      elseif b then v = if b.st == "die" or g.fadeDir > 0 then 0 elseif b.rage then 2 else 1
      elseif g.zone == 3 then v = if g.p.y < 31 * T then 5 else 4 end
      mu.value = if g.paused then v + 10 else v
    end
    if px then px.value = g.p.x end
    if py then py.value = g.p.y end
    if em then em.value = g.embers end
    if st then st.value = if g.mode == "end" then 100 + g.endT elseif g.mode == "scene" then 50 elseif g.mode == "title" then -1 else g.hearts end
  end
  return true
end

---------------------------------------------------------------- drawing
local function img(g: State, r: Renderer, im: Image?, x: number, y: number, op: number?, blend: BlendMode?)
  if not im then return end
  r:save()
  r:transform(Mat2D.withTranslation(x, y))
  r:drawImage(im, g.sampler, blend or 'srcOver', op or 1)
  r:restore()
end
-- sprite standing with its bottom centre on (x, y)
local function spr(g: State, r: Renderer, s: Spr, x: number, y: number, flip: boolean?, sx: number?, sy: number?, white: boolean?, rot: number?)
  local im = if white then s.white else s.img
  if not im then return end
  r:save()
  r:transform(Mat2D.withTranslation(sn(x), sn(y)))
  if rot and rot ~= 0 then r:transform(Mat2D.withRotation(rot)) end
  r:transform(Mat2D.withScale((sx or 1) * (if flip then -1 else 1), sy or 1))
  r:transform(Mat2D.withTranslation(-floor(s.w / 2), -s.h))
  r:drawImage(im, g.sampler, 'srcOver', 1)
  r:restore()
end
local function rect(g: State, r: Renderer, x: number, y: number, w: number, h: number, col: number, op: number?)
  local d = g.dots[col]
  if not d then
    local p = Art.newPix(1, 1)
    Art.pset(p, 0, 0, col)
    d = Art.toImage(p)
    g.dots[col] = d
  end
  if not d then return end
  r:save()
  r:transform(Mat2D.withScaleAndTranslation(w, h, x, y))
  r:drawImage(d, g.sampler, 'srcOver', op or 1)
  r:restore()
end
local TITLE = { 0xFFF8D0, 0xFFE27A, 0xFFC23D, 0xFF9A35, 0xFF7A2F, 0xE2553A }
local function text(g: State, r: Renderer, s: string, x: number, y: number, col: number, scale: number?, align: number?, op: number?)
  local k = scale or 1
  local key = s .. col
  local t = g.texts[key]
  if not t then
    local p = Art.text(s, { col }, INK)
    t = { img = Art.toImage(p), w = p.w }
    g.texts[key] = t
  end
  if not t or not t.img then return end
  r:save()
  r:transform(Mat2D.withScaleAndTranslation(k, k, sn(x - t.w * k * (align or 0)), sn(y)))
  r:drawImage(t.img, g.sampler, 'srcOver', op or 1)
  r:restore()
end
local function bigText(g: State, r: Renderer, s: string, y: number, k: number, op: number)
  local t = g.titles[s]
  if not t then
    local p = Art.big(s, TITLE, INK, 0x7A2A3E)
    t = { img = Art.toImage(p), w = p.w }
    g.titles[s] = t
  end
  if not t or not t.img then return end
  r:save()
  r:transform(Mat2D.withScaleAndTranslation(k, k, sn(VW / 2 - t.w * k / 2), sn(y)))
  r:drawImage(t.img, g.sampler, 'srcOver', op)
  r:restore()
end
local function layer(g: State, r: Renderer, name: string, f: number, op: number, dy: number)
  local im = g.bg[name]
  if not im then return end
  local x = -(sn(lerpTo(g.pcx, g.cx, g.alpha) * f) % 512)
  img(g, r, im, x, dy, op)
  if x + 512 < VW then img(g, r, im, x + 512, dy, op) end
end

local BTN: { { n: string, x: number, y: number, s: string } } = {
  { n = "left", x = 30, y = 194, s = "<" }, { n = "right", x = 72, y = 194, s = ">" }, { n = "jump", x = 370, y = 194, s = "JUMP" }, { n = "attack", x = 328, y = 200, s = "HIT" }, { n = "slide", x = 366, y = 154, s = "SLIDE" },
}

-- a line of text where [SPACE] is drawn as a key. Returns its width; pass draw = false to only measure
local function wide(s: string): number return Art.textWidth(s) end
local function keyLine(g: State, r: Renderer, s: string, x: number, y: number, col: number, align: number?, measure: boolean?): number
  local total, bits = 0, {}
  local rest = s
  while #rest > 0 do
    local a, k, b = string.match(rest, "^(.-)%[(.-)%](.*)$")
    if not a or not k then table.insert(bits, { s = rest, key = false }); break end
    if #a > 0 then table.insert(bits, { s = a, key = false }) end
    table.insert(bits, { s = k, key = true })
    rest = b or ""
  end
  for _, q in bits do total += wide(q.s) + (if q.key then 7 else 0) end
  if measure then return total end
  local px = floor(x - total * (align or 0))
  for _, q in bits do
    if q.key then
      local w = wide(q.s) + 6
      rect(g, r, px, y - 3, w, 12, INK)
      rect(g, r, px + 1, y - 2, w - 2, 10, 0x8289A6)
      rect(g, r, px + 1, y - 2, w - 2, 8, 0x4A5488)
      text(g, r, q.s, px + 3, y - 1, 0xFFFFFF)
      px += w + 1
    else
      if string.find(q.s, "%S") then text(g, r, q.s, px, y, col) end
      px += wide(q.s)
    end
  end
  return total
end
local HOW = {
  { "RUN", "[A] [D]", "[<] [>]" },
  { "JUMP", "[SPACE]", "[Z]" },
  { "ATTACK", "[CLICK] OR [J]", "[X]" },
  { "SLIDE", "[SHIFT] OR [RIGHT CLICK]", "[C]" },
  { "AIM", "MOUSE OR [W] [S]", "[UP] [DOWN]" },
}
local HOW_TOUCH = {
  { "RUN", "DRAG YOUR LEFT THUMB SIDEWAYS" },
  { "JUMP", "[JUMP] AND AGAIN IN THE AIR" },
  { "ATTACK", "[HIT] 3 TIMES FOR A BIG ONE" },
  { "SLIDE", "[SLIDE] NOTHING HURTS YOU" },
  { "AIM", "LEFT THUMB UP OR DOWN + [HIT]" },
}
local TOUCH_HINT: { [string]: string } = {
  ["[A] [D] RUN    [SPACE] JUMP / ARROW KEYS WORK TOO"] = "DRAG YOUR LEFT THUMB TO RUN / PRESS [JUMP] WITH YOUR RIGHT",
  ["[CLICK] OR [J] ATTACK / HIT 3 TIMES IN A ROW. THE THIRD HIT IS THE BIG ONE"] = "[HIT] TO ATTACK / HIT 3 TIMES IN A ROW. THE THIRD HIT IS THE BIG ONE",
  ["[SPACE] AGAIN IN THE AIR / DOUBLE JUMP. HOLD IT LONGER TO GO HIGHER"] = "[JUMP] AGAIN IN THE AIR / DOUBLE JUMP. HOLD IT LONGER TO GO HIGHER",
  ["[W] + ATTACK HITS UPWARD / IN THE AIR, [S] + ATTACK STRIKES DOWN AND BOUNCES YOU"] = "LEFT THUMB UP + [HIT] STRIKES UPWARD / IN THE AIR, THUMB DOWN + [HIT] BOUNCES YOU",
  ["[SHIFT] SLIDE / FITS THROUGH LOW GAPS. NOTHING CAN HURT YOU MID-SLIDE"] = "[SLIDE] TO DUCK UNDER / FITS THROUGH LOW GAPS. NOTHING CAN HURT YOU MID-SLIDE",
}
local function controls(g: State, r: Renderer, y: number)
  if THUMBS then
    rect(g, r, 92, y, 216, 95, INK, 0.88)
    rect(g, r, 93, y + 1, 214, 1, 0x7A5560)
    rect(g, r, 93, y + 93, 214, 1, 0x7A5560)
    for i, q in HOW_TOUCH do
      text(g, r, q[1], 106, y - 3 + i * 16, 0xFFC23D)
      keyLine(g, r, q[2], 148, y - 3 + i * 16, 0xFFF6D6)
    end
    return
  end
  rect(g, r, 72, y, 256, 95, INK, 0.88)
  rect(g, r, 73, y + 1, 254, 1, 0x7A5560)
  rect(g, r, 73, y + 93, 254, 1, 0x7A5560)
  text(g, r, "KEYBOARD + MOUSE", 126, y + 7, 0xFFC23D)
  text(g, r, "KEYBOARD ONLY", 256, y + 7, 0xFFC23D)
  for i, q in HOW do
    local yy = y + 8 + i * 14
    text(g, r, q[1], 84, yy, 0xFFF6D6)
    keyLine(g, r, q[2], 126, yy, 0xB9C3E0)
    keyLine(g, r, q[3], 256, yy, 0xB9C3E0)
  end
end

local function drawBoss(g: State, r: Renderer)
  local b, B, a, t = g.boss, g.B, g.alpha, g.time
  -- ice closes off both ends of the roof
  if g.wall > 0 then
    for i = 0, 5 do
      local h = floor((30 + Art.hash(i, 4) * 44) * g.wall)
      for s = 0, 1 do
        local x = if s == 0 then AX0 - 5 + i * 3 - 6 else AX1 + 2 - i * 3
        rect(g, r, x, GY - h, 4, h, 0x3AA0D8, 0.75)
        rect(g, r, x + 1, GY - h + 2, 2, h - 2, 0x9FE4FA, 0.8)
        rect(g, r, x + 1, GY - h - 2, 1, 4, 0xE8FDFF, 0.9)
      end
    end
  end
  if not b then return end
  local x, y = lerpTo(b.lx, b.x, a), lerpTo(b.ly, b.y, a)
  local ax, ay = lerpTo(b.lax, b.ax, a), lerpTo(b.lay, b.ay, a)
  local bx, by, br = lerpTo(b.lbx, b.bx, a), lerpTo(b.lby, b.by, a), lerpTo(b.lbr, b.br, a)
  local w = b.flash > 0.03 or (b.st == "die" and t * 14 % 2 < 0.8)
  if b.st == "die" then x += sin(t * 61) * 1.5 end
  local f = b.face
  local lean = max(-0.16, min(0.16, (b.x - b.lx) / DT * 0.0011))
  -- warnings
  local slamWarn = b.st == "slam" and b.n == 0 and b.by < GY - 20
  if slamWarn then
    local q = 0.35 + 0.3 * sin(t * 26)
    rect(g, r, b.sx - 17, GY - 1, 34, 3, 0xBFF6FF, q + 0.35)
    rect(g, r, b.sx - 13, GY - 70, 26, 70, 0x7FE8FF, q * 0.5)
  end
  if b.st == "sweep" and b.n == 0 then
    rect(g, r, AX0 + 6, GY - 1, AX1 - AX0 - 12, 2, 0x7FE8FF, 0.35 + 0.3 * sin(t * 26))
  end
  img(g, r, g.glow.cold, sn(x) - 44, sn(y) - 92, 0.5 + (if b.rage then 0.3 else 0), 'additive')
  -- robe, then the helm and its crown of candles
  spr(g, r, B.robe[floor(t * 7) % 4 + 1], x, y + 1, f < 0, 1, 1 + sin(t * 2.2) * 0.02, w, -lean)
  local nod = if b.st == "stun" then 0.35 * f elseif b.st == "roar" then sin(t * 40) * 0.05 - 0.12 * f else sin(t * 1.7) * 0.04 + lean
  local hx, hy = x + f * 3 - lean * 40, y - 40 + sin(t * 2.2 + 0.7) * 1.5 + (if b.st == "stun" then 6 else 0)
  spr(g, r, B.helm, hx, hy, false, 1, 1, w, nod)
  if not w then
    local ex, ey = hx + f * 1.5 + nod * 12, hy - 11
    if b.st == "stun" then
      for i = 0, 2 do rect(g, r, sn(hx + cos(t * 6 + i * 2.1) * 17), sn(hy - 40 + sin(t * 6 + i * 2.1) * 4), 3, 3, 0xFFF3B0) end
      rect(g, r, sn(ex - 6), sn(ey), 4, 1, 0x3AA0D8); rect(g, r, sn(ex + 3), sn(ey), 4, 1, 0x3AA0D8)
    else
      local col = if b.rage then 0xFFFFFF else 0xBFF6FF
      local eh = if t % 4.1 < 0.1 then 1 else 4
      rect(g, r, sn(ex - 6), sn(ey - eh / 2), 3, eh, col); rect(g, r, sn(ex + 3), sn(ey - eh / 2), 3, eh, col)
      rect(g, r, sn(ex - 6), sn(ey - 3), 2, 2, 0x0E1024); rect(g, r, sn(ex + 4), sn(ey - 3), 2, 2, 0x0E1024)
      img(g, r, g.glow.cold, sn(ex) - 44, sn(ey) - 44, 0.35 + (if b.rage then 0.25 else 0), 'additive')
    end
    for i = -1, 1 do
      local cx, cy = hx + i * 9 + nod * 38, hy - 34 - (if i == 0 then 6 else 0) + i * nod * 8
      if b.rage or b.st == "roar" then
        for q = 0, 2 do
          local fh = (8 - q * 2) * (1 + sin(t * 15 + i * 2 + q) * 0.22)
          rect(g, r, sn(cx - 2 + q * 0.7 + sin(t * 11 + i) * 0.6), sn(cy - fh), 4 - q, fh, COLD[3 - q])
        end
      elseif floor(t * 9 + i) % 3 == 0 then rect(g, r, sn(cx + sin(t * 3 + i) * 2), sn(cy - 4 - (t * 12 + i * 3) % 9), 1, 2, 0x98A8CC, 0.6) end
    end
  end
  -- the great snuffer: bell, pole and the fist that carries it
  r:save()
  r:transform(Mat2D.withTranslation(sn(bx), sn(by)))
  r:transform(Mat2D.withRotation(br))
  rect(g, r, -2, -78, 5, 50, INK); rect(g, r, -1, -77, 3, 49, 0x7A5560); rect(g, r, -1, -77, 1, 49, 0xB98A6A)
  rect(g, r, -3, -80, 7, 4, INK); rect(g, r, -2, -79, 5, 2, 0xFFC23D)
  local bi = if w then B.bell.white else B.bell.img
  if bi then img(g, r, bi, -floor(B.bell.w / 2), -B.bell.h + 1) end
  local fi = if w then B.fist.white else B.fist.img
  if fi then img(g, r, fi, -floor(B.fist.w / 2), -62) end
  r:restore()
  local charge = b.st == "sweep" and b.n < 2
  spr(g, r, B.fist, ax, ay + 8, f < 0, if charge then 1.25 else 1, if charge then 1.25 else 1, w or (b.st == "sweep" and b.n == 0 and t * 16 % 2 < 0.7))
  if charge then img(g, r, g.glow.cold, sn(ax) - 44, sn(ay) - 44, 0.8, 'additive') end
  if b.st == "orbs" then img(g, r, g.glow.cold, sn(ax) - 44, sn(ay) - 48, 0.6 + sin(t * 18) * 0.25, 'additive') end
  -- shots
  local back = (1 - a) * DT
  for _, q in g.waves do
    local wx = q.x - q.dir * 170 * back
    for i = 0, 3 do
      local h = (13 - i * 3) * (0.75 + 0.25 * sin(t * 30 + i))
      rect(g, r, sn(wx - q.dir * i * 4 - 2), sn(GY - h), 4, h, COLD[i + 1], 0.95)
    end
    img(g, r, g.glow.cold, sn(wx) - 44, GY - 50, 0.5, 'additive')
  end
  for _, q in g.ice do
    if q.t < 0.62 then
      local o = 0.2 + 0.5 * q.t
      for i = 0, 9 do rect(g, r, q.x - 0.5, GY - 8 - i * 16 + (t * 60) % 16, 1, 7, 0x9FE4FA, o) end
      rect(g, r, q.x - 6, GY - 1, 12, 2, 0x7FE8FF, o + 0.2)
    end
    spr(g, r, B.ice, q.x + (if q.t < 0.62 then sin(t * 60) * 0.8 else 0), (if q.t < 0.62 then GY - 146 + q.t * 14 else q.y - q.vy * back), false)
  end
  for _, o in g.orbs do
    local ox, oy = o.x - o.vx * back, o.y - o.vy * back
    local c = if o.back then FIRE else COLD
    img(g, r, if o.back then g.glow.small else g.glow.cold, sn(ox) - (if o.back then 22 else 44), sn(oy) - (if o.back then 22 else 44), 0.8, 'additive')
    for i = 0, 2 do
      local s = 11 - i * 3 + sin(t * 14 + i) * 0.8
      rect(g, r, sn(ox - s / 2), sn(oy - s / 2 + 1), s, s - 2, c[3 - i]); rect(g, r, sn(ox - s / 2 + 1), sn(oy - s / 2), s - 2, s, c[3 - i])
    end
  end
end

local function drawWorld(g: State, r: Renderer)
  local S, p = g.S, g.p
  local cx = sn(lerpTo(g.pcx, g.cx, g.alpha) + sin(g.time * 83) * g.shake * 0.7)
  local cy = sn(lerpTo(g.pcy, g.cy, g.alpha) + sin(g.time * 71 + 1) * g.shake * 0.7)
  local lift = g.L.H * T - VH - lerpTo(g.pcy, g.cy, g.alpha)
  for m = 1, 3 do
    local a = g.zoneMix[m]
    if a > 0 then
      -- the first visible zone is painted solid, later ones fade over it
      local solid = a >= 1 or (m == 1) or (m == 2 and g.zoneMix[1] <= 0)
      local o = if solid then 1 else a
      img(g, r, g.bg["sky" .. m], 0, -10, o)
      if m == 3 and g.dawn > 0 then img(g, r, g.bg.sky1, 0, -10, g.dawn) end
      layer(g, r, "far" .. m, 0.12, o, sn(-30 + lift * 0.04))
      layer(g, r, "mid" .. m, 0.25, o, sn(-30 + lift * 0.09))
      layer(g, r, "near" .. m, 0.42, o, sn(-30 + lift * 0.16))
      -- keep the canopy closed when the camera climbs
      if m == 2 and lift * 0.16 > 30 then rect(g, r, 0, 0, VW, sn(-30 + lift * 0.16) + 1, 0x384834, o) end
    end
  end
  r:save()
  r:transform(Mat2D.withTranslation(-cx, -cy))
  for c = cx // CH, (cx + VW) // CH do
    for q = cy // CH, (cy + VH) // CH do
      local k = g.chunks[q * 100 + c]
      if k and k.img then img(g, r, k.img, c * CH, q * CH) end
    end
  end
  local function seen(x: number, y: number): boolean return x > cx - 40 and x < cx + VW + 40 and y > cy - 40 and y < cy + VH + 60 end
  local t = g.time
  for _, it in g.items do
    if it.got or not seen(it.x, it.y) then continue end
    if it.kind == "sign" then spr(g, r, S.sign, it.x, it.y + 1)
    elseif it.kind == "fire" then spr(g, r, S.logs, it.x, it.y + 1)
    elseif it.kind == "shroom" then
      local q = sin(it.a * 9) * it.a * 0.35
      spr(g, r, S.shroom, it.x, it.y + 1, false, 1 + q, 1 - q)
    elseif it.kind == "brazier" then spr(g, r, S.brazier, it.x, it.y + 1)
    elseif it.kind == "heart" then spr(g, r, S.heart, it.x, it.y + 4 + sin(it.t * 4) * 1.5, false, 1.3, 1.3)
    elseif it.kind == "ember" then spr(g, r, S.ember, it.x, it.y + 7 + sin(it.t * 3) * 2, sin(it.t * 9) > 0)
    elseif it.kind == "spark" or it.kind == "drop" then spr(g, r, if (it.t * 5) % 2 < 1 then S.spark1 else S.spark2, it.x, it.y + 4 + sin(it.t * 4) * 1.4) end
  end
  for _, q in g.plats do
    if seen(q.x, q.y) then
      local qx, qy = lerpTo(q.lx, q.x, g.alpha), lerpTo(q.ly, q.y, g.alpha)
      local jig = if q.mode == 1 then floor((rnd(g) - 0.5) * 3) else 0
      spr(g, r, if q.kind == "mover" then S.mover else S.crumble, qx + jig, qy + 8, false)
    end
  end
  for _, e in g.enemies do
    if e.dead or not seen(e.x, e.y) then continue end
    local w = e.flash > 0.06
    local ex, ey = lerpTo(e.lx, e.x, g.alpha), lerpTo(e.ly, e.y, g.alpha)
    if e.show > 0 then
      local up = if e.kind == "moss" then 9 else 8
      rect(g, r, sn(ex - 8), sn(ey - e.h - up - 1), 16, 4, INK)
      rect(g, r, sn(ex - 7), sn(ey - e.h - up), 14 * max(0, e.hp) / e.full, 2, 0xD9483B)
    end
    if e.kind == "dummy" then
      spr(g, r, S.dummy, ex, ey + 1, false, 1, 1, w, e.vx * math.exp(-e.t * 3.2) * sin(e.t * 15 + 0.5) * 0.55)
      continue
    end
    if e.kind == "slime" then
      local sq = if e.ground then (if e.t < 0.25 then 0.16 else sin(t * 4 + e.hx) * 0.05) else -0.16
      spr(g, r, if e.mode == 3 then S.sprout3 elseif e.vy < -20 or (e.ground and e.t < 0.25) then S.sprout2 else S.sprout1, ex, ey + 1, e.face < 0, 1 + sq, 1 - sq, w)
    elseif e.kind == "moss" then
      local f = if e.mode == 0 then 1 + floor(ex * e.face / 2) % 4 elseif e.mode == 1 then 5 + floor(t * 9) % 2 elseif e.mode == 2 then 7 + floor(t * 15) % 4 else 11
      local jig = if e.mode == 1 then floor(sin(t * 60) * 1.2) else 0
      -- the art is centred on its feet, which sit a little behind the middle of the picture
      spr(g, r, g.grump[f], ex + jig, ey + 1, e.face < 0, 1, 1, w)
      if e.mode == 1 then text(g, r, "!", ex + e.face * 6 - 2, ey - (if e.show > 0 then 49 else 33), 0xFFC23D, 2, 0) end
      if e.mode == 3 then for i = 0, 2 do rect(g, r, sn(ex + e.face * 7 + cos(t * 6 + i * 2.1) * 9), sn(ey - 21 + sin(t * 6 + i * 2.1) * 2), 2, 2, 0xFFF3B0) end end
    else
      -- pale dust moths outdoors, glowbellies in the castle
      local set = if e.hx > CASTLE then GLOW else MOTH
      local f = if e.mode == 3 then 6 elseif e.mode == 1 then 4 elseif e.mode == 2 then 4 + floor(t * 14) % 2 else FLAP[floor(t * 10 + e.hx) % 4 + 1]
      -- the belly lights the wall behind, and flares up just before a dive
      if set == GLOW then img(g, r, g.glow.small, sn(ex) - 22, sn(ey) - 27, if e.mode == 1 then 1 else 0.75 + sin(t * 5 + e.hx) * 0.12, 'additive') end
      spr(g, r, S[set[f]], ex, ey + 1, e.face < 0, 1, 1, w)
    end
  end
  drawBoss(g, r)
  -- Cinder the pup
  local dx, dy = lerpTo(g.dlx, g.dogX, g.alpha), lerpTo(g.dly, g.dogY, g.alpha) + 1
  if g.hopD > 0 then spr(g, r, S.dog2, dx, dy, g.dogF < 0)
  elseif g.dogRun then spr(g, r, if (t * 11) % 2 < 1 then S.dog1 else S.dog2, dx, dy, g.dogF < 0)
  elseif (g.dogRide or #g.trail > 0) and abs(p.vx) < 4 then spr(g, r, S.dogsit, dx, dy, p.x < g.dogX)
  else spr(g, r, S.dog3, dx, dy, g.dogF < 0) end
  -- the lantern keeper, posed from separate parts
  for _, q in g.ghosts do
    local gi = g.ghostImg
    if gi then
      r:save()
      r:transform(Mat2D.withTranslation(sn(q.x), sn(q.y + 1)))
      r:transform(Mat2D.withScale(q.f, 1))
      r:transform(Mat2D.withTranslation(-floor(S.slide2.w / 2), -S.slide2.h))
      r:drawImage(gi, g.sampler, 'srcOver', max(0, 0.42 - q.t * 1.9))
      r:restore()
    end
  end
  if g.inv <= 0 or floor(t * 14) % 2 == 0 or g.fadeDir ~= 0 then
    local x, y = lerpTo(g.plx, p.x, g.alpha), lerpTo(g.ply, p.y, g.alpha)
    local speed = min(1, abs(p.vx) / 122)
    local moving = p.ground and abs(p.vx) > 12 and not g.sliding
    r:save()
    r:transform(Mat2D.withTranslation(sn(x), sn(y + 1)))
    r:transform(Mat2D.withScale(g.face, 1))
    local function put(s: Spr, px: number, py: number, rot: number?, sx: number?, sy: number?)
      local im = s.img
      if not im then return end
      r:save()
      r:transform(Mat2D.withTranslation(px, py))
      if rot and rot ~= 0 then r:transform(Mat2D.withRotation(rot)) end
      if sx or sy then r:transform(Mat2D.withScale(sx or 1, sy or 1)) end
      r:transform(Mat2D.withTranslation(-floor(s.w / 2), -s.h))
      r:drawImage(im, g.sampler, 'srcOver', 1)
      r:restore()
    end
    -- staff held at (hx, hy), turned by rot, gripped a third of the way up
    local function staff(hx: number, hy: number, rot: number)
      r:save()
      r:transform(Mat2D.withTranslation(hx, hy))
      r:transform(Mat2D.withRotation(rot))
      put(S.staff, 0, 7)
      r:restore()
      put(S.hand, hx, hy + 1.5)
    end
    if g.sliding then
      -- drop in, hold low, then the get-up pose takes over
      local inn = min(1, g.slideAge / 0.07)
      local wob = sin(t * 46) * 0.35
      staff(-9 + inn * 2, -5 + wob, -1.75 + (1 - inn) * 1.2)
      put(S.slide2, 1, (1 - inn) * -3 + wob, (1 - inn) * -0.3, 1 + (1 - inn) * -0.12, 1 + (1 - inn) * 0.35)
      for i = 0, 3 do
        local lx = -18 - ((t * 260 + i * 23) % 34)
        rect(g, r, lx, -3 - i * 3, 9, 1, 0xFFF6D6, 0.5 * min(1, g.slideT * 5))
      end
    else
      -- feet
      local ph = g.run * 2 * math.pi
      local footA, footB, liftA, liftB = -3, 3, 0, 0
      local bob, lean = 0, 0
      if g.atk == 3 or g.atk == 6 then footA, footB = -6, 6
      elseif g.atk > 0 and g.atk < 3 and not moving then footA, footB = -4.5, 5
      elseif moving then
        footA, footB = cos(ph) * 5.5 * speed, -cos(ph) * 5.5 * speed
        liftA, liftB = max(0, -sin(ph)) * 4 * speed, max(0, sin(ph)) * 4 * speed
        bob = -abs(sin(ph)) * 1.3 * speed
        lean = 0.1 * speed
      elseif not p.ground then
        local up = max(-1, min(1, -p.vy / 200))
        footA, footB, liftA, liftB = -4, 4, 1 + up * 2, 3 - up * 2
        lean = 0.05 * speed
      else bob = -0.5 + sin(t * 3) * 0.5 end
      -- squash and stretch
      local sq = if g.land > 0 then sin(g.land / 0.13 * math.pi) * 0.2 elseif not p.ground then -min(0.12, abs(p.vy) / 2600) else 0
      if g.getUp > 0 then local q = g.getUp / 0.14; sq += q * 0.28; lean -= q * 0.3 end
      -- attack pose: k runs from wind-up to follow-through
      local rot, hx, hy = 0.12 + lean, 8.5, -8.5 + bob
      local cloak = if moving then (if floor(g.run * 6) % 2 == 0 then S.cloakRun1 else S.cloakRun2) elseif p.ground then S.cloak else S.cloakAir
      local head = if t % 3.7 < 0.12 then S.headBlink else S.head
      local headX, headY = lean * 9, 0
      if g.atk > 0 then
        local m = MOVES[g.atk]
        local a, b = m.on, m.off
        local k = if g.atkT < a then 0 else min(1, (g.atkT - a) / (b - a))
        k = 1 - (1 - k) ^ 3
        local wind = min(1, g.atkT / a)
        head, cloak = S.headFierce, S.cloakSwing
        if g.atk == 1 or g.atk == 6 then rot = -2.1 + k * 4.3; lean = -0.1 + k * 0.3
        elseif g.atk == 2 then rot = 2.3 - k * 4.0; lean = 0.2 - k * 0.12
        elseif g.atk == 3 then
          rot = -0.6 - wind * 2.1 + k * 4.9
          lean = -0.22 * wind + k * 0.5
          sq += (if g.atkT < a then 0.1 * wind elseif k < 0.8 then -0.14 else 0.12)
          bob -= (1 - k) * wind * 3
        elseif g.atk == 4 then rot = -1.7 + k * 3.4; hy = -14; headY = -1
        elseif g.atk == 5 then rot = math.pi; hy = 1; hx = 2; sq = -0.16 end
        if g.atk ~= 5 then
          hx = 3 + sin(rot) * 6.5
          hy = (if g.atk == 4 then -14 else -9) - cos(rot) * 5 + bob
        end
        headX = lean * 12
      end
      local spinRot = if g.flip > 0 and g.atk == 0 then (1 - g.flip / 0.32) * math.pi * 2 else 0
      if spinRot ~= 0 then
        r:transform(Mat2D.withTranslation(0, -10))
        r:transform(Mat2D.withRotation(spinRot))
        r:transform(Mat2D.withTranslation(0, 10))
      end
      put(S.boot, footA, -liftA, -liftA * 0.09)
      if g.atk == 0 or g.atk == 2 then staff(hx, hy, rot) end
      put(S.pack, -7.5 - sq * 4, -5.5 + bob * 0.6, lean * 0.6)
      put(cloak, 0, -3 + bob, lean, 1 + sq, 1 - sq)
      put(S.boot, footB, -liftB, -liftB * 0.09)
      put(head, headX, -9 + bob * 1.2 + headY + sq * 8, lean * 0.7, 1 + sq * 0.5, 1 - sq * 0.5)
      if g.atk > 0 and g.atk ~= 2 then staff(hx, hy, rot) end
    end
    -- the slash itself
    if g.atk > 0 then
      local m = MOVES[g.atk]
      local q = (g.atkT - m.on * 0.7) / (m.off - m.on * 0.7 + 0.05)
      if q >= 0 and q < 1 then
        local st = if q < 0.25 then 1 elseif q < 0.6 then 2 else 3
        local s = (if g.atk == 3 or g.atk == 6 then g.slashBig else g.slash)[st]
        local im = s.img
        if im then
          r:save()
          r:transform(Mat2D.withTranslation(if g.atk == 3 then 5 else 2, if g.atk == 6 then -7 else -11))
          if g.atk == 2 then r:transform(Mat2D.withRotation(-0.5)); r:transform(Mat2D.withScale(1, -1))
          elseif g.atk == 4 then r:transform(Mat2D.withRotation(-0.95))
          elseif g.atk == 5 then r:transform(Mat2D.withRotation(2.2))
          elseif g.atk == 6 then r:transform(Mat2D.withScale(1, 0.55)) end
          r:transform(Mat2D.withTranslation(-s.w / 2, -s.h / 2))
          r:drawImage(im, g.sampler, 'srcOver', 1)
          r:restore()
        end
      end
    end
    r:restore()
  end
  for _, q in g.hits do
    -- impact stars
    local k = q.t / 0.16
    local len = (if q.big then 17 else 11) * (0.5 + k * 0.7)
    r:save()
    r:transform(Mat2D.withTranslation(sn(q.x), sn(q.y)))
    r:transform(Mat2D.withRotation(q.a))
    for i = 0, 3 do
      local th = max(0.6, (if q.big then 4 else 3) * (1 - k))
      rect(g, r, len * k * 0.6, -th / 2, len * (1 - k * 0.6), th, if i % 2 == 0 then 0xFFFFFF else 0xFFC23D)
      r:transform(Mat2D.withRotation(math.pi / 2))
    end
    r:restore()
  end
  for _, q in g.parts do
    if seen(q.x, q.y) then rect(g, r, sn(q.x), sn(q.y), q.size, q.size, q.col, if q.t > q.life * 0.7 then 0.55 else 1) end
  end
  -- swamp water
  local wx0, wx1 = max(cx, 94 * T), min(cx + VW, 166 * T)
  if wx1 > wx0 and cy + VH > WATER then
    rect(g, r, wx0, WATER + 1, wx1 - wx0, 80, 0x5E7F5C, 0.72)
    rect(g, r, wx0, WATER + 14, wx1 - wx0, 80, 0x2F4A40, 0.45)
    for x = floor(wx0 / 6) * 6, wx1, 6 do
      local yy = floor(sin(x * 0.11 + t * 2) * 1.4 + 0.5)
      if x >= 94 * T then rect(g, r, x, WATER + yy, min(6, wx1 - x), 2, if Art.hash(x // 6, floor(t * 1.5)) > 0.7 then 0xF0F2C0 else 0xB9C98A) end
      if Art.hash(x // 6, 9) > 0.7 then rect(g, r, x + floor(sin(t + x) * 3), WATER + 7 + (x // 6 % 4) * 7, 9, 1, 0xB9C98A, 0.5) end
    end
  end
  local function flame(x: number, y: number, k: number)
    for i = 0, 2 do
      local h = floor((k - i * 1.6) * (1 + sin(t * 13 + x + i) * 0.18))
      local w = max(1, floor(k * 0.7) - i * 2)
      if h > 0 then
        rect(g, r, floor(x - w / 2), floor(y - h), w, h, FIRE[3 - i])
        rect(g, r, floor(x - w / 4 + sin(t * 9 + x) * 1.2), floor(y - h - k * 0.3), max(1, floor(w / 2)), floor(k * 0.3) + 1, FIRE[3 - i])
      end
    end
  end
  for _, it in g.items do
    if seen(it.x, it.y) then
      if it.kind == "torch" then flame(it.x, it.y + 3, 7)
      elseif it.kind == "fire" and it.a > 0 then flame(it.x, it.y - 4, 11)
      elseif it.kind == "brazier" and g.lit then
        flame(it.x - 7, it.y - 15, 13); flame(it.x + 7, it.y - 15, 14); flame(it.x, it.y - 15, 24)
      end
    end
  end
  -- light, added on top
  for _, it in g.items do
    if it.got or not seen(it.x, it.y) then continue end
    local fl = 0.8 + sin(t * 11 + it.x) * 0.08 + sin(t * 17.3 + it.x) * 0.06
    if it.kind == "torch" or (it.kind == "fire" and it.a > 0) then img(g, r, g.glow.warm, it.x - 56, it.y - 60, fl * (if it.x > 176 * T then 0.8 else 0.5), 'additive')
    elseif it.kind == "ember" then img(g, r, g.glow.small, it.x - 22, it.y - 22, fl * 0.9, 'additive')
    elseif it.kind == "brazier" and g.lit then
      r:save()
      r:transform(Mat2D.withTranslation(it.x, it.y - 22))
      r:transform(Mat2D.withScale(2, 2))
      img(g, r, g.glow.warm, -56, -56, fl, 'additive')
      r:restore()
    end
  end
  local lx, ly = sn(lerpTo(g.plx, p.x, g.alpha)), sn(lerpTo(g.ply, p.y, g.alpha))
  local dark = g.zoneMix[3] * (1 - g.dawn * 0.7)
  img(g, r, g.glow.small, lx + g.face * 9 - 22, ly - 40, 0.28 + dark * 0.5, 'additive')
  img(g, r, g.glow.small, lx - g.face * 8 - 22, ly - 32, 0.12 + dark * 0.4, 'additive')
  for _, q in g.popups do text(g, r, q.text, q.x, q.y - q.t * 14, q.col, 1, 0.5, min(1, (1.4 - q.t) * 3)) end
  r:restore()

  -- weather
  if g.zoneMix[1] > 0 or g.dawn > 0 then
    for i = 1, 22 do
      local x = (Art.hash(i, 1) * 400 + t * (9 + i % 5 * 3) - cx * 0.8 + sin(t + i) * 8) % 420 - 10
      local y = (Art.hash(i, 2) * 250 + t * (3 + i % 3 * 2) - cy * 0.8 + sin(t * 1.3 + i * 2) * 6) % 235 - 5
      rect(g, r, sn(x), sn(y), if i % 4 == 0 then 2 else 1, 1, if i % 3 == 0 then 0xFFFFF2 else 0xF9F6A8, 0.85 * max(g.zoneMix[1], g.dawn))
    end
  end
  if g.zoneMix[2] > 0 then
    for i = 1, 3 do rect(g, r, 0, sn(136 + i * 22 + sin(t * 0.4 + i) * 4), VW, 16 + i * 8, 0xDCDCA6, 0.07 * g.zoneMix[2]) end
    for i = 1, 14 do
      local x = (Art.hash(i, 5) * 400 - cx * 0.9 + sin(t * 0.6 + i * 3) * 26) % 420 - 10
      local y = (Art.hash(i, 6) * 250 - cy * 0.9 + cos(t * 0.5 + i * 2) * 16) % 235 - 5
      local a = max(0, sin(t * 1.6 + i * 1.7)) * g.zoneMix[2]
      if a > 0.05 then
        img(g, r, g.glow.pale, sn(x) - 18, sn(y) - 18, a * 0.6, 'additive')
        rect(g, r, sn(x), sn(y), 2, 2, 0xF4FFC0, a)
      end
    end
  end
  local rain = g.zoneMix[3] * (1 - g.dawn)
  if rain > 0 then
    for i = 1, 120 do
      local sp = 260 + i % 7 * 30
      local x = (Art.hash(i, 8) * 700 - t * 46 - cx) % (VW + 20) - 10
      local y = (Art.hash(i, 9) * 900 + t * sp - cy) % (VH + 20) - 10
      local tx, ty = (floor(x) + cx) // T, (floor(y) + cy) // T
      if not (g.L.back[ty * g.L.W + tx] or g.L.solid[ty * g.L.W + tx]) then
        rect(g, r, sn(x), sn(y), 1, 5 + i % 4, if i % 3 == 0 then 0xDCE8FF else 0x8FA6D8, 0.55 * rain)
        if g.L.solid[(ty + 1) * g.L.W + tx] and (floor(y) + cy) % T > 9 then rect(g, r, sn(x) - 1, (ty + 1) * T - cy - 2, 3, 1, 0xDCE8FF, 0.7 * rain) end
      end
    end
  end
  for m = 1, 3 do
    if g.zoneMix[m] > 0 then
      local low = sn(183 + (1 - g.zoneMix[m]) * 40 + (lerpTo(g.pcy, g.cy, g.alpha) - g.camY + 138) * 0.2)
      local x = -(sn(lerpTo(g.pcx, g.cx, g.alpha) * 1.35) % 512)
      img(g, r, g.bg["leaf" .. m], x, low)
      if x + 512 < VW then img(g, r, g.bg["leaf" .. m], x + 512, low) end
    end
  end
end

local function clockText(s: number): string
  return string.format("%d:%02d", floor(s / 60), floor(s % 60))
end

local function draw(self: Game, r: Renderer)
  local g = self.st
  if not g then return end
  local S, t = g.S, g.time
  r:save()
  r:transform(Mat2D.withScale(VIEW, VIEW))
  if g.mode == "load" then
    rect(g, r, 0, 0, VW, VH, 0x1B1C30)
    local k = 1 - (#g.jobs - g.urgent) / max(1, g.jobTotal)
    text(g, r, "GATHERING KINDLING", 200, 98, 0xF6EBC2, 1, 0.5)
    rect(g, r, 150, 112, 100, 4, 0x34385E)
    rect(g, r, 150, 112, floor(100 * k), 4, 0xFF7A2F)
    spr(g, r, S.dog1, 150 + 100 * k, 111)
    r:restore()
    return
  end
  drawWorld(g, r)
  if g.gleam > 0 then rect(g, r, 0, 0, VW, VH, 0xE8FDFF, g.gleam * 0.6) end
  if g.mode == "scene" then
    local q = floor(min(1, g.endT * 2, (7 - g.endT) * 3) * 20)
    if q > 0 then rect(g, r, 0, 0, VW, q, INK); rect(g, r, 0, VH - q, VW, q, INK) end
    if g.endT > 5.15 then
      local o = min(1, (g.endT - 5.15) * 5, (7 - g.endT) * 4)
      text(g, r, "THE SNUFFER", 200, 157, 0xD8FBFF, 4, 0.5, o)
      text(g, r, "NO FIRE BURNS WHILE I KEEP THE COLD", 200, 191, 0x7FE8FF, 1, 0.5, o)
    end
  end
  local boss = g.boss
  if boss and g.mode == "play" then
    text(g, r, "THE SNUFFER", 200, 199, 0xD8FBFF, 1, 0.5)
    rect(g, r, 89, 209, 222, 8, INK)
    rect(g, r, 90, 210, 220, 6, 0x34385E)
    rect(g, r, 90, 210, 220 * boss.show / boss.full, 6, 0xFFF6D6)
    rect(g, r, 90, 210, 220 * boss.hp / boss.full, 6, if boss.rage then 0xFF7A2F else 0x3AA0D8)
    rect(g, r, 90, 210, 220 * boss.hp / boss.full, 2, if boss.rage then 0xFFC23D else 0x7FE8FF)
    rect(g, r, 199, 209, 2, 8, INK)
    if boss.st == "orbs" and not boss.rage then keyLine(g, r, "HIT THE COLD WISPS TO SEND THEM BACK", 200, 40, 0xFFC23D, 0.5) end
  end
  if g.mode == "title" then
    if g.practice then text(g, r, "BOSS PRACTICE", 200, 198, 0x7FE8FF, 1, 0.5) end
    bigText(g, r, "EMBERWOOD", 14 + sin(t * 1.6) * 2, 4, 1)
    text(g, r, "A SMALL FIRE IN A LARGE FOREST", 200, 62, 0xFFF6D6, 1, 0.5)
    controls(g, r, 78)
    if t % 1.1 < 0.8 then keyLine(g, r, if THUMBS then "TAP TO BEGIN" else "PRESS [SPACE] OR [CLICK] TO BEGIN", 200, 184, 0xFFC23D, 0.5) end
  else
    if g.mode == "play" then
    for i = 1, 4 do img(g, r, (if i <= g.hearts then S.heart else S.heart0).img, 6 + (i - 1) * 11, 6) end
    for i = 1, g.emberTotal do img(g, r, (if i <= g.embers then S.pip else S.pip0).img, 6 + (i - 1) * 8, 18) end
    img(g, r, S.spark1.img, 366, 6)
    text(g, r, tostring(g.sparks), 376, 6, 0xFFF3B0)
    end
    if g.hintT > 0 and g.mode == "play" then
      local a, b = string.match(if THUMBS then TOUCH_HINT[g.hint] or g.hint else g.hint, "^(.-) / (.+)$")
      local l1, l2 = a or g.hint, b or ""
      local w = max(keyLine(g, r, l1, 0, 0, 0, 0, true), keyLine(g, r, l2, 0, 0, 0, 0, true)) + 20
      local x = floor(200 - w / 2)
      rect(g, r, x, 32, w, 36, INK, 0.9)
      rect(g, r, x + 1, 33, w - 2, 1, 0x7A5560)
      rect(g, r, x + 1, 66, w - 2, 1, 0x7A5560)
      keyLine(g, r, l1, 200, 40, 0xFFF6D6, 0.5)
      keyLine(g, r, l2, 200, 55, 0xFFC23D, 0.5)
    elseif g.bannerT > 0 and g.mode == "play" then
      local a = min(1, g.bannerT * 2, (3.4 - g.bannerT) * 3)
      text(g, r, g.banner, 200, 46, 0xFFF6D6, 2, 0.5, a)
      text(g, r, g.bannerSub, 200, 66, 0xFFC23D, 1, 0.5, a)
    end
    if g.mode == "end" and g.endT > 3.2 then
      bigText(g, r, "REKINDLED", 14, 4, min(1, g.endT - 3.2))
      if g.endT > 4.4 then text(g, r, "TIME " .. clockText(g.clock) .. "   EMBERS " .. g.embers .. "/" .. g.emberTotal .. "   SPARKS " .. g.sparks, 200, 64, 0xFFF6D6, 1, 0.5) end
      if g.endT > 6 and t % 1.1 < 0.75 then text(g, r, if THUMBS then "THE SNUFFER IS DEFEATED. TAP TO PLAY AGAIN" else "THE SNUFFER IS DEFEATED. PRESS JUMP TO PLAY AGAIN", 200, 78, 0xFFC23D, 1, 0.5) end
    end
    if g.touchUI and not THUMBS and g.mode == "play" then
      for _, b in BTN do
        rect(g, r, b.x - 18, b.y - 17, 36, 34, INK, 0.45)
        text(g, r, b.s, b.x + 1, b.y - 3, 0xFFF6D6, 1, 0.5)
      end
    end
  end
  if g.paused then
    rect(g, r, 0, 0, VW, VH, INK, 0.55)
    text(g, r, "PAUSED", 200, 30, 0xFFF6D6, 3, 0.5)
    controls(g, r, 62)
    keyLine(g, r, if THUMBS then "TAP TO KEEP PLAYING" else "[ESC] BACK TO THE GAME    [M] SOUND ON OR OFF", 200, 172, 0xFFC23D, 0.5)
  end
  if g.fade > 0 then
    -- a pixel iris closing on the hero
    local hx, hy = floor(g.p.x - g.cx), floor(g.p.y - 9 - g.cy)
    local rad = max(0, 1 - g.fade) * 290
    for y = 0, VH - 1, 4 do
      local d = rad * rad - (y + 2 - hy) ^ 2
      local hw = if d > 0 then floor(sqrt(d) / 4) * 4 else 0
      if hw <= 0 then rect(g, r, 0, y, VW, 4, INK)
      else
        if hx - hw > 0 then rect(g, r, 0, y, hx - hw, 4, INK) end
        if hx + hw < VW then rect(g, r, hx + hw, y, VW - hx - hw, 4, INK) end
      end
    end
  end
  r:restore()
end

---------------------------------------------------------------- input from Rive itself
local function pick(g: State, e: PointerEvent)
  local x, y = e.position.x / VIEW, e.position.y / VIEW
  g.touch[e.id] = nil
  if g.mode ~= "play" then g.touch[e.id] = "jump"; return end
  for _, b in BTN do
    if abs(x - b.x) < 21 and abs(y - b.y) < 21 then g.touch[e.id] = b.n end
  end
end
local function pointerDown(self: Game, e: PointerEvent)
  local g = self.st
  if g then g.touchUI = true; pick(g, e) end
  e:hit()
end
local function pointerMove(self: Game, e: PointerEvent)
  local g = self.st
  if g and g.touch[e.id] and g.mode == "play" then pick(g, e) end
end
local function pointerUp(self: Game, e: PointerEvent)
  local g = self.st
  if g then g.touch[e.id] = nil end
end
local function keyboardEvent(self: Game, e: KeyboardEvent): boolean
  local g = self.st
  if not g then return false end
  local on, k = e.phase ~= 'up', e.key
  if k == 263 or k == 65 then g.ext.left = on elseif k == 262 or k == 68 then g.ext.right = on
  elseif k == 265 or k == 87 then g.ext.up = on elseif k == 264 or k == 83 then g.ext.down = on
  elseif k == 32 or k == 90 or k == 75 then g.ext.jump = on elseif k == 88 or k == 74 or k == 69 then g.ext.attack = on
  elseif k == 340 or k == 344 or k == 67 or k == 76 then g.ext.slide = on
  elseif k == 256 or k == 80 then g.ext.pause = on else return false end
  return true
end
local function gamepadEvent(self: Game, e: GamepadEvent)
  local g = self.st
  if not g then return end
  local ax = e:axis(1)
  g.pad.left = ax < -0.35 or e:buttonPressed(15)
  g.pad.right = ax > 0.35 or e:buttonPressed(16)
  local ay = e:axis(2)
  g.pad.up, g.pad.down = ay < -0.5 or e:buttonPressed(13), ay > 0.5 or e:buttonPressed(14)
  g.pad.pause = e:buttonPressed(10)
  g.pad.jump, g.pad.attack, g.pad.slide = e.south, e.west, e.east
end

return function(): Node<Game>
  return {
    st = nil, init = init, advance = advance, draw = draw, pointerDown = pointerDown, pointerMove = pointerMove, pointerUp = pointerUp, pointerExit = pointerUp,
    keyboardEvent = keyboardEvent, gamepadEvent = gamepadEvent,
  }
end
