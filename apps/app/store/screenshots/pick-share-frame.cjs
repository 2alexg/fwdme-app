// Picks the share screen ("Saved to Fwd:Me") out of a burst of screenshots that
// capture.sh takes right after sharing a link. That screen closes itself after
// 4 seconds, too fast for Maestro on an emulator that draws in software.
//   node pick-share-frame.cjs <burst dir> <output png>
// The share screen is the one with the full-width green Done button at y=942 and the
// plain background below the card (1080 x 2400 screen, same layout in Hebrew).
const Jimp = require('jimp-compact');
const fs = require('node:fs');
const path = require('node:path');

const [dir, out] = process.argv.slice(2);
const near = (c, [r, g, b]) => Math.abs(c.r - r) + Math.abs(c.g - g) + Math.abs(c.b - b) < 40;
const DONE = [12, 124, 92];
const BACKGROUND = [243, 247, 244];

(async () => {
  let picked = null;
  for (const file of fs.readdirSync(dir).filter((f) => f.endsWith('.png')).sort()) {
    let image;
    try {
      image = await Jimp.read(path.join(dir, file));
    } catch {
      continue; // a shot cut short
    }
    if (image.bitmap.width !== 1080 || image.bitmap.height !== 2400) continue;
    const px = (x, y) => Jimp.intToRGBA(image.getPixelColor(x, y));
    const shareScreen = [150, 540, 930].every((x) => near(px(x, 942), DONE)) && near(px(540, 1800), BACKGROUND);
    // The last match: fully drawn, after any fade-in.
    if (shareScreen) picked = file;
  }
  if (!picked) {
    console.error('no share screen in the burst');
    process.exit(1);
  }
  fs.copyFileSync(path.join(dir, picked), out);
})();
