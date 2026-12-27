import java.util.stream.IntStream;

// Paper or linen texture. The grain is given in mm, so it is always the same size in print.

final String[] TEXTURES = { "linen", "paper", "none" };

void applyTexture(PGraphics g, City c, JSONObject t, float pxPerMm) {
  String type = t.getString("type");
  float cell = t.getFloat("grain_mm") * pxPerMm;
  // Grain smaller than a pixel averages out, so the preview shows it more faintly.
  float amount = t.getFloat("strength") * min(1, cell);
  if (type.equals("none") || amount == 0) return;
  boolean linen = type.equals("linen");
  int salt = c.rng("texture", 0, 0).nextInt();
  g.loadPixels();
  int[] px = g.pixels;
  // Every row depends only on its position, so all processor cores can share the work.
  IntStream.range(0, g.height).parallel().forEach(y -> {
    float v = y / cell;
    for (int x = 0; x < g.width; x++) {
      float u = x / cell;
      float n;
      if (linen) {
        // Warp and weft threads: long along the thread, short across it.
        n = 0.42f * noise2(u / 9, v, salt) + 0.42f * noise2(u, v / 9, salt + 1) + 0.16f * noise2(u, v, salt + 2);
      } else {
        n = 0.6f * noise2(u, v, salt) + 0.4f * noise2(u / 3, v / 3, salt + 1);
      }
      // The small amount of noise before rounding prevents banding in gradients.
      float dither = hash01(x, y, salt + 3) - 0.5f;
      float k = 1 + amount * n;
      int p = px[y * g.width + x];
      px[y * g.width + x] = 0xFF000000
        | channel((p >> 16 & 255) * k + dither) << 16
        | channel((p >> 8 & 255) * k + dither) << 8
        | channel((p & 255) * k + dither);
    }
  });
  g.updatePixels();
}

int channel(float v) {
  return constrain(floor(v + 0.5f), 0, 255);
}

// Smooth noise between -1 and 1 on an integer grid.
float noise2(float u, float v, int salt) {
  int iu = floor(u), iv = floor(v);
  float fu = u - iu, fv = v - iv;
  float a = hash01(iu, iv, salt), b = hash01(iu + 1, iv, salt);
  float c = hash01(iu, iv + 1, salt), d = hash01(iu + 1, iv + 1, salt);
  float top = a + (b - a) * fu, bottom = c + (d - c) * fu;
  return (top + (bottom - top) * fv) * 2 - 1;
}

float hash01(int x, int y, int salt) {
  int h = x * 374761393 + y * 668265263 + salt * 1274126177;
  h = (h ^ (h >>> 13)) * 1274126177;
  h ^= h >>> 16;
  return (h & 0xFFFFFF) / 16777216.0f;
}
