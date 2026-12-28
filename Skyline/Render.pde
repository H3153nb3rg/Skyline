// Draws a city model at a given resolution, from back to front.

import java.awt.Color;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.Paint;
import java.awt.RadialGradientPaint;
import java.awt.geom.Rectangle2D;

PGraphics renderCity(City c, JSONObject cfg, float pxPerMm) {
  Look look = new Look(c, cfg);
  PGraphics g = createGraphics(round(c.pageW * pxPerMm), round(c.pageH * pxPerMm), JAVA2D);
  g.beginDraw();
  g.noStroke();
  g.scale(pxPerMm);
  drawSky(g, c, look, cfg.getJSONObject("look").getFloat("vignette"));
  drawAir(g, c, look);
  int last = c.layers.size() - 1;
  for (int i = 0; i <= last; i++) {
    // The hero building stands directly behind the front layer.
    if (i == last && c.hero != null) {
      drawLit(g, c.hero, c.horizon, look, look.heroColor(), pxPerMm);
    }
    if (i == last) drawWheel(g, c, look);
    color[] colors = look.layerColors(c, i);
    ArrayList<Building> buildings = c.layers.get(i).buildings;
    for (int n = 0; n < colors.length; n++) {
      drawLit(g, buildings.get(n), c.horizon, look, colors[n], pxPerMm);
    }
    if (i < last) drawHaze(g, c, look, c.layers.get(i).depth);
  }
  drawWater(g, c, look, pxPerMm);
  drawBridge(g, c, look);
  drawShip(g, c, look);
  if (cfg.getJSONObject("label").getBoolean("show")) {
    drawLabel(g, c, look, cfg.getJSONObject("label"));
  }
  g.endDraw();
  applyTexture(g, c, cfg.getJSONObject("texture"), pxPerMm);
  return g;
}

void fillGradient(PGraphics g, Paint paint, float x, float y, float w, float h) {
  Graphics2D g2 = (Graphics2D) g.getNative();
  Paint before = g2.getPaint();
  g2.setPaint(paint);
  g2.fill(new Rectangle2D.Float(x, y, w, h));
  g2.setPaint(before);
}

void drawSky(PGraphics g, City c, Look look, float vignette) {
  Palette p = look.palette;
  color edge = lerpColor(p.sky, p.edge, vignette);
  float r = dist(0, 0, c.pageW / 2, c.pageH * 0.55f);
  fillGradient(g, new RadialGradientPaint(c.pageW / 2, c.pageH * 0.5f, r, new float[] { 0.25f, 1 },
    new Color[] { new Color(p.sky), new Color(edge) }), 0, 0, c.pageW, c.pageH);
  if (c.discR > 0) {
    g.fill(p.disc);
    g.circle(c.discX, c.discY, c.discR * 2 * c.discGrowth);
  }
}

// Haze is densest at the ground and separates one layer from the next.
void drawHaze(PGraphics g, City c, Look look, float depth) {
  float h = c.pageH * 0.3f;
  color haze = look.palette.haze;
  int alpha = round(200 * look.haze * (1 - depth * 0.7f));
  Color clear = new Color(haze >> 16 & 255, haze >> 8 & 255, haze & 255, 0);
  Color dense = new Color(haze >> 16 & 255, haze >> 8 & 255, haze & 255, alpha);
  fillGradient(g, new GradientPaint(0, c.horizon - h, clear, 0, c.horizon, dense), 0, c.horizon - h, c.pageW, h);
}

// Overlap of stacked parts in mm, otherwise a hairline stays visible at the seam.
final float LAP = 0.2f;

void drawWater(PGraphics g, City c, Look look, float pxPerMm) {
  Palette p = look.palette;
  float depth = c.waterEnd - c.horizon;
  g.fill(p.water);
  g.rect(0, c.horizon, c.pageW, c.pageH - c.horizon);
  if (c.hero != null) drawReflection(g, c, look, depth);
  drawBridgeReflection(g, c, look);
  drawShipReflection(g, c, look);
  Random r = c.rng("water", 0, 0);
  for (int i = 0; i < 4; i++) {
    float w = lerp(0.35f, 0.8f, r.nextFloat()) * c.pageW * c.barGrowth[i];
    boolean fromLeft = r.nextBoolean();
    g.fill(p.bars[i]);
    // Every bar starts or ends at the edge of the image.
    g.rect(fromLeft ? 0 : c.pageW - w, c.horizon + depth * (0.18f + i * 0.2f), w, depth * 0.09f);
  }
  g.fill(p.ink);
  g.rect(0, c.horizon, c.pageW, c.pageH * 0.004f);
}

// Mirrors the hero building, compressed, into the water. The bars are drawn over it later.
void drawReflection(PGraphics g, City c, Look look, float depth) {
  color tone = lerpColor(look.palette.water, look.heroColor(), 0.3f);
  if (c.hero.growth < 1) {
    // Mirrored, the part that is still hidden would cover the city.
    g.imageMode(CORNERS);
    g.clip(0, c.horizon, c.pageW, c.pageH);
    g.imageMode(CORNER);
  }
  g.pushMatrix();
  g.translate(0, c.horizon);
  g.scale(1, -depth * 0.92f / c.hero.h);
  drawBuilding(g, c.hero, 0, tone, tone);
  g.popMatrix();
  g.noClip();
}

// Draws a building with a lit and a shaded side. One light direction applies to the whole image.
void drawLit(PGraphics g, Building b, float ground, Look look, color tone, float pxPerMm) {
  drawBuilding(g, b, ground, tone, look.detail(tone));
  // Light splits symmetric buildings in the middle, flat fronts show only a narrow side.
  float share = b.isFlat() ? 0.26f : 0.5f;
  float edge = look.lightFromLeft ? b.x + b.w * (1 - share) : b.x + b.w * share;
  // Snapped to whole pixels, otherwise a hairline stays visible at the edge of the shade.
  edge = round(edge * pxPerMm) / pxPerMm;
  color shade = look.shade(tone);
  g.imageMode(CORNERS);
  if (look.lightFromLeft) {
    g.clip(edge, 0, b.x + b.w * 2, ground);
  } else {
    g.clip(b.x - b.w, 0, edge, ground);
  }
  drawBuilding(g, b, ground, shade, look.detail(shade));
  g.noClip();
  g.imageMode(CORNER);
}

// Draws a building in local coordinates: x 0..w, y negative upwards, ground at 0.
void drawBuilding(PGraphics g, Building b, float ground, color tone, color detail) {
  if (b.growth <= 0) return;
  float h = b.h;
  g.pushMatrix();
  // While growing, the building rises out of the ground. Water covers whatever is below.
  g.translate(b.x, ground + h * (1 - b.growth));
  if (b.flip) {
    g.translate(b.w, 0);
    g.scale(-1, 1);
  }
  g.fill(tone);
  float w = b.w;
  if (b.type.equals("slab")) {
    box(g, 0, w, 0, h);
    facade(g, b, 0, w, 0, h, detail);
  } else if (b.type.equals("stepped")) {
    int steps = 2 + round(b.a);
    for (int i = 0; i < steps; i++) {
      float inset = w * 0.17f * i;
      box(g, inset, w - inset, 0, h * lerp(0.66f, 1, i / (float) (steps - 1)));
    }
    facade(g, b, 0, w, 0, h * 0.66f, detail);
  } else if (b.type.equals("wedge")) {
    float low = h - w * lerp(0.4f, 1.0f, b.a) * 0.8f;
    g.quad(0, 0, 0, -h, w, -low, w, 0);
    facade(g, b, 0, w, 0, low, detail);
  } else if (b.type.equals("round_top")) {
    box(g, 0, w, 0, h - w / 2);
    dome(g, w / 2, h - w / 2, w);
    facade(g, b, 0, w, 0, h - w / 2, detail);
  } else if (b.type.equals("quarter")) {
    box(g, 0, w, 0, h - w + LAP);
    g.arc(0, -(h - w), 2 * w, 2 * w, -HALF_PI, 0, PIE);
    facade(g, b, 0, w, 0, h - w, detail);
  } else if (b.type.equals("spire")) {
    float body = h * lerp(0.6f, 0.75f, b.a);
    box(g, 0, w, 0, body);
    g.triangle(w * 0.15f, LAP - body, w / 2, -h, w * 0.85f, LAP - body);
    facade(g, b, 0, w, 0, body, detail);
  } else if (b.type.equals("twin")) {
    float t = w * 0.36f;
    float second = h * lerp(0.75f, 1, b.a);
    box(g, 0, t, 0, h);
    box(g, w - t, w, 0, second);
    box(g, t, w - t, second * 0.6f, second * 0.6f + w * 0.12f);
    facade(g, b, 0, t, 0, h, detail);
    facade(g, b, w - t, w, 0, second, detail);
  } else if (b.type.equals("ball_tower")) {
    ballTower(g, w, h, lerp(0.62f, 0.8f, b.a), w * 0.72f, detail);
  } else if (b.type.equals("dome")) {
    float base = h - w / 2;
    box(g, 0, w, 0, base);
    dome(g, w / 2, base, w);
    g.fill(detail);
    dome(g, w / 2, base, w * 0.68f);
    g.fill(tone);
    dome(g, w / 2, base, w * 0.36f);
  } else if (b.type.equals("arch")) {
    box(g, 0, w, 0, h);
    float gate = w * lerp(0.4f, 0.6f, b.b);
    g.fill(detail);
    box(g, (w - gate) / 2, (w + gate) / 2, 0, h * 0.35f);
    dome(g, w / 2, h * 0.35f, gate);
  } else if (b.type.equals("sawtooth")) {
    int teeth = 3 + round(b.b * 2);
    float t = w / teeth;
    float base = h * 0.6f;
    box(g, 0, w, 0, base);
    for (int i = 0; i < teeth; i++) {
      g.triangle(i * t, LAP - base, i * t, -h, (i + 1) * t, LAP - base);
    }
    facade(g, b, 0, w, 0, base, detail);
  } else if (b.type.equals("tv_tower")) {
    ballTower(g, w, h, lerp(0.64f, 0.72f, b.a), w * 0.78f, detail);
  } else if (b.type.equals("ring_tower")) {
    float shaft = w * 0.2f;
    box(g, (w - shaft) / 2, (w + shaft) / 2, 0, h * 0.86f);
    box(g, w * 0.485f, w * 0.515f, 0, h);
    for (int i = 0; i < 3; i++) {
      float r = w * lerp(1.0f, 0.55f, i / 2.0f);
      float y = h * (0.52f + i * 0.13f);
      box(g, (w - r) / 2, (w + r) / 2, y, y + h * 0.045f);
      g.fill(detail);
      box(g, (w - r) / 2, (w + r) / 2, y + h * 0.016f, y + h * 0.024f);
      g.fill(tone);
    }
  } else if (b.type.equals("setback_tower")) {
    for (int i = 0; i < 4; i++) {
      float inset = w * 0.12f * i;
      box(g, inset, w - inset, 0, h * (0.45f + 0.14f * i));
    }
    box(g, w * 0.48f, w * 0.52f, 0, h);
    facade(g, b, 0, w, 0, h * 0.45f, detail);
  } else {
    throw new RuntimeException("Unknown building type: " + b.type);
  }
  g.popMatrix();
}

// Rectangle between two edges and two heights above the ground.
void box(PGraphics g, float x0, float x1, float y0, float y1) {
  if (y1 > y0) g.rect(x0, -y1, x1 - x0, y1 - y0);
}

// Semicircle resting at height y.
void dome(PGraphics g, float cx, float y, float diameter) {
  g.arc(cx, -y, diameter, diameter, -PI, 0, PIE);
  g.rect(cx - diameter / 2, -y - LAP, diameter, 2 * LAP);
}

void ballTower(PGraphics g, float w, float h, float ballLevel, float ball, color detail) {
  float y = h * ballLevel;
  g.quad(w * 0.30f, 0, w * 0.43f, -y, w * 0.57f, -y, w * 0.70f, 0);
  box(g, w * 0.475f, w * 0.525f, y, h);
  g.circle(w / 2, -y, ball);
  g.fill(detail);
  dome(g, w / 2, y + ball * 0.06f, ball * 0.72f);
}

// Facade pattern on a grid, with equal margins on all sides.
void facade(PGraphics g, Building b, float x0, float x1, float y0, float y1, color detail) {
  float cell = b.cell;
  if (b.facade.equals("plain") || cell <= 0) return;
  int cols = floor((x1 - x0) / cell) - 1;
  int rows = floor((y1 - y0) / cell) - 1;
  if (cols < 1 || rows < 1) return;
  float left = (x0 + x1 - cols * cell) / 2;
  float bottom = (y0 + y1 - rows * cell) / 2;
  float pad = cell * 0.25f;
  g.fill(detail);
  if (b.facade.equals("bands")) {
    for (int r = 0; r < rows; r++) {
      box(g, left + pad, left + cols * cell - pad, bottom + r * cell + pad, bottom + (r + 1) * cell - pad);
    }
  } else if (b.facade.equals("columns")) {
    for (int i = 0; i < cols; i++) {
      box(g, left + i * cell + pad, left + (i + 1) * cell - pad, bottom + pad, bottom + rows * cell - pad);
    }
  } else {
    for (int r = 0; r < rows; r++) {
      for (int i = 0; i < cols; i++) {
        float cx = left + (i + 0.5f) * cell;
        float cy = bottom + (r + 0.5f) * cell;
        if (b.facade.equals("dots")) {
          g.circle(cx, -cy, cell * 0.55f);
        } else {
          box(g, cx - cell / 4, cx + cell / 4, cy - cell / 4, cy + cell / 4);
        }
      }
    }
  }
}
