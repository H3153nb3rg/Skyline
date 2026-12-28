// Landmarks around the city: a bridge or an ocean liner on the water, a Ferris wheel behind the front layer.

final String[] BRIDGES = { "auto", "none", "suspension", "cable_stayed", "arch", "viaduct" };
final String[] SWITCHES = { "auto", "none", "on" };

class Scene {
  final String bridge;              // "none" or one of BRIDGES
  final boolean wheel, ship;
  final float bridgeShift, bridgeStyle;     // variation, 0..1
  final boolean bridgeBright;               // accent color instead of the hero color
  final float wheelX, wheelR;
  final float shipX, shipL;                 // left edge and length
  final boolean shipFlip;                   // false = bow points right
  final int funnels;
  // Growth, 0..1. Prints always use 1.
  float bridgeGrowth = 1, wheelGrowth = 1, shipGrowth = 1;
  float wheelTurn = 0;              // rotation in radians, 0 in prints

  Scene(City c, JSONObject o, float chance) {
    Random r = c.rng("bridge", 0, 0);
    // Chance is always drawn, so that a fixed choice does not shift the variation.
    boolean wanted = r.nextFloat() < chance;
    String type = c.pick(o.getString("bridge"), BRIDGES, 2, r);
    bridge = o.getString("bridge").equals("auto") && !wanted ? "none" : type;
    Random v = c.rng("bridge-shape", 0, 0);
    bridgeShift = v.nextFloat();
    bridgeStyle = v.nextFloat();
    bridgeBright = v.nextFloat() < 0.6f;

    Random w = c.rng("wheel", 0, 0);
    wheel = isOn(o.getString("ferris_wheel"), w.nextFloat() < chance);
    // Opposite the disc, clear of the hero building.
    float side = w.nextBoolean() ? 1 : -1;
    if (c.discR > 0) side = c.discX > c.axis ? -1 : 1;
    wheelR = lerp(0.13f, 0.17f, w.nextFloat()) * c.pageW;
    wheelX = constrain(c.axis + side * lerp(0.25f, 0.33f, w.nextFloat()) * c.pageW,
      wheelR * 1.15f, c.pageW - wheelR * 1.15f);

    Random s = c.rng("ship", 0, 0);
    // By default a ship only appears without a bridge, to keep the waterfront calm.
    ship = isOn(o.getString("ship"), s.nextFloat() < chance && bridge.equals("none"));
    shipL = lerp(0.5f, 0.64f, s.nextFloat()) * c.pageW;
    shipX = lerp(0.05f, 0.95f, s.nextFloat()) * (c.pageW - shipL);
    shipFlip = s.nextBoolean();
    funnels = 2 + s.nextInt(3);
  }

  private boolean isOn(String value, boolean wanted) {
    return value.equals("on") || (value.equals("auto") && wanted);
  }
}

// ---------------------------------------------------------------- Ferris wheel

void drawWheel(PGraphics g, City c, Look look) {
  Scene s = c.scene;
  if (!s.wheel || s.wheelGrowth <= 0) return;
  Palette p = look.palette;
  float r = s.wheelR;
  float hub = r + c.pageH * 0.055f;
  color tone = look.heroColor();
  g.pushMatrix();
  // Rises out of the ground like the buildings.
  g.translate(s.wheelX, c.horizon + (hub + r * 1.1f) * (1 - s.wheelGrowth));
  // A veil of haze separates the fine lines from the buildings behind.
  g.fill(p.haze, 120);
  g.circle(0, -hub, r * 2);
  g.fill(tone);
  float leg = r * 0.075f;
  g.quad(-r * 0.55f, 0, -r * 0.55f + leg, 0, leg / 2, -hub, -leg / 2, -hub);
  g.quad(r * 0.55f, 0, r * 0.55f - leg, 0, -leg / 2, -hub, leg / 2, -hub);
  g.noFill();
  g.stroke(tone);
  g.strokeCap(SQUARE);
  g.strokeWeight(r * 0.045f);
  g.circle(0, -hub, r * 2);
  g.strokeWeight(r * 0.02f);
  g.circle(0, -hub, r * 1.72f);
  int cabins = 16;
  g.strokeWeight(r * 0.014f);
  for (int i = 0; i < cabins; i++) {
    float a = s.wheelTurn + TWO_PI * i / cabins;
    g.line(0, -hub, cos(a) * r, -hub + sin(a) * r);
  }
  g.noStroke();
  for (int i = 0; i < cabins; i++) {
    float a = s.wheelTurn + TWO_PI * i / cabins;
    g.fill(p.bars[i % p.bars.length]);
    g.circle(cos(a) * r, -hub + sin(a) * r, r * 0.17f);
  }
  g.fill(tone);
  g.circle(0, -hub, r * 0.26f);
  g.fill(p.disc);
  g.circle(0, -hub, r * 0.13f);
  g.popMatrix();
}

// ---------------------------------------------------------------- Bridges

// Heights above the water line and widths, all in mm.
class BridgeSize {
  final float w, deck, thick, foot, tower, towerW;

  BridgeSize(City c) {
    w = c.pageW;
    deck = c.pageH * 0.042f;
    thick = c.pageH * 0.009f;
    foot = (c.waterEnd - c.horizon) * 0.16f;      // piers reach down into the water
    tower = c.pageH * lerp(0.19f, 0.24f, c.scene.bridgeStyle);
    towerW = c.pageW * 0.024f;
  }
}

color bridgeColor(City c, Look look) {
  if (c.scene.bridge.equals("viaduct")) return lerpColor(look.palette.paper, look.palette.ink, 0.30f);
  return c.scene.bridgeBright ? look.palette.disc : look.heroColor();
}

// Positions of the piers standing in the water.
float[] bridgePiers(City c) {
  float w = c.pageW, shift = (c.scene.bridgeShift - 0.5f) * 0.1f;
  if (c.scene.bridge.equals("suspension")) return new float[] { w * (0.2f + shift), w * (0.8f + shift) };
  if (c.scene.bridge.equals("arch")) return new float[] { w * (0.17f + shift), w * (0.83f + shift) };
  if (c.scene.bridge.equals("cable_stayed")) {
    return c.scene.bridgeStyle < 0.5f ? new float[] { w * (0.32f + shift * 3) }
      : new float[] { w * (0.25f + shift), w * (0.75f + shift) };
  }
  int count = 6 + round(c.scene.bridgeStyle * 2);
  float[] result = new float[count + 1];
  for (int i = 0; i <= count; i++) result[i] = w * i / count;
  return result;
}

void clipBridge(PGraphics g, City c) {
  // While growing, the bridge extends from left to right.
  if (c.scene.bridgeGrowth >= 1) return;
  g.imageMode(CORNERS);
  g.clip(0, 0, c.pageW * c.scene.bridgeGrowth, c.pageH);
  g.imageMode(CORNER);
}

void drawBridgeReflection(PGraphics g, City c, Look look) {
  if (c.scene.bridge.equals("none") || c.scene.bridgeGrowth <= 0) return;
  BridgeSize b = new BridgeSize(c);
  float depth = c.waterEnd - c.horizon;
  clipBridge(g, c);
  g.fill(lerpColor(look.palette.water, bridgeColor(c, look), 0.35f));
  boolean wide = c.scene.bridge.equals("viaduct");
  for (float x : bridgePiers(c)) {
    float w = wide ? c.pageW * 0.03f : b.towerW * 1.4f;
    g.rect(x - w / 2, c.horizon, w, depth * (wide ? 0.5f : 0.8f));
  }
  g.noClip();
}

void drawBridge(PGraphics g, City c, Look look) {
  if (c.scene.bridge.equals("none") || c.scene.bridgeGrowth <= 0) return;
  BridgeSize b = new BridgeSize(c);
  color tone = bridgeColor(c, look);
  clipBridge(g, c);
  g.pushMatrix();
  g.translate(0, c.horizon);
  g.strokeCap(SQUARE);
  if (c.scene.bridge.equals("suspension")) {
    drawSuspension(g, c, look, b, tone);
  } else if (c.scene.bridge.equals("cable_stayed")) {
    drawCableStayed(g, c, look, b, tone);
  } else if (c.scene.bridge.equals("arch")) {
    drawArchBridge(g, c, look, b, tone);
  } else {
    drawViaduct(g, c, look, b, tone);
  }
  g.popMatrix();
  g.noClip();
}

void drawDeck(PGraphics g, Look look, BridgeSize b, color tone) {
  g.noStroke();
  g.fill(tone);
  box(g, 0, b.w, b.deck, b.deck + b.thick);
  g.fill(look.shade(tone));
  box(g, 0, b.w, b.deck, b.deck + b.thick * 0.4f);
}

// Upright with a lit and a shaded half.
void drawPylon(PGraphics g, Look look, float x, float w, float y0, float y1, color tone) {
  g.noStroke();
  g.fill(tone);
  box(g, x - w / 2, x + w / 2, y0, y1);
  g.fill(look.shade(tone));
  if (look.lightFromLeft) {
    box(g, x, x + w / 2, y0, y1);
  } else {
    box(g, x - w / 2, x, y0, y1);
  }
}

void drawSuspension(PGraphics g, City c, Look look, BridgeSize b, color tone) {
  float[] piers = bridgePiers(c);
  float left = piers[0], right = piers[1];
  float top = b.tower * 0.96f, low = b.deck + b.thick * 2.2f;
  g.stroke(tone);
  g.strokeWeight(b.w * 0.0014f);
  float step = b.w * 0.02f;
  for (float x = step / 2; x < b.w; x += step) {
    g.line(x, -b.deck, x, -cableHeight(x, left, right, top, low, b));
  }
  g.noFill();
  g.strokeWeight(b.w * 0.0045f);
  g.beginShape();
  for (int i = 0; i <= 240; i++) {
    float x = b.w * i / 240;
    g.vertex(x, -cableHeight(x, left, right, top, low, b));
  }
  g.endShape();
  drawDeck(g, look, b, tone);
  for (float x : piers) {
    drawPylon(g, look, x, b.towerW, -b.foot, b.tower, tone);
    drawPylon(g, look, x, b.towerW * 1.5f, b.tower, b.tower + b.thick * 0.7f, tone);
    drawPylon(g, look, x, b.towerW * 1.8f, -b.foot, b.deck * 0.35f, tone);
  }
}

float cableHeight(float x, float left, float right, float top, float low, BridgeSize b) {
  if (x < left) return sagging(x / left, b.deck + b.thick, top);
  if (x > right) return sagging((b.w - x) / (b.w - right), b.deck + b.thick, top);
  float t = 2 * (x - left) / (right - left) - 1;
  return low + (top - low) * t * t;
}

// Side span: rises from the anchorage to the tower, slightly slack.
float sagging(float t, float start, float end) {
  return start + (end - start) * (0.55f * t + 0.45f * t * t);
}

void drawCableStayed(PGraphics g, City c, Look look, BridgeSize b, color tone) {
  float[] piers = bridgePiers(c);
  float height = b.tower * 1.2f;
  float reach = piers.length == 1 ? b.w * 0.6f : b.w * 0.24f;
  g.stroke(tone);
  g.strokeWeight(b.w * 0.0018f);
  for (float x : piers) {
    int cables = piers.length == 1 ? 16 : 9;
    for (int i = 1; i <= cables; i++) {
      float d = reach * i / cables;
      float y = lerp(b.deck + (height - b.deck) * 0.45f, height * 0.97f, i / (float) cables);
      g.line(x, -y, x - d, -b.deck - b.thick / 2);
      g.line(x, -y, x + d, -b.deck - b.thick / 2);
    }
  }
  drawDeck(g, look, b, tone);
  for (float x : piers) {
    // Slender needle, tapering towards the top.
    float w = b.towerW * 0.75f;
    g.noStroke();
    g.fill(tone);
    g.quad(x - w, b.foot, x + w, b.foot, x + w * 0.3f, -height, x - w * 0.3f, -height);
    g.fill(look.shade(tone));
    float s = look.lightFromLeft ? 1 : -1;
    g.quad(x, b.foot, x + s * w, b.foot, x + s * w * 0.3f, -height, x, -height);
  }
}

void drawArchBridge(PGraphics g, City c, Look look, BridgeSize b, color tone) {
  float[] piers = bridgePiers(c);
  float left = piers[0], right = piers[1], span = right - left;
  float rise = b.tower * 0.95f;
  int bays = 18;
  g.stroke(tone);
  g.strokeWeight(b.w * 0.0024f);
  for (int i = 0; i < bays; i++) {
    float t0 = i / (float) bays, t1 = (i + 1) / (float) bays;
    float x0 = left + span * t0, x1 = left + span * t1;
    // Hangers down to the deck and lattice between the two ribs.
    if (i > 0 && archRib(t0, rise * 0.8f, 0) > b.deck) g.line(x0, -b.deck, x0, -archRib(t0, rise * 0.8f, 0));
    g.line(x0, -archRib(t0, rise * 0.8f, 0), x1, -archRib(t1, rise, b.deck));
    g.line(x0, -archRib(t0, rise, b.deck), x0, -archRib(t0, rise * 0.8f, 0));
  }
  g.noFill();
  g.strokeWeight(b.w * 0.0062f);
  drawRib(g, left, span, rise, b.deck);
  drawRib(g, left, span, rise * 0.8f, 0);
  drawDeck(g, look, b, tone);
  color stone = lerpColor(look.palette.paper, look.palette.ink, 0.30f);
  for (float x : piers) {
    drawPylon(g, look, x, b.towerW * 1.7f, -b.foot, b.deck * 2.5f, stone);
    drawPylon(g, look, x, b.towerW * 2.1f, b.deck * 2.5f, b.deck * 2.5f + b.thick * 0.6f, stone);
  }
}

// Height of an arch rib at position t, 0..1. "base" lifts the ends.
float archRib(float t, float rise, float base) {
  float k = 2 * t - 1;
  return base + (rise - base) * (1 - k * k);
}

void drawRib(PGraphics g, float left, float span, float rise, float base) {
  g.beginShape();
  for (int i = 0; i <= 120; i++) {
    float t = i / 120.0f;
    g.vertex(left + span * t, -archRib(t, rise, base));
  }
  g.endShape();
}

void drawViaduct(PGraphics g, City c, Look look, BridgeSize b, color tone) {
  float[] piers = bridgePiers(c);
  float bay = piers[1] - piers[0];
  float pier = b.w * 0.022f;
  float r = (bay - pier) / 2;
  float spring = b.deck * 0.35f;
  float top = spring + r + b.thick * 1.6f;
  g.noStroke();
  g.fill(tone);
  // One outline: along the top, then back along the arches, so that the openings stay clear.
  g.beginShape();
  g.vertex(-1, -top);
  g.vertex(b.w + 1, -top);
  g.vertex(b.w + 1, b.foot);
  for (int i = piers.length - 2; i >= 0; i--) {
    float mid = (piers[i] + piers[i + 1]) / 2;
    g.vertex(mid + r, b.foot);
    for (int k = 0; k <= 60; k++) {
      float a = PI * k / 60;
      g.vertex(mid + r * cos(a), -spring - r * sin(a));
    }
    g.vertex(mid - r, b.foot);
  }
  g.vertex(-1, b.foot);
  g.endShape(CLOSE);
  // Shaded inner side of every pier, and the parapet.
  g.fill(look.shade(tone));
  for (float x : piers) {
    if (look.lightFromLeft) {
      box(g, x, x + pier / 2, -b.foot, spring);
    } else {
      box(g, x - pier / 2, x, -b.foot, spring);
    }
  }
  box(g, 0, b.w, top - b.thick * 0.55f, top - b.thick * 0.3f);
}

// ---------------------------------------------------------------- Ocean liner

// Horizontal position while the ship sails in from the edge behind its stern.
float shipLeft(City c) {
  Scene s = c.scene;
  float away = s.shipFlip ? c.pageW - s.shipX : -(s.shipX + s.shipL);
  return s.shipX + away * 1.05f * (1 - s.shipGrowth);
}

float shipWaterline(City c) {
  return c.horizon + (c.waterEnd - c.horizon) * 0.46f;
}

void drawShipReflection(PGraphics g, City c, Look look) {
  if (!c.scene.ship || c.scene.shipGrowth <= 0) return;
  float l = c.scene.shipL, x = shipLeft(c), y = shipWaterline(c);
  float d = min(l * 0.07f, (c.waterEnd - y) * 0.7f);
  g.fill(lerpColor(look.palette.water, look.palette.ink, 0.3f));
  g.quad(x + l * 0.03f, y, x + l * 0.97f, y, x + l * 0.92f, y + d, x + l * 0.08f, y + d);
}

void drawShip(PGraphics g, City c, Look look) {
  Scene s = c.scene;
  if (!s.ship || s.shipGrowth <= 0) return;
  Palette p = look.palette;
  boolean night = look.isNight();
  // At night a pure ink hull would vanish in the dark water.
  color hull = night ? lerpColor(p.ink, p.mass, 0.55f) : p.ink;
  color white = p.paper;
  color grey = lerpColor(p.paper, p.ink, 0.22f);
  float l = s.shipL;
  g.pushMatrix();
  g.translate(shipLeft(c), shipWaterline(c));
  if (s.shipFlip) {
    g.translate(l, 0);
    g.scale(-1, 1);
  }
  // Local units: 1 = length of the ship.
  g.scale(l);
  g.noStroke();
  // Masts and rigging
  g.fill(hull);
  box(g, 0.128f, 0.133f, 0.07f, 0.235f);
  box(g, 0.858f, 0.863f, 0.07f, 0.235f);
  // Funnels, raked aft
  float first = 0.27f, last = 0.62f, w = 0.052f;
  for (int i = 0; i < s.funnels; i++) {
    float x = lerp(first, last, i / (float) (s.funnels - 1));
    drawFunnel(g, x, w, 0.14f, 0.232f, p.disc);
    drawFunnel(g, x, w, 0.21f, 0.232f, hull);
  }
  // Superstructure in three decks
  g.fill(white);
  box(g, 0.15f, 0.80f, 0.068f, 0.102f);
  box(g, 0.19f, 0.75f, 0.100f, 0.128f);
  box(g, 0.23f, 0.70f, 0.126f, 0.146f);
  g.fill(grey);
  box(g, 0.15f, 0.80f, 0.097f, 0.102f);
  box(g, 0.19f, 0.75f, 0.123f, 0.128f);
  g.fill(lerpColor(p.ink, p.mass, 0.25f));
  for (int i = 0; i < 26; i++) box(g, 0.170f + i * 0.0235f, 0.183f + i * 0.0235f, 0.080f, 0.091f);
  for (int i = 0; i < 22; i++) box(g, 0.212f + i * 0.0235f, 0.225f + i * 0.0235f, 0.107f, 0.117f);
  box(g, 0.655f, 0.692f, 0.133f, 0.140f);
  // Hull with a raised bow, a light sheer line and the red boot topping
  g.fill(hull);
  hullShape(g, 0);
  g.fill(white);
  g.beginShape();
  g.vertex(0.004f, -0.066f);
  g.vertex(0.70f, -0.062f);
  g.vertex(0.982f, -0.079f);
  g.vertex(0.986f, -0.084f);
  g.vertex(0.70f, -0.067f);
  g.vertex(0.002f, -0.071f);
  g.endShape(CLOSE);
  g.fill(p.disc);
  g.quad(0.027f, 0, 0.950f, 0, 0.955f, -0.011f, 0.020f, -0.011f);
  g.fill(white);
  for (int i = 0; i < 34; i++) g.circle(0.075f + i * 0.0245f, -0.042f, 0.0075f);
  g.popMatrix();
}

void hullShape(PGraphics g, float y) {
  g.beginShape();
  g.vertex(0.027f, y);
  g.vertex(0.950f, y);
  g.vertex(1.0f, y - 0.094f);
  g.vertex(0.86f, y - 0.080f);
  g.vertex(0.70f, y - 0.072f);
  g.vertex(0.0f, y - 0.076f);
  g.endShape(CLOSE);
}

void drawFunnel(PGraphics g, float x, float w, float y0, float y1, color tone) {
  // Slant relative to a common foot, so that stacked parts line up.
  float a = (y0 - 0.14f) * 0.22f, b = (y1 - 0.14f) * 0.22f;
  g.fill(tone);
  g.quad(x - a, -y0, x + w - a, -y0, x + w - b, -y1, x - b, -y1);
}
