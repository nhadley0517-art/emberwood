-- Emberwood art: every sprite, tile and background is painted here, pixel by pixel.
export type Pix = { w: number, h: number, b: buffer }
export type Spr = { w: number, h: number, img: Image?, white: Image?, pix: Pix }

local Art = {}
local band, bor, lshift, rshift = bit32.band, bit32.bor, bit32.lshift, bit32.rshift
local floor, sin, min, max, abs, sqrt = math.floor, math.sin, math.min, math.max, math.abs, math.sqrt

local function abgr(c: number): number
  return bor(0xFF000000, lshift(band(c, 255), 16), band(c, 0xFF00), rshift(c, 16))
end
local function newPix(w: number, h: number): Pix
  return { w = w, h = h, b = buffer.create(w * h * 4) }
end
local function pset(p: Pix, x: number, y: number, c: number)
  if x >= 0 and y >= 0 and x < p.w and y < p.h then buffer.writeu32(p.b, (y * p.w + x) * 4, abgr(c)) end
end
local function pget(p: Pix, x: number, y: number): number
  if x < 0 or y < 0 or x >= p.w or y >= p.h then return 0 end
  return buffer.readu32(p.b, (y * p.w + x) * 4)
end
local function hash(x: number, y: number): number
  local h = (x * 374761 + y * 668265 + 90001) % 1048576
  h = (h * (h % 8191 + 7919)) % 1048573
  h = (h * (h % 4093 + 3571)) % 1048573
  return (h % 1024) / 1024
end
local function vnoise(x: number, y: number, s: number): number
  local gx, gy = x / s, y / s
  local ix, iy = floor(gx), floor(gy)
  local fx, fy = gx - ix, gy - iy
  fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
  local a, b = hash(ix, iy), hash(ix + 1, iy)
  local c, d = hash(ix, iy + 1), hash(ix + 1, iy + 1)
  local t = a + (b - a) * fx
  return t + (c + (d - c) * fx - t) * fy
end
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }
local function bay(x: number, y: number): number
  return (BAYER[(y % 4) * 4 + x % 4 + 1] + 0.5) / 16
end
local function mix(a: number, b: number, t: number): number
  local ar, ag, ab = rshift(a, 16), band(rshift(a, 8), 255), band(a, 255)
  local br, bg, bb = rshift(b, 16), band(rshift(b, 8), 255), band(b, 255)
  return floor(ar + (br - ar) * t) * 65536 + floor(ag + (bg - ag) * t) * 256 + floor(ab + (bb - ab) * t)
end
-- pick from a colour ramp, dithering between neighbours
local function ramp(cols: { number }, t: number, x: number, y: number): number
  local f = max(0, min(0.9999, t)) * (#cols - 1)
  local i = floor(f)
  if f - i > bay(x, y) then i += 1 end
  return cols[min(#cols, i + 1)]
end
local function toImage(p: Pix): Image?
  return Image.fromPixels(p.w, p.h, p.b)
end
local function blit(dst: Pix, src: Pix, ox: number, oy: number)
  for y = max(0, -oy), min(src.h, dst.h - oy) - 1 do
    for x = max(0, -ox), min(src.w, dst.w - ox) - 1 do
      local c = buffer.readu32(src.b, (y * src.w + x) * 4)
      if c ~= 0 then buffer.writeu32(dst.b, ((y + oy) * dst.w + x + ox) * 4, c) end
    end
  end
end
Art.abgr, Art.newPix, Art.pset, Art.pget, Art.hash, Art.vnoise = abgr, newPix, pset, pget, hash, vnoise
Art.bay, Art.mix, Art.toImage, Art.blit = bay, mix, toImage, blit

---------------------------------------------------------------- sprites
local PAL: { [string]: number } = {
  k = 0x1B1C30, c = 0xF6EBC2, C = 0xD0B48A, r = 0xD9483B, R = 0x8F2F4C, y = 0xFFC23D, Y = 0xFFF3B0, o = 0xFF7A2F,
  O = 0xC2452D, b = 0x7A5560, B = 0x4A3546, d = 0x2A1F3A, w = 0xFFFFFF, g = 0x4FC9B0, G = 0xC8FFF0, t = 0x2F9A92,
  T = 0x1F6F78, m = 0x9CC443, M = 0xD3EA7A, n = 0x565C8C, N = 0x34385E, s = 0x9A8F88, S = 0x6A6072, D = 0x403A52,
  h = 0xF6EBC2, p = 0x7A68B8, P = 0x4B3F80, l = 0x8FDC5C, L = 0x3FAE67, e = 0x2B7A6A, i = 0xBFD0F0, a = 0x8289A6, A = 0x59607F,
}
local function sprite(rows: { string }, outline: boolean?): Spr
  local w = 0
  for _, r in rows do w = max(w, #r) end
  local o = if outline then 1 else 0
  local p = newPix(w + o * 2, #rows + o * 2)
  for y, r in rows do
    for x = 1, #r do
      local c = PAL[string.sub(r, x, x)]
      if c then pset(p, x - 1 + o, y - 1 + o, c) end
    end
  end
  if outline then
    local ink = abgr(PAL.k)
    local q = newPix(p.w, p.h)
    buffer.copy(q.b, 0, p.b)
    for y = 0, p.h - 1 do
      for x = 0, p.w - 1 do
        if pget(q, x, y) == 0 and (pget(q, x - 1, y) ~= 0 or pget(q, x + 1, y) ~= 0 or pget(q, x, y - 1) ~= 0 or pget(q, x, y + 1) ~= 0) then
          buffer.writeu32(p.b, (y * p.w + x) * 4, ink)
        end
      end
    end
  end
  local wp = newPix(p.w, p.h)
  for i = 0, p.w * p.h - 1 do
    if buffer.readu32(p.b, i * 4) ~= 0 then buffer.writeu32(wp.b, i * 4, 0xFFFFFFFF) end
  end
  return { w = p.w, h = p.h, img = toImage(p), white = toImage(wp), pix = p }
end
Art.sprite = sprite

function Art.sprites(): { [string]: Spr }
  local S: { [string]: Spr } = {}
  S.body = sprite({
    "....kkkkkkk.....",
    "..kkcccccccck...",
    ".kCccccccccccck.",
    ".kCcccckkkkkkck.",
    "kCccckddddddddk.",
    "kCcckdddYdddYdk.",
    "kCcckdddYdddYdk.",
    "kCCckdddYdddYdk.",
    ".kCCckddddddddk.",
    "..kCCCcccccccck.",
    "..kyyyyyyyyyyk..",
    ".kRrrrrrrryyrk..",
    ".kRrrrrrrrryrk..",
    "kRRrrrrrrrrrrk..",
    "kRRrrrrrrrrrrrk.",
    "kRRkRrrrrkrrrrk.",
    ".kk.kkkkk.kkkk..",
  })
  S.blink = sprite({
    "....kkkkkkk.....",
    "..kkcccccccck...",
    ".kCccccccccccck.",
    ".kCcccckkkkkkck.",
    "kCccckddddddddk.",
    "kCcckddddddddDk.",
    "kCcckddddddddDk.",
    "kCCckdddYdddYdk.",
    ".kCCckddddddddk.",
    "..kCCCcccccccck.",
    "..kyyyyyyyyyyk..",
    ".kRrrrrrrryyrk..",
    ".kRrrrrrrrryrk..",
    "kRRrrrrrrrrrrk..",
    "kRRrrrrrrrrrrrk.",
    "kRRkRrrrrkrrrrk.",
    ".kk.kkkkk.kkkk..",
  })
  S.slide = sprite({
    "..........kkkkkk....",
    ".......kkkccccccck..",
    "..kkkkkCcccccccccck.",
    ".kRRrrryCcckkkkkkck.",
    "kRRrrrryCckdddYddYk.",
    "kRrrrrryCckdddYddYk.",
    "kRRrrrryyCcddddddk..",
    ".kRRRrrrryyCccccck..",
    "..kkkkkkkkkbbkkbbk..",
    "...........kkkkkkk..",
  })
  S.head = sprite({
    "....kkkkkkk.....",
    "..kkcccccccck...",
    ".kCccccccccccck.",
    ".kCcccckkkkkkck.",
    "kCccckddddddddk.",
    "kCcckdddYdddYdk.",
    "kCcckdddYdddYdk.",
    "kCCckdddYdddYdk.",
    ".kCCckddddddddk.",
    "..kkCCcccccckk..",
  })
  S.headBlink = sprite({
    "....kkkkkkk.....",
    "..kkcccccccck...",
    ".kCccccccccccck.",
    ".kCcccckkkkkkck.",
    "kCccckddddddddk.",
    "kCcckddddddddDk.",
    "kCcckddddddddDk.",
    "kCCckdddYdddYdk.",
    ".kCCckddddddddk.",
    "..kkCCcccccckk..",
  })
  S.headFierce = sprite({
    "....kkkkkkk.....",
    "..kkcccccccck...",
    ".kCccccccccccck.",
    ".kCcccckkkkkkck.",
    "kCccckddddddddk.",
    "kCcckdYddddYddk.",
    "kCcckddYYdYYddk.",
    "kCCckddYYdYYddk.",
    ".kCCckddddddddk.",
    "..kkCCcccccckk..",
  })
  S.cloak = sprite({
    "...kyyyyyyyyk...",
    "..kRrrrrrryyrk..",
    "..kRrrrrrrryrk..",
    ".kRRrrrrrrrrrk..",
    ".kRRrrrrrrrrrrk.",
    ".kRRkRrrrrkrrrk.",
    "..kk.kkkkk.kkk..",
  })
  S.cloakRun1 = sprite({
    "....kyyyyyyyyk..",
    "...kRrrrrrryyrk.",
    "kkkRRrrrrrrryrk.",
    "kRRRrrrrrrrrrrk.",
    ".kRRRRrrrrrrrk..",
    "..kkkRRrrrrkk...",
    ".....kkkkkk.....",
  })
  S.cloakRun2 = sprite({
    "....kyyyyyyyyk..",
    ".kkkRrrrrrryyrk.",
    "kRRRRrrrrrrryrk.",
    ".kkRRrrrrrrrrrk.",
    "..kRRRrrrrrrrk..",
    "...kkRRrrrrkk...",
    ".....kkkkkk.....",
  })
  S.cloakSwing = sprite({
    ".....kyyyyyyyyk.",
    "kk.kkRrrrrryyyrk",
    "kRkRRrrrrrrrrrrk",
    ".kRRRRrrrrrrrrk.",
    "kRRRRrrrrrrrrk..",
    ".kkkkRRrrrkkk...",
    ".....kkkkk......",
  })
  S.cloakAir = sprite({
    "...kyyyyyyyyk...",
    ".kkRrrrrrryyrk..",
    "kRRRrrrrrrryrkk.",
    "kRRrrrrrrrrrrrrk",
    ".kRkRrrrrrkrrkk.",
    "..k.kRrrrk.kk...",
    ".....kkkk.......",
  })
  S.boot = sprite({ ".kbbk.", ".kbbbk", ".kkkkk" })
  S.hand = sprite({ ".kk.", "kcck", ".kk." })
  S.slide2 = sprite({
    "....kkkkkkk.............",
    "..kkcccccccck...........",
    ".kCcccckkkkkkk..........",
    ".kCcckddddddddk.........",
    ".kCcckdYddddYdk.........",
    ".kCCckddYYdYYdkk........",
    "..kCCckdddddddkrkk......",
    "...kkyyyyyyyyyyrrrkkk...",
    "kkkRRrrrrrrrrrrrrrrbbkk.",
    "kRRRRRRrrrrrrrrrrrbbbbbk",
    ".kkkkkkkkkkkkkkkkkkkkkk.",
  })
  S.dummy = sprite({
    "....yyyyyy....",
    "..yyYYYYYyyy..",
    ".bbbbbbbbbbbb.",
    "...CccccccC...",
    "...ckccckcC...",
    "...cckckccC...",
    "...ccccccCC...",
    "....rrrrrr....",
    "bbbbCcccccbbbb",
    "...CcrrrccC...",
    "...crcccrcC...",
    "...crcrcrcC...",
    "...crcccrcC...",
    "...CcrrrccC...",
    "....CCCCCC....",
    "......bB......",
    "......bB......",
    "......bB......",
    "....bbbBBB....",
  }, true)
  S.leg1 = sprite({ "....kbbk.kbbk...", "....kbbk.kbbk...", "....kkkk.kkkk..." })
  S.leg2 = sprite({ "..kbbk....kbbk..", ".kbbk......kbbk.", ".kkk........kkk." })
  S.leg3 = sprite({ "...kbbk.kbbk....", "....kbbkbbk.....", "....kkkkkk......" })
  S.leg4 = sprite({ "....kbbkkbbk....", "...kbbk..kbbk...", "...kkk....kkk..." })
  S.pack = sprite({ "..kk..", ".kyyk.", "kyYYyk", "koYYok", "koyyok", ".kbbk.", "kbBBbk", ".kkkk." })
  S.staff = sprite({ ".kkk.", "kyYyk", "koYok", "kookk", ".kbk.", ".kbk.", ".kBk.", ".kbk.", ".kbk.", ".kBk.", ".kbk.", ".kbk.", ".kBk.", ".kbk.", ".kbk.", ".kBk.", ".kbk.", ".kbk.", "..k.." })
  local dogTop = {
    "............n..n..",
    "n..........NnNnn..",
    "nn.........NNNNNn.",
    ".Nn........NNNYNNn",
    "..NNnnnnnnnrNNNNNk",
    "..NNNNNNNNNrrNNN..",
    "..NNNNNNNNNNrN....",
    "..NNNNNNNNNNNN....",
  }
  local function dog(a: string, b: string): Spr
    local rows = table.clone(dogTop)
    table.insert(rows, a)
    table.insert(rows, b)
    return sprite(rows, true)
  end
  S.dog1 = dog("..NN.NN...NN.NN...", ".NN...NN.NN...NN..")
  S.dog2 = dog("...NNN.....NNN....", "...NN......NN.....")
  S.dog3 = dog("..NN.NN...NN.NN...", "..NN.NN...NN.NN...")
  S.dogsit = sprite({
    ".......n..n..",
    "......NnNnn..",
    "......NNNNNn.",
    "......NNNYNNn",
    "......NNNNNNk",
    ".....nrrrNN..",
    "....nNNrNN...",
    "...nNNNNNN...",
    "n..NNNNNNN...",
    "Nn.NNNN.NN...",
    ".NNNNNNNNNN..",
  }, true)
  S.sprout1 = sprite({ "....................", "....................", "....................", "....................", "......kk.kk.........", ".....kllkllk........", "......klLlk.........", "......kkLkkk........", "....kkggggggk.......", "...kgGGgggggtk......", "..kgGGggggggttk.....", "..kggggkwggkwtk.....", ".kgggggkkggkkttk....", ".kggggggggggggtk....", ".ktggggggkkgttTk....", ".kTtttttttttTTTk....", "..kkkkkkkkkkkkk....." })
  S.sprout2 = sprite({ "....................", "....................", "....................", "....................", "....................", ".....kkkkkkk........", "....klllLlllk.......", ".....kkkLkkk........", "....kkggggggk.......", "...kgGGgggggtk......", "..kgGGggggggttk.....", "..kggggkwggkwtk.....", ".kgggggkkggkkttk....", ".kggggggggggggtk....", ".ktggggggkkgttTk....", ".kTtttttttttTTTk....", "..kkkkkkkkkkkkk....." })
  S.sprout3 = sprite({ "....................", "....................", "....................", "....................", "......kk.kk.........", ".....kllkllk........", "......klLlk.........", "......kkLkkk........", "....kkggggggk.......", "...kgGGgggggtk......", "..kgGGggggggttk.....", "..kgggkggkkgtkk.....", ".kgggggkkggkkttk....", ".kggggggggggggtk....", ".ktggggggkkgttTk....", ".kTtttttttttTTTk....", "..kkkkkkkkkkkkk....." })
  S.moth1 = sprite({ "..............................", "..............................", ".....kkk..............kkk.....", "....kccck.k........k.kccck....", "...kccccckbk......kbkccccck...", "...kkooccckbkkkkkkbkcccookk...", "...kckocccckcccccckccccokck...", "....kccccckckwcckwckccccck....", ".....kCccCkckkcckkckCccCk.....", "......kCCCkccccccccCkCCk......", ".......kkk.kCCCCCCkkkkk.......", "...........krrrrrrk...........", "...........kCccccCk...........", "............kCccCk............", ".............kkkk.............", ".............................." })
  S.moth2 = sprite({ "..............................", "..............................", "..............................", "..........k........k..........", ".........kbk......kbk.........", ".....kkkk.kbkkkkkkbk.kkkk.....", "....kcccckkkcccccckkkcccck....", "...kcooccckckwcckwckcccoock...", "...kckoccckckkcckkckcccokck...", "....kccccckccccccccCkcccck....", ".....kCCCCkkCCCCCCkkCCCCk.....", "......kkkk.krrrrrrk.kkkk......", "...........kCccccCk...........", "............kCccCk............", ".............kkkk.............", ".............................." })
  S.moth3 = sprite({ "..............................", "..............................", "..........k........k..........", ".........kbk......kbk.........", "..........kbkkkkkkbk..........", "........kkkkcccccckkkk........", ".....kkkcckckwcckwckcckkk.....", "....kccccckckkcckkckccccck....", "...kcooccckccccccccCkccoock...", "...kckocccCkCCCCCCkkcccokck...", "....kccccCkkrrrrrrkkCcccck....", ".....kCCCk.kCccccCk.kCCCk.....", "......kkk...kCccCk...kkk......", ".............kkkk.............", "..............................", ".............................." })
  S.moth4 = sprite({ "..............................", "..............................", ".....kkk..............kkk.....", "....kccck.k........k.kccck....", "...kccccckbk......kbkccccck...", "...kkooccckbkkkkkkbkcccookk...", "...kckoccckkkcccckkkcccokck...", "....kccccckckkcckkckccccck....", ".....kCccCkckkcckkckCccCk.....", "......kCCCkccccccccCkCCk......", ".......kkk.kCCCCCCkkkkk.......", "...........krrrrrrk...........", "...........kCccccCk...........", "............kCccCk............", ".............kkkk.............", ".............................." })
  S.moth5 = sprite({ "..............................", "..............................", "..............................", "..........k........k..........", ".........kbk......kbk.........", ".....kkkk.kbkkkkkkbk.kkkk.....", "....kcccckkkkcccckkkkcccck....", "...kcooccckckkcckkckcccoock...", "...kckoccckckkcckkckcccokck...", "....kccccckccccccccCkcccck....", ".....kCCCCkkCCCCCCkkCCCCk.....", "......kkkk.krrrrrrk.kkkk......", "...........kCccccCk...........", "............kCccCk............", ".............kkkk.............", ".............................." })
  S.moth6 = sprite({ "..............................", "..............................", ".....kkk..............kkk.....", "....kccck.k........k.kccck....", "...kccccckbk......kbkccccck...", "...kkooccckbkkkkkkbkcccookk...", "...kckocccckcccccckccccokck...", "....kccccckkcckkcckkccccck....", ".....kCccCkckkcckkckCccCk.....", "......kCCCkccccccccCkCCk......", ".......kkk.kCCCCCCkkkkk.......", "...........krrrrrrk...........", "...........kCccccCk...........", "............kCccCk............", ".............kkkk.............", ".............................." })
  S.lamp1 = sprite({ "..............................", "..............................", ".....k..................k.....", "....knkk..kk......kk..kknk....", "....knnnkknnk....knnkknnnk....", "...knnnnnknnnkkkknnnknnnnnk...", "...knnnnnnknnnnnnnnknnnnnnk...", "...kNNkNNnknyynnyynknNNkNNk...", "...kNk.kkNknyynnyynkNkk.kNk...", "....k....kkNNwNNwNNkk....k....", "...........koyyyyok...........", "...........kyyYYyyk...........", "...........koyyyyok...........", "............kooook............", ".............kkkk.............", ".............................." })
  S.lamp2 = sprite({ "..............................", "..............................", "..............................", "..........kk......kk..........", ".........knnk....knnk.........", ".....kkkkknnnkkkknnnkkkkk.....", "....knnnnnknnnnnnnnknnnnnk....", "...knnnnnnknyynnyynknnnnnnk...", "...kNNNkNNknyynnyynkNNkNNNk...", "....kNk.kkkNNwNNwNNkkk.kNk....", ".....k....kkoyyyyokk....k.....", "...........kyyYYyyk...........", "...........koyyyyok...........", "............kooook............", ".............kkkk.............", ".............................." })
  S.lamp3 = sprite({ "..............................", "..............................", "..........kk......kk..........", ".........knnk....knnk.........", ".........knnnkkkknnnk.........", "........kkknnnnnnnnkkk........", "......kknnknyynnyynknnkk......", ".....knnnnknyynnyynknnnnk.....", "....knnnnnkNNwNNwNNknnnnnk....", "...knnnnNkNkoyyyyokNkNnnnnk...", "...knNkNk.kkyyYYyykk.kNkNnk...", "...kNk.k...koyyyyok...k.kNk...", "....k.......kooook.......k....", ".............kkkk.............", "..............................", ".............................." })
  S.lamp4 = sprite({ "..............................", "..............................", ".....k..................k.....", "....knkk..kk......kk..kknk....", "....knnnkknnk....knnkknnnk....", "...knnnnnknnnkkkknnnknnnnnk...", "...knnnnnnknnnnnnnnknnnnnnk...", "...kNNkNNnknyynnyynknNNkNNk...", "...kNk.kkNknnnnnnnnkNkk.kNk...", "....k....kkNNwNNwNNkk....k....", "...........koyyyyok...........", "...........kyyYYyyk...........", "...........koyyyyok...........", "............kooook............", ".............kkkk.............", ".............................." })
  S.lamp5 = sprite({ "..............................", "..............................", "..............................", "..........kk......kk..........", ".........knnk....knnk.........", ".....kkkkknnnkkkknnnkkkkk.....", "....knnnnnknnnnnnnnknnnnnk....", "...knnnnnnknyynnyynknnnnnnk...", "...kNNNkNNknnnnnnnnkNNkNNNk...", "....kNk.kkkNNwNNwNNkkk.kNk....", ".....k....kkoyyyyokk....k.....", "...........kyyYYyyk...........", "...........koyyyyok...........", "............kooook............", ".............kkkk.............", ".............................." })
  S.lamp6 = sprite({ "..............................", "..............................", ".....k..................k.....", "....knkk..kk......kk..kknk....", "....knnnkknnk....knnkknnnk....", "...knnnnnknnnkkkknnnknnnnnk...", "...knnnnnnknnnnnnnnknnnnnnk...", "...kNNkNNnkknnkknnkknNNkNNk...", "...kNk.kkNknkknnkknkNkk.kNk...", "....k....kkNNwNNwNNkk....k....", "...........koyyyyok...........", "...........kyyYYyyk...........", "...........koyyyyok...........", "............kooook............", ".............kkkk.............", ".............................." })
  S.ember = sprite({
    "....o....", "...oo....", "...oyo.o.", ".o.oyyoo.", ".ooyyyoo.", ".oyyYyyo.", "ooyYYYyoo", "ooyYwYyoo", ".oyyYyyo.", "..ooooo..",
  }, true)
  S.spark1 = sprite({ "..y..", ".yYy.", "yYwYy", ".yYy.", "..y.." }, true)
  S.spark2 = sprite({ "..y..", "..Y..", ".yYy.", "..Y..", "..y.." }, true)
  S.heart = sprite({ ".rr.rr.", "rwrrrrr", "rrrrrrr", "rrrrrrR", ".rrrrR.", "..rrR..", "...R..." }, true)
  S.heart0 = sprite({ ".NN.NN.", "NNNNNNN", "NNNNNNN", "NNNNNNN", ".NNNNN.", "..NNN..", "...N..." }, true)
  S.pip = sprite({ "..o..", ".oyo.", "oyYyo", "oyYyo", ".ooo." }, true)
  S.pip0 = sprite({ "..N..", ".N.N.", "N...N", "N...N", ".NNN." }, true)
  S.logs = sprite({ "...kk........kk...", "..kbbkk....kkbbk..", "..kkbbbkkkkbbbkk..", "....kkbbbbbbkk....", "..kkkbbBBBBbbkkk..", ".kbbbbkk..kkbbbbk.", "kaAkaaAkkaAkaaAkak", ".kk.kkk.kk.kkk.kk." })
  S.shroom = sprite({
    ".......kkkkkkkk.......",
    "....kkkrrrrrrrrkkk....",
    "..kkrrrccrrrrrrrrRkk..",
    ".krrrrrccrrrrccrrrRRk.",
    "krrccrrrrrrrrccrrrrRRk",
    "krrccrrrrrrrrrrrccrRRk",
    "kRrrrrrrccrrrrrrccRRRk",
    ".kRRRRRRRRRRRRRRRRRRk.",
    "..kkkkkCccccccCkkkkk..",
    "......kccccccCk.......",
    "......kcccccCCk.......",
    ".....kccccccCCCk......",
    ".....kkkkkkkkkkk......",
  })
  S.sign = sprite({ ".bbbbbbbbbbbb.", "bccccccccccccB", "bcBBBcBBcBBBcB", "bccccccccccccB", "bcBBcBBBBcBBcB", "bccccccccccccB", ".BBBBBBBBBBBB.", "......bB......", "......bB......", "......bB......", "......bB......" }, true)
  S.torch = sprite({ "aAAAa", ".bBb.", ".bBb.", ".bBb.", "..B..", "..B.." }, true)
  S.brazier = sprite({
    "a..a..a..a..a..a..a..a..a..a",
    "aaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    ".AaaaaaaaaaaaaaaaaaaaaaaaaA.",
    ".AAaaoaaaaoaaaaoaaaaoaaaaAA.",
    "..AAaaaaaaaaaaaaaaaaaaaaAA..",
    "...AAAaaaaaaaaaaaaaaaaAAA...",
    ".....AAAAaaaaaaaaaaAAAA.....",
    "........NAAAAAAAAAAN........",
    "..........NAaaaaAN..........",
    "..........NAaaaaAN..........",
    ".........NAAaaaaAAN.........",
    "........NAAaaaaaaAAN........",
    ".......NAAAaaaaaaAAAN.......",
    "......aaaaaaaaaaaaaaaa......",
    "......AAAAAAAAAAAAAAAA......",
  }, true)
  S.plank = sprite({ "kkkkkkkkkkkkkkkk", "cCcccccCccccccCc", "bbbbbbbkbbbbbbbb", "BBBBBBBkBBBBBBBB", "kkkkkkkkkkkkkkkk", "...kBk....kBk..." })
  S.crumble = sprite({
    ".cccccccccccccccccccccccccc.", "cChCccccChccccccCcccchcccccC", "CaaaCkaaaaaaCaaaakaaaaaCaaaC", "AaaaakaaaaaaaaaaaakaaaaaaaaA", "AAaaAkAaaaaAAAaaaAkAAaaaaAAA", ".AAAA.kAAAAk.kAAAAk.kAAAAAk.", "..kk...kkk....kkkk...kkkkk..",
  }, true)
  S.mover = sprite({
    ".mmmmmMmmmmmmmMmmmmmmmMmmmmmmmMmmmmmmm.", "aLmLaaLLmaaaLmLaaaaLLaaaLmLaaaLLmaaaLma", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaA", "AaaaaaaaaaaaGgGaaaaaaaaGgGaaaaaaaaaaaAA", "AAaaaaaaaaaagGgaaaaaaaagGgaaaaaaaaaaaAA", ".AAAAaaaaaaaaaaaaaaaaaaaaaaaaaaaaAAAAA.", "...AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA...",
  }, true)
  S.flower1 = sprite({ ".w.w.", "wwyww", ".wyw.", "..L..", ".lL..", "..Ll.", "..L.." })
  S.flower2 = sprite({ ".yy.", "yooy", ".yy.", ".L..", ".Ll.", "lL..", ".L.." })
  S.flower3 = sprite({ ".r.r.", ".rrr.", "..R..", "..L..", ".lL..", "..L.." })
  S.sprig = sprite({ ".....l......", "..l..l..l...", "..lL.l.Ll...", "l..LlLlL..l.", "lL..LlL..Ll.", ".LLl.L.lLL..", "...LLLLL....", ".....e......" })
  S.fern = sprite({ "....l.....l....", "..l.lL...Ll.l..", "..lL.L..L.Ll...", "l..LLeLLeLL..l.", "lLl..LeeL..lLl.", "..LLLLeeLLLL...", "l....LeeL....l.", "lLLLLLeeLLLLLl.", "......ee......." })
  S.reed = sprite({ "...b....", "...B..b.", "...B..B.", ".m.B..B.", ".m.m..B.", ".m.m..m.", ".mLm.mm.", "..Lm.m..", "..LL.L..", "..LL.L..", "..LL.L.." })
  S.banner = sprite({ "kkkkkkkkkkkk", "krrrrrrrrRRk", "krrrryrrrRRk", "krrryyyrrRRk", "krryyYyyrRRk", "krryYYYyrRRk", "krryyYyyrRRk", "krrryyyrrRRk", "krrrrrrrrRRk", "krrrrrrrrRRk", "krrrrrrrrRRk", "krrrRrrrrRRk", "krrrRrrrRRRk", "krrkkrrkkRRk", "krk..kk..kRk", "kk........kk" })
  return S
end

---------------------------------------------------------------- stone, grass and masonry
type Mat = { top: { number }, lit: { number }, body: { number }, deep: number, mortar: number }
local MATS: { Mat } = {
  { top = { 0xD9F98A, 0x9BE35F, 0x55BE62, 0x2F8F68 }, lit = { 0xFFF6D6, 0xF3E3B4, 0xD8C495 }, body = { 0x86AF9A, 0x52918A, 0x3A7478 }, deep = 0x2A5563, mortar = 0x24485A },
  { top = { 0xE0EC6E, 0xA9CB45, 0x6C983C, 0x456F3A }, lit = { 0xC9C79A, 0xA6A97A, 0x848C62 }, body = { 0x67754F, 0x4D5D45, 0x3B4A3C }, deep = 0x26352F, mortar = 0x23302C },
  { top = { 0xC9D8F2, 0x98A8CC, 0x7480A6, 0x555E88 }, lit = { 0x8E97B8, 0x747DA0, 0x626A8E }, body = { 0x515A7E, 0x414A6E, 0x353C5E }, deep = 0x20233F, mortar = 0x1D1F38 },
}
-- colour of one world pixel of solid stone. d* = distance in px to the nearest open air that way
local function stone(m: number, x: number, y: number, dt: number, dl: number, dr: number, db: number, dd: number): number
  local M = MATS[m]
  local g = 3 + floor(hash(x, 11) * 3.5) + floor(vnoise(x, m, 7) * 4)
  if dt < g then
    if dt == 0 then return M.top[1] end
    if dt >= g - 1 then return M.top[4] end
    if dt >= g - 3 then return M.top[3] end
    return M.top[2]
  end
  if dt == g then return M.mortar end
  local rh = if m == 3 then 14 else 11
  local bw = if m == 3 then 26 else 19
  local row = floor(y / rh)
  local xx = x + floor(hash(row, 7) * bw) + row * 5
  local col = floor(xx / bw)
  local fx, fy = xx % bw, y % rh
  local near = min(dt, dl + 5, dr + 7, db + 9, dd + 6)
  local ds = min(dt, dd + 7)
  local far = near + (bay(x, y) - 0.5) * 9
  if far > 42 then return M.deep end
  if fx == 0 or fy == 0 then return if far > 30 then M.deep else M.mortar end
  if (fx == 1 or fx == bw - 1) and (fy == 1 or fy == rh - 1) then return M.mortar end
  local h = hash(col, row)
  local tone = 0
  if ds + (bay(x, y) - 0.5) * 5 < 13 then tone = 0 elseif ds < 24 then tone = 2 else tone = 3 end
  tone += floor(h * 2)
  if fy == 1 or fx == 1 then tone -= 1 end
  if fy == rh - 1 or fx == bw - 1 then tone += 1 end
  if dl < 2 then tone -= 2 elseif dr < 2 then tone += 1 end
  if db < 3 then tone += 1 end
  if hash(x, y) > 0.965 then tone += 1 end
  -- cracks and moss patches
  if h > 0.8 and abs(fx - fy - 3 - floor(hash(fy, col) * 3)) < 1 then tone += 2 end
  if m < 3 and vnoise(x, y, 6) + (if fy < 4 then 0.12 else 0) > 0.83 and far < 34 then return M.top[if hash(x, y) > 0.5 then 3 else 4] end
  if far > 30 and tone < 5 then tone = 5 end
  tone = max(0, min(6, tone))
  if tone < 3 then return M.lit[tone + 1] end
  if tone < 6 then return M.body[tone - 2] end
  return M.mortar
end
local function backStone(m: number, x: number, y: number): number
  local M = MATS[m]
  local rh, bw = 12, 22
  local row = floor(y / rh)
  local xx = x + (row % 2) * 11
  local fx, fy = xx % bw, y % rh
  local h = hash(floor(xx / bw) + 31, row)
  local base = mix(M.deep, M.body[3], 0.28 + 0.3 * h)
  if fx == 0 or fy == 0 then return mix(M.deep, 0x101226, 0.35) end
  if fy == 1 or fx == 1 then return mix(base, M.body[2], 0.3) end
  if hash(x, y) > 0.95 then return mix(base, M.deep, 0.6) end
  if m ~= 3 and vnoise(x, y, 8) > 0.72 then return mix(base, M.top[4], 0.55) end
  return base
end
Art.stone, Art.backStone, Art.mats = stone, backStone, MATS

---------------------------------------------------------------- scenery stamps
local LEAF: { { number } } = {
  { 0x1F4F5E, 0x2B7A6A, 0x3FAE67, 0x7FD85E, 0xC4F27A },
  { 0x22362F, 0x3C5638, 0x5F7F3C, 0x8FAE45, 0xC3D35C },
  { 0x1D2140, 0x2B345A, 0x3E4C76, 0x5A6C96, 0x7F92B8 },
}
local function rooted(p: Pix, fromTop: boolean): Pix
  local w, h = p.w, p.h
  local seen = buffer.create(w * h)
  local stack: { number } = {}
  local function visit(x: number, y: number)
    if y < 0 or y >= h then return end
    if w == 512 then x %= w elseif x < 0 or x >= w then return end
    local i = y * w + x
    if buffer.readu8(seen, i) == 0 and buffer.readu32(p.b, i * 4) ~= 0 then
      buffer.writeu8(seen, i, 1)
      table.insert(stack, i)
    end
  end
  for x = 0, w - 1 do visit(x, h - 1); if fromTop then visit(x, 0) end end
  while #stack > 0 do
    local i = table.remove(stack) :: number
    local x, y = i % w, i // w
    visit(x - 1, y); visit(x + 1, y); visit(x, y - 1); visit(x, y + 1)
    visit(x - 1, y - 1); visit(x + 1, y - 1); visit(x - 1, y + 1); visit(x + 1, y + 1)
  end
  for i = 0, w * h - 1 do if buffer.readu8(seen, i) == 0 then buffer.writeu32(p.b, i * 4, 0) end end
  return p
end
function Art.tree(m: number, w: number, h: number, seed: number): Pix
  local p = newPix(w, h)
  local L = LEAF[m]
  local ch = floor(h * 0.62)
  local cx = floor(w / 2)
  for y = floor(ch * 0.6), h - 1 do
    local t = y / h
    local lean = floor(sin(t * 5 + seed) * 3)
    local hw = 3 + floor(w * 0.035) + (if t > 0.88 then floor((t - 0.88) * 60) else 0)
    for x = -hw, hw do
      local s = (x + hw) / (hw * 2)
      local c = if s < 0.22 then 0x9A7468 elseif s < 0.6 then 0x6F4D58 else 0x463346
      if hash(x + seed, floor(y / 3)) > 0.8 then c = 0x3A2B40 end
      if m == 2 and vnoise(x + seed * 9, y, 5) > 0.6 then c = L[3] end
      pset(p, cx + x + lean, y, c)
    end
  end
  local blobs: { { number } } = {}
  for i = 1, 11 do
    local a = hash(i, seed) * 6.28
    local d = sqrt(hash(i + 40, seed))
    local r = w * (0.13 + hash(i + 80, seed) * 0.1)
    table.insert(blobs, { cx + math.cos(a) * d * (w / 2 - r - 2), ch * 0.5 + sin(a) * d * (ch / 2 - r * 0.8 - 1), r })
  end
  table.insert(blobs, { cx, ch * 0.5, w * 0.24 })
  for y = 0, ch + 4 do
    for x = 0, w - 1 do
      local best = -9
      for _, q in blobs do
        local dx, dy = (x - q[1]) / q[3], (y - q[2]) / (q[3] * 0.82)
        local dd = dx * dx + dy * dy
        local edge = 1 + (hash(floor(x / 2) + seed, floor(y / 2)) - 0.5) * 0.34
        if dd < edge then best = max(best, 0.52 - dx * 0.3 - dy * 0.52) end
      end
      if best > -9 then
        local t = best * 0.8 + (hash(floor((x + y) / 2) + seed, floor((x - y) / 3)) - 0.5) * 0.45 + 0.1
        pset(p, x, y, L[max(1, min(5, floor(t * 5) + 1))])
      end
    end
  end
  return rooted(p, false)
end
function Art.bush(m: number, w: number, h: number, seed: number): Pix
  local p = newPix(w, h)
  local L = LEAF[m]
  for x = 0, w - 1 do
    local e = sqrt(max(0, 1 - (2 * x / w - 1) ^ 2))
    local top = h - (h - 3) * e * (0.7 + 0.3 * vnoise(x + seed * 13, 0, 6)) - hash(x, seed) * 2
    for y = max(0, floor(top)), h - 1 do
      local t = 1 - (y - top) / h * 1.3 + (hash(floor((x + y) / 2) + seed, floor((x - y) / 3)) - 0.5) * 0.5
      pset(p, x, y, L[max(1, min(5, floor(t * 4.4) + 1))])
    end
  end
  return p
end
function Art.column(m: number, w: number, h: number, broken: boolean, seed: number): Pix
  local p = newPix(w + 8, h)
  local M = MATS[m]
  for y = 0, h - 1 do
    local cap = (not broken and y < 9) or y >= h - 6
    local x0, x1 = 4, w + 3
    if cap then x0, x1 = (if y % 5 == 4 then 1 else 0), w + 7 - (if y % 5 == 4 then 1 else 0) end
    for x = x0, x1 do
      if not (broken and y < 7 + vnoise(x, seed, 4) * 14) then
        local s = (x - x0) / (x1 - x0)
        local c = if s < 0.34 then M.lit[1] elseif s < 0.55 then M.lit[2] elseif s < 0.7 then M.body[1] else M.body[2]
        if not cap and (x - 4) % 4 == 3 then c = if s < 0.55 then M.lit[3] else M.body[3] end
        if y % 27 == 26 or (cap and y % 5 == 4) then c = M.body[3] end
        if vnoise(x + seed * 7, y, 7) > 0.76 then c = M.top[if s < 0.5 then 2 else 3] end
        pset(p, x, y, c)
      end
    end
  end
  return p
end
-- a masonry arch: solid stone with an opening cut out, and moss hanging off it
function Art.arch(m: number, w: number, h: number, pier: number, thick: number, seed: number): Pix
  local p = newPix(w, h)
  local M = MATS[m]
  local rx, ry = w / 2 - pier, h - thick
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local dx, dy = (x - w / 2 + 0.5) / rx, (h - y) / ry
      local d = dx * dx + dy * dy
      if d >= 1 then
        local c = backStone(m, x + seed * 37, y)
        if d < 1.28 then c = if floor(math.atan2(dy, dx) * 11) % 2 == 0 then M.body[2] else M.body[1] end
        if d < 1.05 then c = M.deep end
        if y < 3 then c = M.body[1] end
        pset(p, x, y, c)
      end
    end
  end
  for x = 0, w - 1 do
    local len = hash(floor(x / 2), seed) ^ 3 * 26
    for y = 0, h - 1 do
      if pget(p, x, y) ~= 0 and pget(p, x, y + 1) == 0 and y < h - 2 then
        for i = 0, floor(len) do
          if y + i < h then pset(p, x, y + i, M.top[if i > len - 3 then 2 elseif i > len / 2 then 3 else 4]) end
        end
        break
      end
    end
  end
  return p
end
-- small things buried deep in the stone
function Art.relic(kind: number, m: number): Pix
  local p = newPix(16, 12)
  local M = MATS[m]
  local a, b = mix(M.deep, M.body[3], 0.75), mix(M.deep, 0x101226, 0.35)
  local rows = ({
    { "aaaaaaaaaa......", "a........b..aaa.", "a........b..a.b.", "bbbbbbbbbb..bbb." },
    { "...aaaa.........", "..aaaaaa........", "..abaaba..aaa...", "..aaaaaa.aa.aa..", "...abab...aaa...", "...a.a.........." },
    { "..aaaaaaaaaaa...", "..a...a.....b...", "..bbbbbbbbbbb...", ".......aaaaaaa..", ".......a.....b..", ".......bbbbbbb.." },
    { "....aa..........", "...a..b...aa....", "...a..b..a..b...", "....bb....bb....", ".......aa.......", ".......bb......." },
  })[kind]
  for y, r in rows do
    for x = 1, #r do
      local c = string.sub(r, x, x)
      if c ~= "." then pset(p, x - 1, y - 1, if c == "a" then a else b) end
    end
  end
  return p
end
function Art.window(lit: boolean): Pix
  local p = newPix(26, 42)
  for y = 0, 41 do
    for x = 0, 25 do
      local ax, ay = (x - 12.5), (y - 13)
      local ins = abs(ax) < 8 and y < 37 and (y >= 13 or ax * ax + ay * ay < 66)
      local out = abs(ax) < 12 and (y >= 13 or ax * ax + ay * ay < 146)
      if ins then
        if abs(ax) < 1 or y == 24 then pset(p, x, y, 0x1D1F38)
        else pset(p, x, y, if lit then ramp({ 0xFFE08A, 0xFF9A3D, 0xC2552D }, y / 38, x, y) else ramp({ 0x5C7CA8, 0x7FA3C4, 0xA9C6D8 }, y / 38, x, y)) end
      elseif out then pset(p, x, y, if x < 5 or y < 4 then 0x747DA0 else 0x414A6E) end
    end
  end
  return p
end

---------------------------------------------------------------- parallax backgrounds (512 px wide, tile sideways)
function Art.sky(m: number): Pix
  local p = newPix(400, 244)
  local cols = ({
    { 0x4FB8BE, 0x6FCDBE, 0x9FE0C0, 0xCDEFC4, 0xF4F6CF, 0xFFF3C4 },
    { 0x4E6A52, 0x6D8860, 0x8FA66E, 0xB3BF82, 0xCFD296, 0xDCDCA6 },
    { 0x1C1E42, 0x262C5A, 0x35437A, 0x4C6496, 0x6D8DB2, 0x93B0C4 },
  })[m]
  for y = 0, 243 do
    for x = 0, 399 do
      pset(p, x, y, ramp(cols, y / 216, x, y))
    end
  end
  local sx, sy, r = ({ 296, 214, 304 })[m], ({ 56, 70, 50 })[m], ({ 17, 20, 13 })[m]
  local sc = ({ 0xFFFBE6, 0xE9E7BA, 0xEAF1FF })[m]
  for y = -r * 2, r * 2 do
    for x = -r * 2, r * 2 do
      local d = sqrt(x * x + y * y)
      if d < r then
        local c = sc
        if m == 3 and vnoise(x + 50, y + 50, 6) > 0.62 then c = 0xBFD0F0 end
        pset(p, sx + x, sy + y, c)
      elseif d < r * 1.9 and bay(sx + x, sy + y) > 0.35 + (d - r) / r * 0.75 then pset(p, sx + x, sy + y, mix(sc, cols[3], 0.45)) end
    end
  end
  if m == 3 then
    for i = 1, 90 do pset(p, floor(hash(i, 3) * 400), floor(hash(i, 4) * 125), if i % 4 == 0 then 0xFFFFFF else 0x8FA6D8) end
  end
  if m ~= 2 then
    for i = 1, 9 do
      local x0, y0, w = hash(i, 21) * 380, 16 + hash(i, 22) * 96, 26 + hash(i, 23) * 60
      for x = 0, floor(w) do
        local hh = sqrt(max(0, 1 - (2 * x / w - 1) ^ 2)) * (3 + vnoise(x, i * 9, 9) * 9)
        for y = 0, floor(hh) do
          pset(p, floor(x0) + x, floor(y0 - y), if m == 1 then (if y > hh - 3 then 0xFFFFF2 else 0xDDF3DC) else (if y > hh - 2 then 0x5B74A4 else 0x3B4C80))
        end
      end
    end
  end
  return p
end
local LW, LH = 512, 262
-- rolling treeline with ruins standing in it
function Art.ridge(base: number, amp: number, cols: { number }, fog: number, seed: number, ruins: number, stonec: { number }): Pix
  local p = newPix(LW, LH)
  local tau = math.pi * 2 / LW
  for i = 1, ruins do
    local rx = floor((i - 0.5 + (hash(i, seed) - 0.5) * 0.5) * LW / ruins)
    local rh, rw = floor(44 + hash(i + 5, seed) * 46), floor(24 + hash(i + 9, seed) * 46)
    local kind = floor(hash(i + 14, seed) * 3)
    for y = 0, rh do
      for x = 0, rw do
        local keep = y > vnoise(x + i * 50, seed, 7) * 16
        local dx, dy = (x - rw / 2) / (rw * 0.3), (y - rh * 0.42) / (rh * 0.24)
        if kind < 2 and abs(dx) < 1 and (y > rh * 0.42 or dx * dx + dy * dy < 1) then keep = false end
        if kind == 2 and y < 6 and floor(x / 5) % 2 == 0 then keep = false end
        if keep then
          local c = if x < rw * 0.25 or y < 4 then stonec[1] elseif (y % 9 == 0) or ((x + floor(y / 9) * 6) % 13 == 0) then stonec[3] else stonec[2]
          pset(p, (rx + x) % LW, base - rh + y + 14, c)
        end
      end
    end
  end
  for x = 0, LW - 1 do
    local top = base + sin(x * tau * 2 + seed) * amp + sin(x * tau * 5 + seed * 2) * amp * 0.5
    local bump = 0
    for k = -1, 1 do
      local cell = floor(x / 22) + k
      local c = cell % 24
      local r = 11 + hash(c, seed) * 13
      local dx = x - (cell * 22 + 11 + (hash(c, seed + 1) - 0.5) * 12)
      if abs(dx) < r and cell * 22 < LW + 22 then bump = max(bump, sqrt(r * r - dx * dx) * (0.8 + hash(c, seed + 2) * 0.7)) end
    end
    top = floor(top - bump - hash(floor(x / 2), seed) * 3)
    for y = max(0, top), LH - 1 do
      local d = y - top
      local t = d / 26 + (hash(floor((x + y) / 2), floor((x - y) / 3) + seed) - 0.5) * 0.55
      local c = cols[max(1, min(#cols, floor(t * #cols) + 1))]
      if (y - base) / 46 > bay(x, y) then c = fog end
      pset(p, x, y, c)
    end
  end
  return rooted(p, false)
end
function Art.trunks(n: number, wide: number, c1: number, c2: number, c3: number, fog: number, seed: number, canopy: number): Pix
  local p = newPix(LW, LH)
  for i = 1, n do
    local cx = (i - 0.5 + (hash(i, seed) - 0.5) * 0.7) * LW / n
    local w = wide * (0.6 + hash(i + 3, seed) * 0.8)
    for y = 0, LH - 1 do
      local t = y / LH
      local hw = w * (1 + max(0, t - 0.66) ^ 2 * 14) * (1 + max(0, 0.18 - t) * 2.5) / 2
      local lean = sin(t * 3 + i * 2) * w * 0.45
      for x = floor(-hw), floor(hw) do
        local s = (x + hw) / (hw * 2)
        local c = if s < 0.16 then c1 elseif s < 0.62 then c2 else c3
        if hash(floor((x + sin(y / 9) * 2) / 3) + i, floor(y / 14)) > 0.78 then c = c3 end
        if (y - 160) / 60 > bay(x + floor(cx), y) then c = fog end
        pset(p, floor(cx + x + lean) % LW, y, c)
      end
    end
    -- a couple of bare branches, grown out of the trunk where it really stands at that height
    for b = 1, 3 do
      local by, dir = floor(34 + hash(i, b + seed) * 74), if (b + i) % 2 == 0 then 1 else -1
      local bt = by / LH
      local side = cx + sin(bt * 3 + i * 2) * w * 0.45 + dir * (w * (1 + max(0, 0.18 - bt) * 2.5) / 2 - 3)
      local long = floor(22 + hash(b, i) * 28)
      for k = 0, long do
        local yy = floor(by - k * 0.5 - sin(k / 5) * 2)
        local thick = floor((1 - k / long) * (2 + w * 0.09)) + (if k < 4 then 4 - k else 0)
        local x = floor(side + dir * k) % LW
        for q = 0, thick do pset(p, x, yy + q, if q == 0 and thick > 1 then c1 else c2) end
        if k > 5 and k % 6 == 3 then
          for q = 1, floor(hash(k, i + b) * 16) do pset(p, x, yy + thick + q, c3) end
        end
      end
    end
  end
  for x = 0, LW - 1 do
    local d = canopy * (0.55 + 0.45 * sin(x * math.pi * 2 / LW * 4 + seed)) + hash(floor(x / 3), seed) * 9 + hash(floor(x / 11), seed + 4) * 12
    for y = 0, floor(d) do pset(p, x, y, if y > d - 3 then c2 else c3) end
  end
  return rooted(p, true)
end
function Art.towers(n: number, base: number, c1: number, c2: number, c3: number, fog: number, seed: number): Pix
  local p = newPix(LW, LH)
  for i = 1, n do
    local w = floor(20 + hash(i, seed) * 30)
    local h = floor(46 + hash(i + 7, seed) * 92)
    local cx = floor((i - 0.5 + (hash(i + 2, seed) - 0.5) * 0.5) * LW / n)
    local roof = hash(i + 11, seed) > 0.5
    for y = -30, LH - (base - h) do
      local hw = w / 2 + (if y >= 0 and y < 9 then 3 else 0)
      local ok = y >= 0
      if y < 0 then
        if roof then hw = (30 + y) / 30 * (w / 2 + 3); ok = true else ok = y > -6 end
      end
      if ok then
        for x = floor(-hw), floor(hw) do
          local s = (x + hw) / (hw * 2 + 1)
          local c = if s < 0.2 then c1 elseif s < 0.7 then c2 else c3
          if y < 0 and not roof and floor((x + 60) / 4) % 2 == 0 then continue end
          if y > 12 and y % 22 < 8 and abs(x - (if floor(y / 22) % 2 == 0 then -4 else 5)) < 2 and hash(i, floor(y / 22)) > 0.35 then c = if hash(i + 3, floor(y / 22)) > 0.4 then 0xFFB347 else 0x151830 end
          if (base - h + y - base + 34) / 50 > bay(x + cx, y) then c = fog end
          pset(p, (cx + x) % LW, base - h + y, c)
        end
      end
    end
  end
  for x = 0, LW - 1 do
    -- mist gathers between the towers, so none of them ends in mid-air
    for y = base - 40, LH - 1 do
      if pget(p, x, y) == 0 and (y - base + 40) / 56 > bay(x, y) then pset(p, x, y, fog) elseif y >= base + 16 then pset(p, x, y, fog) end
    end
  end
  return rooted(p, false)
end
-- dark leaves framing the bottom of the screen
function Art.foliage(m: number): Pix
  local p = newPix(LW, 64)
  local c = ({ { 0x173A4C, 0x1F5560, 0x2B7A6A }, { 0x17231F, 0x24372B, 0x3C5638 }, { 0x12142A, 0x1A1E3A, 0x262C52 } })[m]
  for i = 1, 64 do
    local x0 = hash(i, m + 60) * LW
    local env = 0.35 + 0.65 * abs(sin(x0 * math.pi * 2 / LW * 1.5))
    local len, dir = (18 + hash(i, m + 61) * 34) * env, (hash(i, m + 62) - 0.5) * 1.5
    for k = 0, floor(len) do
      local x, y = x0 + dir * k + dir * k * k / 60, 64 - k
      local r = (if k % 7 < 4 then 2.5 + k % 7 * 1.6 else 1.5) * (1 - k / len * 0.55) + (if k < 14 then 5 else 0)
      for q = floor(-r), floor(r) do pset(p, floor(x + q) % LW, floor(y), c[if q < 0 and k > len * 0.6 then 3 elseif q <= 0 then 2 else 1]) end
    end
  end
  return rooted(p, false)
end
-- a crescent swept clockwise from angle a0 to a1 (0 = straight up). stage 1 opens, 2 is full, 3 fades
local function finish(p: Pix): Spr
  local q = newPix(p.w, p.h)
  buffer.copy(q.b, 0, p.b)
  local ink = abgr(0x12132A)
  for y = 0, p.h - 1 do
    for x = 0, p.w - 1 do
      if pget(q, x, y) == 0 and (pget(q, x - 1, y) ~= 0 or pget(q, x + 1, y) ~= 0 or pget(q, x, y - 1) ~= 0 or pget(q, x, y + 1) ~= 0) then buffer.writeu32(p.b, (y * p.w + x) * 4, ink) end
    end
  end
  local wp = newPix(p.w, p.h)
  for i = 0, p.w * p.h - 1 do
    if buffer.readu32(p.b, i * 4) ~= 0 then buffer.writeu32(wp.b, i * 4, 0xFFFFFFFF) end
  end
  return { w = p.w, h = p.h, img = toImage(p), white = toImage(wp), pix = p }
end
local IRON = { 0xE4EEFF, 0xA9B9DE, 0x7886B4, 0x4F5A8A, 0x343B66, 0x232849 }
-- a cast bell. face = true hollows it out as a helm and sets three candles on top
function Art.bell(w: number, h: number, face: boolean): Spr
  local top = if face then 14 else 5
  local p = newPix(w + 4, h + top + 2)
  local cx = (w + 4) / 2
  for y = 0, h - 1 do
    local u = y / (h - 1)
    local hw = w / 2 * (if u < 0.34 then 0.66 * sqrt(1 - (1 - u / 0.34) ^ 2 * 0.86) else 0.66 + 0.34 * ((u - 0.34) / 0.66) ^ 2.4)
    for x = floor(cx - hw), floor(cx + hw) do
      local s = (x + 0.5 - cx) / hw
      if abs(s) <= 1 then
        local lum = 0.5 - s * 0.55 - (u - 0.4) * 0.3 + (if abs(s + 0.45) < 0.1 then 0.4 else 0) + (bay(x, y) - 0.5) * 0.18
        local c = IRON[max(1, min(6, 6 - floor(lum * 6)))]
        local band = (u > 0.32 and u < 0.41) or u > 0.88
        if band then c = if lum > 0.62 then 0xFFE9A0 elseif lum > 0.38 then 0xE0A040 elseif lum > 0.16 then 0xA0642F else 0x693C30 end
        if u > 0.41 and u < 0.45 then c = IRON[6] end
        if hash(x, y + 90) > 0.96 and not band then c = IRON[5] end
        if face and u > 0.5 and u < 0.86 then
          local e = (s / 0.72) ^ 2 + ((u - 0.68) / 0.18) ^ 2
          if e < 1 then c = if e > 0.78 then IRON[6] else 0x0E1024 end
        end
        pset(p, x, y + top, c)
      end
    end
  end
  if face then
    for i = -1, 1 do
      local bx = floor(cx) + i * 9 - 2
      local ty = if i == 0 then 1 else 7
      for y = ty, top + (if i == 0 then 1 else 5) do
        for x = 0, 4 do
          if y > ty or x == 1 or x == 2 then pset(p, bx + x, y, if x == 0 then 0xFFF6D6 elseif x < 3 then 0xE8DCC0 else 0xB4A294) end
        end
      end
      pset(p, bx + 4, ty + 4, 0xFFF6D6); pset(p, bx + 4, ty + 5, 0xE8DCC0)
      pset(p, bx + 2, ty - 1, 0x232849)
    end
  else
    for y = 0, 5 do for x = -3, 3 do if y < 2 or abs(x) == 3 or y > 4 then pset(p, floor(cx) + x, y + 1, if x < 0 then 0xE0A040 else 0xA0642F) end end end
  end
  return finish(p)
end
function Art.robe(frame: number): Spr
  local w, h = 70, 58
  local p = newPix(w, h)
  local ph = frame * math.pi / 2
  local C = { 0xA592E6, 0x7765BE, 0x574894, 0x3E346F, 0x2A244F, 0x1C1938 }
  for x = 1, w - 2 do
    local dx = x + 0.5 - w / 2
    local len = h - 5 - 9 * abs(sin(x * 0.24 + sin(ph) * 0.35)) - (dx / 35) ^ 2 * 7 + sin(ph + x * 0.12) * 2
    for y = 1, floor(len) do
      local u = y / h
      local hw = 12 + 15 * min(1, u * 3.4) ^ 0.55 + u * 6 + sin(ph + u * 5) * 1.3 * u
      if abs(dx) < hw then
        local s = dx / hw
        local fold = sin(dx * 0.46 + sin(u * 4 + ph) * 0.9 * u)
        local lum = 0.46 - s * 0.36 + fold * 0.17 - u * 0.16 + (bay(x, y) - 0.5) * 0.16
        if s < -0.9 then lum += 0.3 end
        local c = C[max(1, min(6, 6 - floor(lum * 6)))]
        if y > len - 3 then c = C[min(6, 5)] end
        -- fur mantle and a gold clasp
        local edge = 13 + 4 * abs(sin(dx * 0.55)) - abs(s) * 2
        if y < edge then
          local v = lum + 0.18 + (hash(x, y // 2) - 0.5) * 0.3
          c = if v > 0.75 then 0xE4EEFF elseif v > 0.52 then 0xB2C0E2 elseif v > 0.3 then 0x8592BE else 0x56618F
          if y > edge - 1.5 then c = 0x343B66 end
        end
        if abs(dx) < 2 and y >= edge then c = if dx < 0 then 0xE0A040 else 0xA0642F end
        local q = dx * dx + (y - 16) ^ 2
        if q < 22 then c = if q < 7 then 0x7FE8FF elseif dx + y - 16 < 0 then 0xFFE9A0 else 0xC07F36 end
        pset(p, x, y, c)
      end
    end
  end
  return finish(p)
end
function Art.fist(): Spr
  local rows = {
    "...bbbbbbbb.....", "..baaabaaabbb...", ".baaaabaaabccb..", ".bbbbbbbbbbccdb.", "baabaabaabcccdd.", "baabaabaabccddd.", "bccbccbccbcddde.",
    ".ddeddeddeddde..", ".gggggggggggg...", ".hgghgghgghhh...", "..cbbbbccccdd...", "..cbbbcccddde...", "...ccccdddde....",
  }
  local col: { [string]: number } = { a = 0xE4EEFF, b = 0xA9B9DE, c = 0x7886B4, d = 0x4F5A8A, e = 0x343B66, g = 0xE0A040, h = 0xA0642F }
  local p = newPix(20, 16)
  for y, r in rows do
    for x = 1, #r do
      local c = col[string.sub(r, x, x)]
      if c then pset(p, x + 1, y, c) end
    end
  end
  return finish(p)
end
-- Grump, the grassy guy: flat colours like the hero, one horn, two tusks and a grassy behind. pose: 0-3 walk, 4-5 paw, 6-9 charge, 10 dizzy
local GRUMP_COL: { [string]: number } = { ["a"] = 0x1B1C30, ["b"] = 0x9CC443, ["c"] = 0xD3EA7A, ["d"] = 0xF6EBC2, ["e"] = 0xD0B48A, ["f"] = 0x9A8F88, ["g"] = 0x5F9A3C, ["h"] = 0xFFFFFF, ["i"] = 0x6A6072, ["j"] = 0x403A52 }
local GRUMP: { { string } } = {
  { "............................", "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffa.....", ".abbbbbbbbbbbbbbfffffffaa...", ".abbbgbbbbbgbbbfffahffahfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiijaa..", "...aafffjjaaaaafffaaajjjaa..", "....aadddaa..addda..aajjjaa.", ".....aaaaa....aaa....aaaaa.." },
  { "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffa.....", ".abbbbbbbbbbbbbbfffffffaa...", ".abbbgbbbbbgbbbfffahffahfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...afffajjjaa..adddajjjaa...", "...adddaaaaa....aaaajjjaa...", "....aaa.aaa........aaaaa...." },
  { "............................", "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffa.....", ".abbbbbbbbbbbbbbfffffffaa...", ".abbbgbbbbbgbbbfffahffahfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "..afffaaajjjaaaaafffjjaa....", ".addda..aajjjaa.aadddaa.....", "..aaa....aaaaa...aaaaa......" },
  { "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffa.....", ".abbbbbbbbbbbbbbfffffffaa...", ".abbbgbbbbbgbbbfffahffahfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...adddajjjaa..afffajjjaa...", "....aaaajjjaa..adddaaaaa....", ".......aaaaa....aaa.aaa....." },
  { "............................", "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...adddajjjaa..adddajjjaa...", "....aaaaaaaa....aaaaaaaa...." },
  { "............................", "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaaadddjjjaa...", "...adddajjjaa....aaajjjaa...", "....aaaaaaaa.......aaaaa...." },
  { "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...aafffjjaaaaafffaaajjjaa..", "....aafffaa..afffa..aajjjaa.", "...aajjddda.addda....aajjjaa", "....aaaaaa...aaa......aaaaa." },
  { ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...afffajjjaa..afffajjjaa...", "...afffajjjaa..adddajjjaa...", "...adddaaaaa....aaaajjjaa...", "....aaa.aaa........aaaaa...." },
  { "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "..afffaaajjjaaaaafffjjaa....", ".afffa..aajjjaa.aafffaa.....", "addda....aajjjaaajjddda.....", ".aaa......aaaaa.aaaaaa......" },
  { ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffaaa...", ".abbbbbbbbbbbbbbfiiffffiia..", ".abbbgbbbbbgbbbfffhiffihfa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...afffajjjaa..afffajjjaa...", "...adddajjjaa..afffajjjaa...", "....aaaajjjaa..adddaaaaa....", ".......aaaaa....aaa.aaa....." },
  { "............................", "............................", ".......aaa.a................", ".....aabbbabaa......a.......", "....accbbbbbbbaa...ada......", "...accbbbbbbbbbba.adda......", "..accbbbbbbbbbbbbaaddea.....", "..acbbbbbbbbbbbbbfffffa.....", ".abbbbbbbbbbbbbbfffffffaa...", ".abbbgbbbbbgbbbffaffaaffaa..", ".abgggbggbgggbffffaaffaafa..", ".aggffggfgffgfffffffffffffa.", ".affffffffffffffffhffffhffa.", ".aiffffffffffffaaahaaaahaaa.", ".aifffffffffffffffffffffffa.", ".aiifffffffffffffffiiiiiia..", "..aiiiiiiiiiiiiiiiiiiiiaa...", "...afffajjjaaaaafffajjjaa...", "...adddajjjaa..adddajjjaa...", "....aaaaaaaa....aaaaaaaa...." },
}
function Art.grump(pose: number): Spr
  local rows = GRUMP[pose + 1]
  local w, h = #rows[1], #rows
  local p, wp = newPix(w, h), newPix(w, h)
  for y, r in rows do
    for x = 1, w do
      local c = GRUMP_COL[string.sub(r, x, x)]
      if c then pset(p, x - 1, y - 1, c); pset(wp, x - 1, y - 1, 0xFFFFFF) end
    end
  end
  return { w = w, h = h, img = toImage(p), white = toImage(wp), pix = p }
end
function Art.icicle(): Spr
  local p = newPix(11, 22)
  for y = 1, 20 do
    local hw = 4.2 * (1 - (y - 1) / 20) ^ 0.8
    for x = 1, 9 do
      local dx = x - 5
      if abs(dx) <= hw then pset(p, x, y, if dx < -hw * 0.3 then 0xF4FEFF elseif dx < hw * 0.35 then 0xA8E6FA else 0x4FA6DA) end
    end
  end
  return finish(p)
end
function Art.slash(rad: number, a0: number, a1: number, thick: number, stage: number): Spr
  local n = rad * 2 + 4
  local p = newPix(n, n)
  local c = n / 2
  local from, to = ({ 0, 0.1, 0.5 })[stage], ({ 0.72, 1, 1 })[stage]
  for y = 0, n - 1 do
    for x = 0, n - 1 do
      local dx, dy = x + 0.5 - c, y + 0.5 - c
      local ang = math.atan2(dx, -dy)
      if ang < a0 then ang += math.pi * 2 end
      local u = (ang - a0) / (a1 - a0)
      if u >= from and u <= to then
        local v = (u - from) / (to - from)
        local w = thick * sin(math.pi * min(1, v ^ 0.65 * 0.96 + 0.02)) * (if stage == 3 then 0.55 else 1)
        local d = rad - sqrt(dx * dx + dy * dy)
        if d >= 0 and d < w then
          local k = d / w
          local col = if k < 0.34 then 0xFFFFFF elseif k < 0.62 then 0xFFF3B0 elseif k < 0.84 then 0xFFC23D else 0xFF7A2F
          if stage < 3 or bay(x, y) > 0.3 then
            if v > 0.25 or bay(x, y) < v * 4 then pset(p, x, y, col) end
          end
        end
      end
    end
  end
  local im = toImage(p)
  return { w = n, h = n, img = im, white = im, pix = p }
end
function Art.ghost(s: Spr, col: number): Image?
  local p = newPix(s.w, s.h)
  local c = abgr(col)
  for i = 0, s.w * s.h - 1 do
    if buffer.readu32(s.pix.b, i * 4) ~= 0 then buffer.writeu32(p.b, i * 4, c) end
  end
  return toImage(p)
end
function Art.glow(r: number, col: number): Image?
  local p = newPix(r * 2, r * 2)
  local cr, cg, cb = rshift(col, 16), band(rshift(col, 8), 255), band(col, 255)
  for y = 0, r * 2 - 1 do
    for x = 0, r * 2 - 1 do
      local dx, dy = x - r + 0.5, y - r + 0.5
      local t = 1 - sqrt(dx * dx + dy * dy) / r
      if t > 0 then
        local a = floor(t * t * 6 + bay(x, y) * 0.9) / 6 * 0.62
        a = min(a, 0.3)
        buffer.writeu32(p.b, (y * r * 2 + x) * 4, lshift(floor(a * 255), 24) + floor(cb * a) * 65536 + floor(cg * a) * 256 + floor(cr * a))
      end
    end
  end
  return toImage(p)
end

---------------------------------------------------------------- 3x5 pixel font
local FONT: { [string]: string } = {
  A = "010101111101101", B = "110101110101110", C = "011100100100011", D = "110101101101110", E = "111100110100111", F = "111100110100100",
  G = "011100101101011", H = "101101111101101", I = "111010010010111", J = "001001001101010", K = "101101110101101", L = "100100100100111",
  M = "1000111011101011000110001", N = "10011101101110011001", O = "010101101101010", P = "110101110100100", Q = "010101101011001", R = "110101110101101", S = "011100010001110",
  T = "111010010010010", U = "101101101101111", V = "101101101101010", W = "1000110001101011101110001", X = "101101010101101", Y = "101101010010010", Z = "111001010100111",
  ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "110001010100111", ["3"] = "110001010001110", ["4"] = "101101111001001", ["5"] = "111100110001110",
  ["6"] = "011100111101111", ["7"] = "111001010010010", ["8"] = "111101111101111", ["9"] = "111101111001110", ["."] = "00001", [","] = "0000000010", ["!"] = "11101",
  ["?"] = "110001010000010", [":"] = "01010", ["/"] = "001001010100100", ["-"] = "000000111000000", ["+"] = "000010111010000", ["'"] = "11000", ["<"] = "001011111011001", [">"] = "100110111110100", ["%"] = "101001010100101",
}
-- chunky letters for the big titles
local BIG: { [string]: string } = {
  E = "111111110000111110110000110000111111", M = "110000111110011111111111110110111100001111000011", B = "111110110011111110110011110011111110",
  R = "111110110011110011111110110110110011", W = "110000111100001111011011111111111110011111000011", O = "011110110011110011110011110011011110",
  D = "111100110110110011110011110110111100", K = "110011110110111100111100110110110011", I = "111111001100001100001100001100111111",
  N = "110011111011111111110111110011110011", L = "110000110000110000110000110000111111",
}
function Art.big(s: string, cols: { number }, ink: number, shade: number): Pix
  local w = 2
  for i = 1, #s do w += #BIG[string.sub(s, i, i)] // 6 + 1 end
  local p = newPix(w + 1, 10)
  local x0 = 1
  for i = 1, #s do
    local f = BIG[string.sub(s, i, i)]
    local gw = #f // 6
    for k = 0, #f - 1 do
      if string.sub(f, k + 1, k + 1) == "1" then pset(p, x0 + k % gw, 1 + k // gw, cols[k // gw + 1]) end
    end
    x0 += gw + 1
  end
  local q = newPix(p.w, p.h)
  buffer.copy(q.b, 0, p.b)
  for y = 0, p.h - 1 do
    for x = 0, p.w - 1 do
      if pget(q, x, y) == 0 then
        if pget(q, x, y - 1) ~= 0 then pset(p, x, y, shade)
        elseif pget(q, x - 1, y) ~= 0 or pget(q, x + 1, y) ~= 0 or pget(q, x, y + 1) ~= 0 or pget(q, x - 1, y - 1) ~= 0 or pget(q, x + 1, y - 1) ~= 0 or pget(q, x, y - 2) ~= 0 then pset(p, x, y, ink) end
      end
    end
  end
  return p
end
function Art.textWidth(s: string): number
  local w = 0
  for i = 1, #s do
    local f = FONT[string.sub(s, i, i)]
    w += if f then #f // 5 + 1 else 3
  end
  return w
end
function Art.text(s: string, cols: { number }, outline: number?): Pix
  local w = 1
  for i = 1, #s do
    local f = FONT[string.sub(s, i, i)]
    w += if f then #f // 5 + 1 else 3
  end
  local p = newPix(w + 1, 8)
  local x = 1
  for i = 1, #s do
    local f = FONT[string.sub(s, i, i)]
    if f then
      local gw = #f // 5
      for k = 0, #f - 1 do
        if string.sub(f, k + 1, k + 1) == "1" then pset(p, x + k % gw, 1 + k // gw, cols[min(#cols, k // gw + 1)]) end
      end
      x += gw + 1
    else
      x += 3
    end
  end
  if outline then
    local q = newPix(p.w, p.h)
    buffer.copy(q.b, 0, p.b)
    for yy = 0, p.h - 1 do
      for xx = 0, p.w - 1 do
        if pget(q, xx, yy) == 0 then
          for d = 0, 8 do
            if pget(q, xx + d % 3 - 1, yy + d // 3 - 1) ~= 0 or (d < 3 and pget(q, xx + d - 1, yy - 2) ~= 0) then pset(p, xx, yy, outline); break end
          end
        end
      end
    end
  end
  return p
end

return Art
