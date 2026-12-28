// Reads the config, fills in defaults and validates it.

final String[] PROFILES = { "auto", "peak", "valley", "rising", "flat" };
final String[] HEROES = { "auto", "none", "tv_tower", "ring_tower", "setback_tower" };

// German palette names from versions before 0.6, so that older sidecars still open.
final String[][] OLD_PALETTES = {
  { "terrakotta", "terracotta" },
  { "nacht", "night" },
  { "signalrot", "signal_red" },
  { "salbei", "sage" },
  { "nordsee", "north_sea" },
  { "ocker", "ochre" },
  { "abendrot", "sunset" },
  { "waldnacht", "forest_night" }
};

JSONObject defaultConfig() {
  return parseJSONObject("{"
    + "\"schema\": 1, \"seed\": 48213,"
    + "\"print\": { \"width_mm\": 420, \"height_mm\": 594, \"dpi\": 360,"
    + " \"formats\": [\"tiff\", \"png\"], \"proof_mm\": [190, 277] },"
    + "\"composition\": { \"horizon\": 0.83, \"axis\": 0.5, \"profile\": \"auto\", \"disc\": \"auto\" },"
    + "\"city\": { \"layers\": 4, \"density\": 0.75, \"width_range\": [0.07, 0.15], \"height_range\": [0.16, 0.52] },"
    + "\"hero\": { \"type\": \"auto\", \"height\": 0.68 },"
    + "\"scene\": { \"bridge\": \"auto\", \"ferris_wheel\": \"auto\", \"ship\": \"auto\","
    + " \"sky\": \"auto\", \"clouds\": \"auto\", \"chance\": 0.12 },"
    + "\"look\": { \"palette\": \"auto\", \"light\": \"auto\", \"haze\": 0.6, \"vignette\": 0.8 },"
    + "\"texture\": { \"type\": \"linen\", \"grain_mm\": 0.35, \"strength\": 0.09 },"
    + "\"label\": { \"show\": false, \"text\": \"auto\" },"
    + "\"animation\": { \"seconds\": 18, \"hold_seconds\": 3, \"fps\": 30, \"height_px\": 1920 }"
    + "}");
}

JSONObject copyOf(JSONObject source) {
  return parseJSONObject(source.toString());
}

JSONObject readConfig(String path) {
  JSONObject user = loadJSONObject(path);
  if (user == null) {
    throw new RuntimeException("Cannot read file: " + path);
  }
  // A sidecar holds the complete config under "config".
  if (user.hasKey("config")) {
    user = user.getJSONObject("config");
    // Older sidecars do not know every extra. Leave the missing ones out so the image stays the same.
    if (!user.hasKey("scene")) user.setJSONObject("scene", new JSONObject());
    JSONObject scene = user.getJSONObject("scene");
    for (String name : new String[] { "bridge", "ferris_wheel", "ship", "sky", "clouds" }) {
      if (!scene.hasKey(name)) scene.setString(name, "none");
    }
  }
  JSONObject result = defaultConfig();
  merge(result, user, "");
  JSONObject look = result.getJSONObject("look");
  for (String[] names : OLD_PALETTES) {
    if (names[0].equals(look.getString("palette"))) look.setString("palette", names[1]);
  }
  validate(result);
  return result;
}

// Copies known values. Unknown names are an error, so that typos are noticed.
void merge(JSONObject target, JSONObject source, String prefix) {
  for (Object k : source.keys()) {
    String name = (String) k;
    if (!target.hasKey(name)) {
      throw new RuntimeException("Unknown parameter \"" + prefix + name + "\"");
    }
    Object value = source.get(name);
    if (target.get(name) instanceof JSONObject) {
      if (!(value instanceof JSONObject)) {
        throw new RuntimeException("\"" + prefix + name + "\" must be an object { }");
      }
      merge(target.getJSONObject(name), (JSONObject) value, prefix + name + ".");
    } else if (value instanceof JSONArray) {
      target.setJSONArray(name, (JSONArray) value);
    } else if (value instanceof Boolean) {
      target.setBoolean(name, (Boolean) value);
    } else if (value instanceof String) {
      target.setString(name, (String) value);
    } else if (value instanceof Integer) {
      target.setInt(name, (Integer) value);
    } else if (value instanceof Number) {
      target.setDouble(name, ((Number) value).doubleValue());
    } else {
      throw new RuntimeException("Invalid value for \"" + prefix + name + "\"");
    }
  }
}

void validate(JSONObject c) {
  if (c.getInt("schema") != 1) {
    throw new RuntimeException("Only schema 1 is supported");
  }
  c.getInt("seed");
  checkRange(c, "print", "width_mm", 50, 2000);
  checkRange(c, "print", "height_mm", 50, 2000);
  checkRange(c, "print", "dpi", 72, 1440);
  JSONArray formats = c.getJSONObject("print").getJSONArray("formats");
  if (formats.size() == 0) {
    throw new RuntimeException("print.formats needs at least one format");
  }
  for (int i = 0; i < formats.size(); i++) {
    if (!formats.getString(i).equals("tiff") && !formats.getString(i).equals("png")) {
      throw new RuntimeException("print.formats supports only: " + join(FORMATS, ", "));
    }
  }
  JSONArray proof = c.getJSONObject("print").getJSONArray("proof_mm");
  if (proof.size() != 2 || proof.getFloat(0) < 10 || proof.getFloat(1) < 10) {
    throw new RuntimeException("print.proof_mm needs [width, height], each at least 10");
  }
  checkRange(c, "composition", "horizon", 0.5f, 0.95f);
  checkRange(c, "composition", "axis", 0.15f, 0.85f);
  checkOption(c, "composition", "profile", PROFILES);
  checkOption(c, "composition", "disc", SWITCHES);
  checkRange(c, "city", "layers", 1, 8);
  checkRange(c, "city", "density", 0, 1);
  checkPair(c, "city", "width_range", 0.02f, 0.5f);
  checkPair(c, "city", "height_range", 0.02f, 0.8f);
  checkOption(c, "hero", "type", HEROES);
  checkRange(c, "hero", "height", 0.2f, 0.8f);
  checkOption(c, "scene", "bridge", BRIDGES);
  checkOption(c, "scene", "ferris_wheel", SWITCHES);
  checkOption(c, "scene", "ship", SWITCHES);
  checkOption(c, "scene", "sky", SKIES);
  checkOption(c, "scene", "clouds", SWITCHES);
  checkRange(c, "scene", "chance", 0, 1);
  checkOption(c, "look", "palette", PALETTES);
  checkOption(c, "look", "light", LIGHTS);
  checkRange(c, "look", "haze", 0, 1);
  checkRange(c, "look", "vignette", 0, 1);
  checkOption(c, "texture", "type", TEXTURES);
  checkRange(c, "texture", "grain_mm", 0.05f, 5);
  checkRange(c, "texture", "strength", 0, 0.5f);
  checkRange(c, "animation", "seconds", 1, 120);
  checkRange(c, "animation", "hold_seconds", 0, 60);
  checkRange(c, "animation", "fps", 10, 60);
  checkRange(c, "animation", "height_px", 240, 4320);
  c.getJSONObject("label").getBoolean("show");
  c.getJSONObject("label").getString("text");
}

void checkRange(JSONObject c, String group, String name, float lo, float hi) {
  float v = c.getJSONObject(group).getFloat(name);
  if (v < lo || v > hi) {
    throw new RuntimeException(group + "." + name + " must be between " + lo + " and " + hi);
  }
}

void checkPair(JSONObject c, String group, String name, float lo, float hi) {
  JSONArray a = c.getJSONObject(group).getJSONArray(name);
  if (a.size() != 2 || a.getFloat(0) > a.getFloat(1) || a.getFloat(0) < lo || a.getFloat(1) > hi) {
    throw new RuntimeException(group + "." + name + " needs [min, max] between " + lo + " and " + hi);
  }
}

void checkOption(JSONObject c, String group, String name, String[] options) {
  String v = c.getJSONObject(group).getString(name);
  for (String o : options) {
    if (o.equals(v)) return;
  }
  throw new RuntimeException(group + "." + name + " must be one of: " + join(options, ", "));
}
