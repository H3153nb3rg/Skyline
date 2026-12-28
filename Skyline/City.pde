// The city model. All dimensions are in millimetres, independent of print resolution.

// Shapes for the background (calm silhouettes) and for the front (which also gets wide buildings).
final String[] BACK_TYPES = { "slab", "stepped", "wedge", "round_top", "quarter", "spire" };
final String[] FRONT_TYPES = { "slab", "stepped", "wedge", "round_top", "quarter", "spire",
  "twin", "ball_tower", "dome", "arch", "sawtooth" };
final String[] FACADES = { "plain", "bands", "columns", "grid", "dots" };

class Building {
  String type;
  String facade = "plain";
  float x, w, h;        // left edge, width, height above the horizon
  boolean flip;         // mirrors asymmetric shapes
  float a, b;           // shape variation, each 0..1
  float cell;           // facade grid size in mm
  float growth = 1;     // 0..1 for the animation. Prints always use 1.

  boolean isFlat() {
    return type.equals("slab") || type.equals("wedge") || type.equals("quarter")
      || type.equals("twin") || type.equals("arch") || type.equals("sawtooth");
  }
}

class Layer {
  float depth;          // 0 = far back, 1 = very front
  ArrayList<Building> buildings = new ArrayList<Building>();
}

class City {
  final float pageW, pageH, horizon, axis;
  final float waterEnd;             // bottom edge of the water, raised when a label is shown
  final String profile;
  final ArrayList<Layer> layers = new ArrayList<Layer>();
  final Scene scene;
  final Air air;
  Building hero;                    // null if there is no hero building
  float discX, discY, discR = 0;    // radius 0 = no disc
  // Growth of the disc, water bars and lettering, 0..1. Prints always use 1.
  float discGrowth = 1, labelGrowth = 1;
  final float[] barGrowth = { 1, 1, 1, 1 };
  private final int seed;

  City(JSONObject c) {
    seed = c.getInt("seed");
    pageW = c.getJSONObject("print").getFloat("width_mm");
    pageH = c.getJSONObject("print").getFloat("height_mm");
    JSONObject comp = c.getJSONObject("composition");
    horizon = comp.getFloat("horizon") * pageH;
    waterEnd = c.getJSONObject("label").getBoolean("show") ? lerp(horizon, pageH, 0.52f) : pageH;
    axis = comp.getFloat("axis") * pageW;
    profile = pick(comp.getString("profile"), PROFILES, 1, rng("profile", 0, 0));
    buildHero(c.getJSONObject("hero"));
    buildLayers(c.getJSONObject("city"));
    buildDisc(comp.getString("disc"));
    JSONObject extras = c.getJSONObject("scene");
    scene = new Scene(this, extras, extras.getFloat("chance"));
    air = new Air(this, extras, extras.getFloat("chance"));
  }

  // Separate random stream per purpose: changing one part leaves all others untouched.
  Random rng(String purpose, int layer, int index) {
    long z = seed * 0x9E3779B97F4A7C15L + purpose.hashCode();
    z = mix(z) + layer * 1000003L + index;
    return new Random(mix(z));
  }

  private long mix(long z) {
    z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9L;
    z = (z ^ (z >>> 27)) * 0x94D049BB133111EBL;
    return z ^ (z >>> 31);
  }

  // Resolves "auto": picks an option starting at index "first".
  String pick(String value, String[] options, int first, Random r) {
    return value.equals("auto") ? options[first + r.nextInt(options.length - first)] : value;
  }

  private void buildHero(JSONObject c) {
    String type = pick(c.getString("type"), HEROES, 1, rng("hero", 0, 0));
    if (type.equals("none")) return;
    Random r = rng("hero-shape", 0, 0);
    hero = new Building();
    hero.type = type;
    hero.h = c.getFloat("height") * pageH;
    hero.w = hero.h * (type.equals("setback_tower") ? 0.26f : 0.20f);
    hero.x = axis - hero.w / 2;
    hero.a = r.nextFloat();
    hero.b = r.nextFloat();
    hero.cell = pageW * 0.012f;
    hero.facade = "columns";
  }

  private void buildLayers(JSONObject c) {
    int count = c.getInt("layers");
    float density = c.getFloat("density");
    JSONArray wr = c.getJSONArray("width_range");
    JSONArray hr = c.getJSONArray("height_range");
    for (int i = 0; i < count; i++) {
      Layer layer = new Layer();
      layer.depth = count == 1 ? 1 : i / (float) (count - 1);
      boolean front = layer.depth > 0.6f;
      ArrayList<String> bag = new ArrayList<String>();
      String previous = "";
      Random space = rng("spacing", i, 0);
      float x = -space.nextFloat() * wr.getFloat(1) * pageW;
      for (int n = 0; x < pageW; n++) {
        Building b = new Building();
        Random shape = rng("shape", i, n);
        b.type = nextType(bag, front ? FRONT_TYPES : BACK_TYPES, previous, rng("type", i, n));
        previous = b.type;
        b.w = lerp(wr.getFloat(0), wr.getFloat(1), shape.nextFloat()) * pageW;
        b.a = shape.nextFloat();
        b.b = shape.nextFloat();
        b.flip = shape.nextBoolean();
        float level = pow(shape.nextFloat(), 1.2f);
        b.x = x;
        // Taller in the back than in front, so that every layer stays visible.
        b.h = lerp(hr.getFloat(0), hr.getFloat(1), level * envelope(x + b.w / 2))
          * lerp(1, 0.68f, layer.depth) * pageH;
        shapeProportions(b);
        if (front) {
          Random f = rng("facade", i, n);
          b.facade = FACADES[f.nextInt(FACADES.length)];
          b.cell = pageW * lerp(0.012f, 0.02f, f.nextFloat());
        }
        layer.buildings.add(b);
        x += b.w + (1 - density) * b.w * 1.4f * space.nextFloat();
      }
      layers.add(layer);
    }
  }

  // Draws types as if from a bag: none repeats until all have been used.
  private String nextType(ArrayList<String> bag, String[] types, String previous, Random r) {
    if (bag.isEmpty()) {
      Collections.addAll(bag, types);
    }
    int i = r.nextInt(bag.size());
    if (bag.get(i).equals(previous) && bag.size() > 1) {
      i = (i + 1) % bag.size();
    }
    return bag.remove(i);
  }

  // Wide buildings stay low, slender ones get a minimum height.
  private void shapeProportions(Building b) {
    if (b.type.equals("dome")) {
      b.w *= 1.9f;
      b.h = b.w * lerp(0.55f, 0.72f, b.a);
    } else if (b.type.equals("arch")) {
      b.w *= 1.5f;
      b.h = b.w * lerp(0.7f, 1.0f, b.a);
    } else if (b.type.equals("sawtooth")) {
      b.w *= 1.9f;
      b.h = b.w * lerp(0.4f, 0.6f, b.a);
    } else if (b.type.equals("twin")) {
      b.w *= 1.4f;
      b.h = max(b.h, b.w * 1.4f);
    } else if (b.type.equals("ball_tower") || b.type.equals("spire")) {
      b.h = max(b.h, b.w * 2.6f);
    } else {
      b.h = max(b.h, b.w * 1.1f);
    }
  }

  // Envelope of the skyline, 0..1 depending on horizontal position.
  private float envelope(float x) {
    float d = (x - axis) / pageW;
    float hill = exp(-d * d / 0.06f);
    if (profile.equals("peak")) return lerp(0.25f, 1, hill);
    if (profile.equals("valley")) return lerp(1, 0.2f, hill);
    if (profile.equals("rising")) return lerp(0.2f, 1, constrain(x / pageW, 0, 1));
    return 0.65f;
  }

  private void buildDisc(String mode) {
    Random r = rng("disc", 0, 0);
    boolean chosen = r.nextFloat() < 0.6f;
    boolean on = mode.equals("on") || (mode.equals("auto") && chosen);
    float side = r.nextBoolean() ? 1 : -1;
    float offset = lerp(0.16f, 0.27f, r.nextFloat());
    float level = lerp(0.24f, 0.42f, r.nextFloat());
    float radius = lerp(0.10f, 0.18f, r.nextFloat());
    if (!on) return;
    discX = axis + side * offset * pageW;
    discY = level * pageH;
    discR = radius * pageW;
  }
}
