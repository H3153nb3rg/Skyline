// Optional lettering on a strip of paper below the water.

PFont labelFont;

String labelText(City c, JSONObject label) {
  String text = label.getString("text");
  return text.equals("auto") ? cityName(c.rng("name", 0, 0)) : text;
}

String cityName(Random r) {
  String[] start = { "Al", "Bor", "Dal", "Es", "Fal", "Hel", "Kar", "Lin", "Mar", "Nor", "Ost", "Ral", "Sol", "Tor", "Ul", "Ver" };
  String[] middle = { "a", "e", "i", "o", "en", "er", "an", "in" };
  String[] end = { "burg", "dorf", "hafen", "stadt", "mund", "wik", "haven", "grad", "stein", "au" };
  return start[r.nextInt(start.length)] + middle[r.nextInt(middle.length)] + end[r.nextInt(end.length)];
}

void drawLabel(PGraphics g, City c, Look look, JSONObject label) {
  float top = c.waterEnd;
  float strip = c.pageH - top;
  g.fill(look.palette.paper);
  g.rect(0, top, c.pageW, strip);
  String text = labelText(c, label).toUpperCase();
  if (text.isEmpty()) return;
  if (labelFont == null) {
    labelFont = createFont(dataPath("Jost-Medium.ttf"), 64);
  }
  // Size the type by strip height first, then shrink it until the text fits the width.
  float size = strip * 0.42f;
  float tracking = 0.28f;
  g.textFont(labelFont);
  g.textAlign(LEFT, BASELINE);
  float w = spacedWidth(g, text, tracking);
  size = min(size, c.pageW * 0.84f / w);
  g.fill(lerpColor(look.palette.paper, look.palette.ink, c.labelGrowth));
  g.pushMatrix();
  // The cap height of Jost is 0.7 of the font size.
  g.translate((c.pageW - w * size) / 2, top + strip / 2 + size * 0.35f);
  g.scale(size / 64);
  float x = 0;
  for (int i = 0; i < text.length(); i++) {
    g.text(text.charAt(i), x, 0);
    x += g.textWidth(text.charAt(i)) + tracking * 64;
  }
  g.popMatrix();
}

// Width of the letterspaced text at font size 1.
float spacedWidth(PGraphics g, String text, float tracking) {
  float w = tracking * (text.length() - 1);
  for (int i = 0; i < text.length(); i++) {
    w += g.textWidth(text.charAt(i)) / 64;
  }
  return w;
}
