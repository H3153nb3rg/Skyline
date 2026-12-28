// The look: palette, light and haze. Colors have fixed roles, chance only distributes the accents.

final String[] PALETTES = { "auto", "dessau", "petrol", "terracotta", "night", "signal_red",
  "sage", "north_sea", "ochre", "sorbet", "sunset", "forest_night" };
final String[] LIGHTS = { "auto", "left", "right" };

class Palette {
  color sky, edge;        // sky at the center and towards the edge
  color disc;             // disc in the sky
  color haze;             // haze into which the distant layers fade
  color mass;             // base color of the distant silhouettes
  color ink, paper;       // darkest and lightest tone: hero building, windows, lettering
  color water;
  color[] accents;        // buildings in the front layers
  color[] bars;           // bars in the water
}

Palette palette(String name) {
  Palette p = new Palette();
  if (name.equals("dessau")) {
    p.sky = #F1EADB; p.edge = #E4D3B6; p.disc = #C9402B; p.haze = #E6DFCE; p.mass = #8C9AA0;
    p.ink = #22262B; p.paper = #F3ECDD; p.water = #D9D3C2;
    p.accents = new color[] { #C9402B, #24507F, #E2A72E, #22262B, #6D8791, #EADFC8 };
    p.bars = new color[] { #24507F, #22262B, #C9402B, #E2A72E };
  } else if (name.equals("petrol")) {
    p.sky = #EDEAE1; p.edge = #E3CDB0; p.disc = #D9654A; p.haze = #DFE4DE; p.mass = #6F9398;
    p.ink = #1C2F3D; p.paper = #EFE9DC; p.water = #8DB6B8;
    p.accents = new color[] { #24555F, #7FB0B8, #B89478, #1C2F3D, #D9654A, #D9B36A };
    p.bars = new color[] { #24555F, #B9D2CF, #5C939B, #E3D6BE };
  } else if (name.equals("terracotta")) {
    p.sky = #F5E8D6; p.edge = #EBC9A2; p.disc = #E09A2F; p.haze = #F0DCC2; p.mass = #B58D7C;
    p.ink = #33272A; p.paper = #F7EBDA; p.water = #D9B796;
    p.accents = new color[] { #B5492E, #E09A2F, #5E6B45, #33272A, #2E4A62, #E6C8A3 };
    p.bars = new color[] { #B5492E, #33272A, #5E6B45, #E09A2F };
  } else if (name.equals("night")) {
    p.sky = #24364E; p.edge = #16223A; p.disc = #F0D9A0; p.haze = #3B5068; p.mass = #54718A;
    p.ink = #0D1526; p.paper = #F2E6C9; p.water = #1B2A42;
    p.accents = new color[] { #C9472F, #E5AE3A, #3F7C8C, #E8DCC0, #14203A, #7C93A3 };
    p.bars = new color[] { #E5AE3A, #3F7C8C, #C9472F, #54718A };
  } else if (name.equals("signal_red")) {
    p.sky = #EFEAE0; p.edge = #DED5C5; p.disc = #D03A27; p.haze = #E2DCD0; p.mass = #8F8C86;
    p.ink = #1D1D1F; p.paper = #F3EEE4; p.water = #D3CDC1;
    p.accents = new color[] { #1D1D1F, #D03A27, #5F5E5C, #A9A59C, #E9E2D4 };
    p.bars = new color[] { #1D1D1F, #D03A27, #5F5E5C, #A9A59C };
  } else if (name.equals("sage")) {
    p.sky = #F0EDE0; p.edge = #DDD9BF; p.disc = #D98E73; p.haze = #DFE2D2; p.mass = #8FA08C;
    p.ink = #2B3A33; p.paper = #F2EEE1; p.water = #B4C4B0;
    p.accents = new color[] { #4F6B57, #A9B89A, #D98E73, #2B3A33, #C9A85C, #E8DCC6 };
    p.bars = new color[] { #4F6B57, #E8DCC6, #D98E73, #7F9A84 };
  } else if (name.equals("north_sea")) {
    p.sky = #E9EEF0; p.edge = #C9D6DC; p.disc = #D8432F; p.haze = #DCE5E8; p.mass = #7E97A6;
    p.ink = #172B40; p.paper = #F4F3EC; p.water = #9DB7C4;
    p.accents = new color[] { #1F4A6E, #D8432F, #F1EEE4, #172B40, #6F9DB5, #C8B58E };
    p.bars = new color[] { #1F4A6E, #F1EEE4, #D8432F, #5F8CA5 };
  } else if (name.equals("ochre")) {
    p.sky = #F4EBD3; p.edge = #E8CF95; p.disc = #C8781E; p.haze = #EEE2C2; p.mass = #A79A7C;
    p.ink = #2E2A24; p.paper = #F6EEDA; p.water = #CFC3A0;
    p.accents = new color[] { #D39A22, #2E2A24, #8A5A2B, #5B6F73, #EBD9AC, #A8451F };
    p.bars = new color[] { #2E2A24, #D39A22, #5B6F73, #A8451F };
  } else if (name.equals("sorbet")) {
    p.sky = #F8EEE6; p.edge = #F3D3C6; p.disc = #F2A33C; p.haze = #F3E2DB; p.mass = #A9A0B4;
    p.ink = #3A3350; p.paper = #FBF3EA; p.water = #B9D5D3;
    p.accents = new color[] { #E87E6B, #4E9C98, #F2C063, #5A4E7C, #F3CFC5, #8FC1BD };
    p.bars = new color[] { #5A4E7C, #E87E6B, #F2C063, #4E9C98 };
  } else if (name.equals("sunset")) {
    p.sky = #F6C9A0; p.edge = #C9717A; p.disc = #F7E3B0; p.haze = #E9A78F; p.mass = #8F5F7C;
    p.ink = #2C1E3F; p.paper = #FBE6CB; p.water = #6B4668;
    p.accents = new color[] { #2C1E3F, #D9503F, #F0A24A, #6E3F6B, #F7D9AE, #3F4F7D };
    p.bars = new color[] { #F0A24A, #D9503F, #F7D9AE, #A25C7C };
  } else if (name.equals("forest_night")) {
    p.sky = #1F3D38; p.edge = #122823; p.disc = #E9B44C; p.haze = #355650; p.mass = #55796D;
    p.ink = #0B1A18; p.paper = #F1E7CF; p.water = #17302C;
    p.accents = new color[] { #E9B44C, #C75B39, #6FA08B, #EDE0C2, #0F2421, #8E9E6B };
    p.bars = new color[] { #E9B44C, #6FA08B, #C75B39, #EDE0C2 };
  } else {
    throw new RuntimeException("Unknown palette: " + name);
  }
  return p;
}

class Look {
  final String paletteName;
  final Palette palette;
  final boolean lightFromLeft;
  final float haze;

  Look(City city, JSONObject c) {
    JSONObject look = c.getJSONObject("look");
    paletteName = city.pick(look.getString("palette"), PALETTES, 1, city.rng("palette", 0, 0));
    palette = palette(paletteName);
    lightFromLeft = city.pick(look.getString("light"), LIGHTS, 1, city.rng("light", 0, 0)).equals("left");
    haze = look.getFloat("haze");
  }

  // Distributes the accents of a layer so that no two neighbors share a color.
  color[] layerColors(City city, int index) {
    Layer layer = city.layers.get(index);
    color[] result = new color[layer.buildings.size()];
    float fade = haze * pow(1 - layer.depth, 0.8f);
    int previous = -1;
    for (int i = 0; i < result.length; i++) {
      Random r = city.rng("color", index, i);
      int n = r.nextInt(palette.accents.length);
      if (n == previous) n = (n + 1) % palette.accents.length;
      previous = n;
      // A calm base tone dominates in the back, pure accents appear in front.
      color base = lerpColor(palette.mass, palette.accents[n], constrain(layer.depth * 1.5f - 0.1f, 0.12f, 1));
      result[i] = lerpColor(base, palette.haze, fade);
    }
    return result;
  }

  // Dark hero building against a bright sky, the reverse at night.
  color heroColor() {
    return isNight() ? palette.paper : palette.ink;
  }

  // Accent that stands out against the sky, starting the search at position "start", 0..1.
  color contrastAccent(float start) {
    int n = palette.accents.length;
    int first = min(n - 1, floor(start * n));
    for (int i = 0; i < n; i++) {
      color a = palette.accents[(first + i) % n];
      float d = dist(red(a), green(a), blue(a), red(palette.sky), green(palette.sky), blue(palette.sky));
      if (d > 130) return a;
    }
    return heroColor();
  }

  boolean isNight() {
    return brightness(palette.sky) < 128;
  }

  color shade(color c) {
    // Shade would be invisible on the darkest tone, so the lit side is hinted at instead.
    if (c == palette.ink) return lerpColor(c, palette.mass, 0.30f);
    return lerpColor(c, palette.ink, 0.26f);
  }

  // Windows always stand out: light on dark buildings, dark on light ones.
  color detail(color c) {
    float light = 0.299f * red(c) + 0.587f * green(c) + 0.114f * blue(c);
    return light > 140 ? lerpColor(c, palette.ink, 0.62f) : lerpColor(c, palette.paper, 0.72f);
  }
}
