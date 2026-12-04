# World preview renders

Approximate pictures of the village, made **without Roblox**: `dump_world.luau` builds the world with
the real `WorldService`/`CustomerService` code on the test mock and prints every visible part
(size, position, rotation, colour, material, SurfaceGui text) as JSON; `render.js` draws those parts
with three.js; `shoot.js` takes screenshots in headless Chromium.

Shows layout, proportions, colours and which way signs face. Does **not** show Roblox lighting,
materials/textures, fonts, BillboardGui bubbles, UI, animation or anything client-side.

```sh
tools/luau-runner/target/release/luau-runner tools/preview/dump_world.luau > /tmp/world.json
mkdir -p /tmp/r && cd /tmp/r && npm init -y && npm i three@0.160.0 playwright
cp <repo>/tools/preview/render.js <repo>/tools/preview/shoot.js .
node shoot.js /tmp/world.json views.json out/ 2   # views.json: [{"name","pos":[x,y,z],"target":[x,y,z],"fov"}]
```
