-- Dockbar icon in the manner of the Gorilla set: drawn from geometry only.
-- Params: outdir. Writes dockbar.png and dockbar-selected.png.
local outdir = app.params.outdir
local pc = app.pixelColor
local N, K = 64, 8
local sqrt, abs, max, min, floor = math.sqrt, math.abs, math.max, math.min, math.floor
local LINE = 1.7                              -- outer contour, px
local BLACK, WHITE = {0, 0, 0}, {255, 255, 255}

local function box(u, v, u0, v0, u1, v1, r)   -- signed distance, rounded box
  local qx = abs(u - (u0 + u1) / 2) - (u1 - u0) / 2 + r
  local qy = abs(v - (v0 + v1) / 2) - (v1 - v0) / 2 + r
  local ax, ay = max(qx, 0), max(qy, 0)
  return sqrt(ax*ax + ay*ay) + min(max(qx, qy), 0) - r
end
local function seg(x, y, x0, y0, x1, y1, r)   -- signed distance, thick line
  local dx, dy = x1 - x0, y1 - y0
  local t = max(0, min(1, ((x-x0)*dx + (y-y0)*dy) / (dx*dx + dy*dy)))
  return sqrt((x-x0-dx*t)^2 + (y-y0-dy*t)^2) - r
end
local function near(f, x, y)                   -- f as a distance in pixels
  local d, e = f(x, y), 0.05
  if d <= 0 or d > 8 then return d end
  local gx, gy = (f(x+e, y) - f(x-e, y)) / (2*e), (f(x, y+e) - f(x, y-e)) / (2*e)
  return d / max(0.3, sqrt(gx*gx + gy*gy))
end
local function mix(a, b, t)
  t = max(0, min(1, t))
  return { a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t, a[3]+(b[3]-a[3])*t }
end

local NAME = "dockbar"

-- A box seen from above: a runs along the bar (right, up), b towards the
-- viewer (right, down), h upwards.
local X0, Y0 = 2.6, 45.5
local AX, AY, BX, BY = 0.94, -0.27, 0.62, 0.50
local DET = AX * BY - AY * BX
local function toTop(x, y, h)
  local dx, dy = x - X0, y + h - Y0
  return (dx * BY - dy * BX) / DET, (dy * AX - dx * AY) / DET
end
local function toWall(x, y, b)                -- upright plane at depth b
  local a = (x - X0 - b * BX) / AX
  return a, Y0 + a * AY + b * BY - y
end

local LEN, DEPTH, HIGH = 51, 17, 7
local function top(x, y, h)
  local a, b = toTop(x, y, h)
  return box(a, b, 0, 0, LEN, DEPTH, 3.5), a, b
end
local function slab(x, y)
  local d = 99
  for h = 0, HIGH do d = min(d, (top(x, y, h))) end
  return d
end

local function terminal(a, h)
  if min(seg(a, h, -3.6, 3, -0.8, 0.4, 0.8), seg(a, h, -0.8, 0.4, -3.6, -2.2, 0.8),
         seg(a, h, 0.6, -3, 3.8, -3, 0.8)) <= 0 then return WHITE end
end
local function compass(a, h)
  local d = sqrt(a*a + h*h)
  if d <= 1.1 then return {20, 60, 140} end
  local p, q = (a + h) * 0.7071, (a - h) * 0.7071         -- needle, 45 degrees
  if abs(p) / 5.6 + abs(q) / 2.1 <= 1 then
    return p > 0 and {255, 255, 255} or {176, 208, 246}
  end
  if d <= 7 and d > 5.9 then return {226, 240, 255} end
end
local function folder(a, h)
  if box(a, h, -4.6, -4, 4.6, 1.3, 0.7) <= 0 then return WHITE end
  if min(box(a, h, -4.6, -1, 4.6, 3, 0.5), box(a, h, -4.6, 0, -0.6, 4.6, 0.5)) <= 0
    then return {255, 222, 150} end
end
-- Tiles, the front one first: centre along the bar, size, colours, glyph.
local TILES = {
  { a = 25.6, s = 19, k = 1.12, hi = {112, 184, 255}, lo = {24, 88, 200}, edge = {14, 52, 128}, glyph = compass },
  { a = 8.4,  s = 14.4, k = 1.12, hi = {104, 112, 128}, lo = {30, 34, 44},  edge = {20, 22, 30},  glyph = terminal },
  { a = 42.8, s = 14.4, k = 1.12, hi = {255, 196, 84},  lo = {224, 122, 14}, edge = {146, 74, 6}, glyph = folder },
}
local FRONT, THICK = 10.5, 4                    -- depth of the tiles' faces

local function tileColour(x, y)
  local line = 99
  for _, t in ipairs(TILES) do
    if line <= 1 then return BLACK end                    -- parts the tiles
    local a, h = toWall(x, y, FRONT)
    a, h = a - t.a, h - HIGH - t.s / 2
    local r = t.s / 2
    local f = box(a, h, -r, -r, r, r, 3)
    if f <= 0 then
      local g = t.glyph(a / t.k, h / t.k)
      if g then return g end
      if f > -1 and (h > r - 3 or a < -r + 1) then return mix(t.hi, WHITE, 0.6) end
      return mix(t.hi, t.lo, (r - h) / t.s)
    end
    local e = f
    for b = 1, THICK do
      local p, q = toWall(x, y, FRONT - b)
      e = min(e, box(p - t.a, q - HIGH - r, -r, -r, r, r, 3))
    end
    if e <= 0 then return f <= 0.6 and BLACK or t.edge end
    line = min(line, e)
  end
  return nil, line
end

local function colour(x, y)
  local c, line = tileColour(x, y)
  if c then return c end
  if line <= 1.2 then return BLACK end
  local d, a, b = top(x, y, HIGH)
  if d <= 0 then
    if d > -1 then return WHITE end                       -- lit rim
    for _, t in ipairs(TILES) do                          -- contact shadow
      if box(a, b, t.a - t.s/2 + 1, FRONT, t.a + t.s/2 + 1.5, FRONT + 2.4, 1) <= 0 then
        return {140, 146, 158}
      end
    end
    return mix({250, 250, 251}, {190, 195, 204}, a / LEN * 0.6 + b / DEPTH * 0.4)
  end
  local s = slab(x, y)
  if s <= 0 then
    if d <= 0.6 then return {84, 90, 102} end
    local wa, wh = toWall(x, y, DEPTH)
    if box(wa, wh, 5, 1.7, 9, 3.7, 0.9) <= 0 then return {130, 230, 60} end
    return mix({176, 181, 191}, {96, 102, 114}, (x - 8) / 46)
  end
  if min(near(slab, x, y), line) <= LINE then return BLACK end
end

-- Render with K x K samples per pixel, premultiplied.
local art = {}
for y = 0, N - 1 do for x = 0, N - 1 do
  local r, g, b, a = 0, 0, 0, 0
  for j = 0, K - 1 do for i = 0, K - 1 do
    local c = colour(x + (i + 0.5) / K, y + (j + 0.5) / K)
    if c then r = r + c[1]; g = g + c[2]; b = b + c[3]; a = a + 1 end
  end end
  local q = K * K
  art[y*N+x] = { r/q, g/q, b/q, a/q }
end end

-- Soft shadow to the lower right; the selected state is the same at 70 %.
local out, sel = Image(N, N, ColorMode.RGB), Image(N, N, ColorMode.RGB)
local function al(x, y) return (x >= 0 and y >= 0 and x < N and y < N) and art[y*N+x][4] or 0 end
for y = 0, N - 1 do for x = 0, N - 1 do
  local s, k = 0, {1, 2, 1}
  for j = -1, 1 do for i = -1, 1 do s = s + al(x-1+i, y-1+j) * k[i+2] * k[j+2] / 16 end end
  local c = art[y*N+x]
  local a = c[4] + 0.3 * s * (1 - c[4])
  if a > 0.01 then
    local function ch(v, f) return min(255, floor(v / a * f + 0.5)) end
    local A = floor(a * 255 + 0.5)
    out:drawPixel(x, y, pc.rgba(ch(c[1],1), ch(c[2],1), ch(c[3],1), A))
    sel:drawPixel(x, y, pc.rgba(ch(c[1],.7), ch(c[2],.7), ch(c[3],.7), A))
  end
end end
out:saveAs(outdir .. "/" .. NAME .. ".png")
sel:saveAs(outdir .. "/" .. NAME .. "-selected.png")
