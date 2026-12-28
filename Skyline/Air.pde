// Extras in the sky: an airplane with contrails, an airship or a balloon, and clouds.
// All of them are drawn behind the city.

import java.awt.Shape;
import java.awt.geom.Path2D;

final String[] SKIES = { "auto", "none", "airplane", "airship", "balloon" };

class Cloud {
  float x, y, w;            // left edge, flat base, width in mm
  float[] bumps;            // variation of the three domes, each 0..1
}

class Air {
  final String object;      // "none" or one of SKIES
  final float x, y, size;   // center in mm, size 0..1
  final boolean toRight;    // flight direction
  final float pick;         // chooses the accent color, 0..1
  final ArrayList<Cloud> clouds = new ArrayList<Cloud>();
  // Growth, 0..1. Prints always use 1.
  float growth = 1, cloudGrowth = 1;

  Air(City c, JSONObject o, float chance) {
    Random r = c.rng("sky", 0, 0);
    // Chance is always drawn, so that a fixed choice does not shift the variation.
    boolean wanted = r.nextFloat() < chance;
    String type = SKIES[2 + r.nextInt(SKIES.length - 2)];
    String value = o.getString("sky");
    object = !value.equals("auto") ? value : wanted ? type : "none";
    // Opposite the disc and clear of the hero building.
    float side = r.nextBoolean() ? 1 : -1;
    if (c.discR > 0) side = c.discX > c.axis ? -1 : 1;
    x = constrain(c.axis + side * lerp(0.25f, 0.31f, r.nextFloat()) * c.pageW, c.pageW * 0.19f, c.pageW * 0.81f);
    y = lerp(0.13f, 0.27f, r.nextFloat()) * c.pageH;
    size = r.nextFloat();
    toRight = r.nextBoolean();
    pick = r.nextFloat();

    Random q = c.rng("clouds", 0, 0);
    boolean cloudy = q.nextFloat() < chance;
    if (o.getString("clouds").equals("on") || (o.getString("clouds").equals("auto") && cloudy)) {
      int count = 3 + q.nextInt(3);
      int first = q.nextInt(2);
      for (int i = 0; i < count; i++) {
        Cloud k = new Cloud();
        k.w = lerp(0.18f, 0.34f, q.nextFloat()) * c.pageW;
        // Alternating sides and staggered heights keep the clouds apart.
        float slot = (i + first) % 2 == 0 ? 0.20f : 0.80f;
        k.x = (slot + lerp(-0.14f, 0.14f, q.nextFloat())) * c.pageW - k.w / 2;
        k.y = (0.10f + 0.36f * (i + 0.5f * q.nextFloat()) / count) * c.pageH;
        k.bumps = new float[] { q.nextFloat(), q.nextFloat(), q.nextFloat() };
        clouds.add(k);
      }
    }
  }
}

void drawAir(PGraphics g, City c, Look look) {
  Air a = c.air;
  if (a.cloudGrowth > 0) {
    for (Cloud k : a.clouds) drawCloud(g, c, look, k);
  }
  if (a.growth <= 0) return;
  if (a.object.equals("airplane")) {
    drawAirplane(g, c, look);
  } else if (a.object.equals("airship")) {
    drawAirship(g, c, look);
  } else if (a.object.equals("balloon")) {
    drawBalloon(g, c, look);
  }
}

void fillShape(PGraphics g, Paint paint, Shape shape) {
  Graphics2D g2 = (Graphics2D) g.getNative();
  Paint before = g2.getPaint();
  g2.setPaint(paint);
  g2.fill(shape);
  g2.setPaint(before);
}

// Flat base with three domes, plus a detached bar below it.
void drawCloud(PGraphics g, City c, Look look, Cloud k) {
  Palette p = look.palette;
  // Drifts in from the nearer edge.
  float away = k.x + k.w / 2 < c.pageW / 2 ? -(k.x + k.w) : c.pageW - k.x;
  float x = k.x + away * (1 - c.air.cloudGrowth);
  float w = k.w, h = w * 0.11f;
  g.noStroke();
  g.fill(lerpColor(p.sky, p.mass, look.isNight() ? 0.42f : 0.26f));
  g.rect(x, k.y - h, w, h, h / 2);
  float[] at = { 0.30f, 0.53f, 0.72f };
  float[] base = { 0.24f, 0.36f, 0.22f };
  for (int i = 0; i < 3; i++) {
    float d = w * base[i] * lerp(0.85f, 1.15f, k.bumps[i]);
    dome(g, x + w * at[i], -(k.y - h * 0.6f), d);
  }
  float barW = w * lerp(0.4f, 0.6f, k.bumps[0]);
  g.rect(x + w * lerp(0.1f, 0.5f, k.bumps[1]), k.y + h * 0.45f, barW, h * 0.4f, h * 0.2f);
}

void drawAirplane(PGraphics g, City c, Look look) {
  Air a = c.air;
  Palette p = look.palette;
  float l = c.pageW * lerp(0.15f, 0.19f, a.size);
  float climb = radians(lerp(9, 16, a.pick));
  // Comes in along its own contrail.
  float travel = c.pageW * 1.4f;
  float back = travel * (1 - a.growth);
  g.pushMatrix();
  g.translate(a.x, a.y);
  if (!a.toRight) g.scale(-1, 1);
  g.rotate(-climb);
  g.translate(-back, 0);
  // Two contrails that widen and fade behind the engines.
  color trail = look.isNight() ? p.paper : lerpColor(p.sky, p.mass, 0.62f);
  Color dense = new Color(trail >> 16 & 255, trail >> 8 & 255, trail & 255, look.isNight() ? 150 : 200);
  Color clear = new Color(trail >> 16 & 255, trail >> 8 & 255, trail & 255, 0);
  float start = -l * 0.42f, end = -c.pageW * 0.95f;
  for (int i = 0; i < 2; i++) {
    float y = l * (i == 0 ? -0.012f : 0.052f), spread = l * 0.05f;
    Path2D.Float path = new Path2D.Float();
    path.moveTo(start, y - l * 0.008f);
    path.lineTo(start, y + l * 0.008f);
    path.lineTo(end, y + (i == 0 ? 0 : spread) + l * 0.02f);
    path.lineTo(end, y - (i == 0 ? spread : 0) - l * 0.02f);
    path.closePath();
    fillShape(g, new GradientPaint(start, 0, dense, end, 0, clear), path);
  }
  color body = look.heroColor();
  color accent = look.contrastAccent(a.pick);
  // Local units: 1 = length of the airplane, nose at +0.5.
  g.scale(l);
  g.noStroke();
  g.fill(look.shade(accent));
  g.quad(-0.40f, 0.0f, -0.32f, 0.0f, -0.46f, 0.055f, -0.50f, 0.055f);
  g.fill(accent);
  g.quad(-0.47f, -0.02f, -0.31f, -0.02f, -0.44f, -0.19f, -0.51f, -0.19f);
  g.fill(body);
  g.beginShape();
  g.vertex(-0.50f, -0.030f);
  g.vertex(0.36f, -0.045f);
  g.bezierVertex(0.44f, -0.045f, 0.50f, -0.015f, 0.50f, 0.008f);
  g.bezierVertex(0.50f, 0.032f, 0.44f, 0.045f, 0.36f, 0.045f);
  g.vertex(-0.28f, 0.045f);
  g.endShape(CLOSE);
  color line = look.detail(body);
  g.fill(line);
  for (int i = 0; i < 17; i++) g.circle(-0.27f + i * 0.036f, -0.012f, 0.015f);
  g.quad(0.40f, -0.030f, 0.432f, -0.027f, 0.452f, -0.008f, 0.405f, -0.008f);
  // Wing seen from the side, with an engine below
  g.fill(look.shade(accent));
  g.rect(-0.03f, 0.060f, 0.13f, 0.036f, 0.018f);
  g.fill(accent);
  g.quad(0.13f, 0.016f, -0.05f, 0.016f, -0.24f, 0.115f, -0.16f, 0.115f);
  g.popMatrix();
}

void drawAirship(PGraphics g, City c, Look look) {
  Air a = c.air;
  Palette p = look.palette;
  float l = c.pageW * lerp(0.27f, 0.34f, a.size);
  float away = a.toRight ? -(a.x + l) : c.pageW - a.x + l;
  g.pushMatrix();
  g.translate(a.x + away * (1 - a.growth), a.y);
  if (!a.toRight) g.scale(-1, 1);
  g.scale(l);
  g.noStroke();
  color hull = look.contrastAccent(a.pick);
  color dark = look.heroColor();
  // Tail fins
  g.fill(dark);
  g.quad(-0.34f, -0.04f, -0.46f, -0.04f, -0.52f, -0.135f, -0.44f, -0.135f);
  g.quad(-0.34f, 0.04f, -0.46f, 0.04f, -0.52f, 0.135f, -0.44f, 0.135f);
  // Gondola
  g.rect(0.03f, 0.10f, 0.17f, 0.052f, 0.004f, 0.004f, 0.024f, 0.012f);
  g.fill(look.detail(dark));
  for (int i = 0; i < 5; i++) g.rect(0.045f + i * 0.027f, 0.118f, 0.016f, 0.014f);
  // Envelope in horizontal bands: lit top, a light stripe, shaded belly
  airshipBand(g, -1, 1, hull);
  airshipBand(g, 0.30f, 1, look.shade(hull));
  airshipBand(g, -0.02f, 0.14f, p.paper);
  g.fill(dark);
  g.quad(-0.36f, -0.008f, -0.36f, 0.008f, -0.54f, 0.012f, -0.54f, -0.012f);
  g.popMatrix();
}

// Part of the envelope between two heights, -1 = top and 1 = bottom.
void airshipBand(PGraphics g, float start, float end, color tone) {
  g.fill(tone);
  g.beginShape();
  for (int side = 1; side >= -1; side -= 2) {
    for (int i = 0; i <= 60; i++) {
      float v = side == 1 ? lerp(start, end, i / 60.0f) : lerp(end, start, i / 60.0f);
      float w = sqrt(max(0, 1 - v * v));
      // Blunt nose in front, slender tail behind.
      g.vertex(side == 1 ? 0.06f + 0.44f * w : 0.06f - 0.56f * w, v * 0.125f);
    }
  }
  g.endShape(CLOSE);
}

void drawBalloon(PGraphics g, City c, Look look) {
  Air a = c.air;
  Palette p = look.palette;
  float r = c.pageW * lerp(0.075f, 0.10f, a.size);
  color dark = look.heroColor();
  g.pushMatrix();
  // Rises from behind the city.
  g.translate(a.x, a.y + (c.horizon - a.y + r * 2) * (1 - a.growth));
  g.scale(r);
  g.stroke(dark);
  g.strokeWeight(0.02f);
  g.line(-0.26f, 1.30f, -0.15f, 1.68f);
  g.line(0.26f, 1.30f, 0.15f, 1.68f);
  g.line(0, 1.30f, 0, 1.68f);
  g.noStroke();
  // Gores: vertical stripes that curve with the envelope
  color accent = look.contrastAccent(a.pick);
  int gores = 7;
  balloonGore(g, -1, 1, accent);
  for (int i = 1; i < gores; i += 2) {
    balloonGore(g, -cos(PI * i / gores), -cos(PI * (i + 1) / gores), p.paper);
  }
  // Shaded side, drawn as translucent gores so that the stripes stay visible
  float edge = look.lightFromLeft ? 1 : -1;
  balloonGore(g, 0.35f * edge, edge, color(red(p.ink), green(p.ink), blue(p.ink), 62));
  g.fill(dark);
  g.rect(-0.30f, 1.27f, 0.60f, 0.07f);
  g.fill(look.isNight() ? p.disc : lerpColor(p.ink, p.disc, 0.45f));
  g.rect(-0.18f, 1.66f, 0.36f, 0.27f, 0.02f, 0.02f, 0.07f, 0.07f);
  g.fill(dark);
  g.rect(-0.21f, 1.64f, 0.42f, 0.06f);
  g.popMatrix();
}

void balloonGore(PGraphics g, float start, float end, color tone) {
  g.fill(tone);
  g.beginShape();
  for (int i = 0; i <= 80; i++) {
    float y = lerp(-1, 1.28f, i / 80.0f);
    g.vertex(start * balloonWidth(y), y);
  }
  for (int i = 80; i >= 0; i--) {
    float y = lerp(-1, 1.28f, i / 80.0f);
    g.vertex(end * balloonWidth(y), y);
  }
  g.endShape(CLOSE);
}

// Half width of the envelope: a sphere that runs straight down to the mouth.
float balloonWidth(float y) {
  float seam = 0.5f;
  if (y < seam) return sqrt(max(0, 1 - y * y));
  return sqrt(1 - seam * seam) + (0.27f - sqrt(1 - seam * seam)) * (y - seam) / (1.28f - seam);
}
