// Contact sheet: twelve images to compare. Shows either consecutive seeds or saved favorites.

final int SHEET_COLS = 4;
final int SHEET_ROWS = 3;
final int SHEET_SIZE = SHEET_COLS * SHEET_ROWS;

class Sheet {
  final ArrayList<JSONObject> configs;
  final boolean favorites;
  int page = 0;
  private PImage[] images;

  Sheet(ArrayList<JSONObject> configs, boolean favorites) {
    this.configs = configs;
    this.favorites = favorites;
  }

  int pages() {
    return max(1, ceil(configs.size() / (float) SHEET_SIZE));
  }

  void turn(int step) {
    page = constrain(page + step, 0, pages() - 1);
    images = null;
  }

  // Cell in window coordinates: x, y, width, height. Leaves room for the number at the bottom.
  float[] cell(int i) {
    float w = (width - 40) / (float) SHEET_COLS;
    float h = (height - 48) / (float) SHEET_ROWS;
    return new float[] { 20 + (i % SHEET_COLS) * w, 10 + (i / SHEET_COLS) * h, w, h };
  }

  void display() {
    if (images == null) render();
    textAlign(CENTER, CENTER);
    fill(200);
    for (int i = 0; i < images.length; i++) {
      float[] r = cell(i);
      float w = images[i].width / (float) pixelDensity;
      float h = images[i].height / (float) pixelDensity;
      image(images[i], r[0] + (r[2] - w) / 2, r[1] + (r[3] - 20 - h) / 2, w, h);
      text(str(configs.get(page * SHEET_SIZE + i).getInt("seed")), r[0] + r[2] / 2, r[1] + r[3] - 11);
    }
  }

  private void render() {
    int first = page * SHEET_SIZE;
    images = new PImage[min(SHEET_SIZE, configs.size() - first)];
    for (int i = 0; i < images.length; i++) {
      JSONObject c = configs.get(first + i);
      City city = new City(c);
      float[] r = cell(i);
      float scale = min((r[2] - 10) / city.pageW, (r[3] - 26) / city.pageH) * pixelDensity;
      images[i] = renderCity(city, c, scale);
    }
  }

  // Config at the mouse position, or null.
  JSONObject at(float x, float y) {
    for (int i = 0; i < SHEET_SIZE && page * SHEET_SIZE + i < configs.size(); i++) {
      float[] r = cell(i);
      if (x >= r[0] && x < r[0] + r[2] && y >= r[1] && y < r[1] + r[3]) {
        return configs.get(page * SHEET_SIZE + i);
      }
    }
    return null;
  }
}

ArrayList<JSONObject> seedConfigs(int first) {
  ArrayList<JSONObject> result = new ArrayList<JSONObject>();
  for (int i = 0; i < SHEET_SIZE; i++) {
    JSONObject c = copyOf(config);
    c.setInt("seed", first + i);
    result.add(c);
  }
  return result;
}

void browse(int step) {
  if (sheet != null && sheet.favorites) {
    sheet.turn(step);
    status = favoritesStatus();
  } else {
    setSeed(config.getInt("seed") + step * (sheet == null ? 1 : SHEET_SIZE));
  }
}

void refreshSheet() {
  if (sheet != null) sheet = new Sheet(seedConfigs(config.getInt("seed")), false);
}

void mousePressed() {
  if (sheet == null || pendingExport != 0 || show != null) return;
  JSONObject chosen = sheet.at(mouseX, mouseY);
  if (chosen == null) return;
  config = copyOf(chosen);
  sheet = null;
  status = "";
  rebuild();
  redraw();
}

String favoritesFolder() {
  File folder = new File(sketchPath("output/favorites"));
  // Versions before 0.6 used a German folder name.
  File old = new File(sketchPath("output/gemerkt"));
  if (old.isDirectory() && !folder.exists()) old.renameTo(folder);
  return folder.getPath();
}

// Saves the current config as a favorite, with all choices resolved.
String saveFavorite(String folder) {
  JSONObject c = resolvedConfig();
  for (JSONObject f : loadFavorites(folder)) {
    if (sameConfig(f, c)) return "Already a favorite";
  }
  File dir = new File(folder);
  if (!dir.isDirectory() && !dir.mkdirs()) return "Cannot write to folder: " + folder;
  JSONObject entry = new JSONObject();
  entry.setString("generator", GENERATOR_VERSION);
  entry.setString("kind", "favorite");
  entry.setJSONObject("config", c);
  String name = freeName(dir, "skyline_" + c.getInt("seed") + "_" + c.getJSONObject("look").getString("palette"));
  boolean saved = saveJSONObject(entry, new File(dir, name + ".json").getAbsolutePath());
  return saved ? "Favorite saved: " + name : "Could not save the favorite";
}

ArrayList<JSONObject> loadFavorites(String folder) {
  ArrayList<JSONObject> result = new ArrayList<JSONObject>();
  File[] files = new File(folder).listFiles();
  if (files == null) return result;
  java.util.Arrays.sort(files);
  for (File f : files) {
    if (!f.getName().endsWith(".json")) continue;
    try {
      result.add(readConfig(f.getAbsolutePath()));
    } catch (RuntimeException e) {
      println("Skipped: " + f.getName() + ", " + e.getMessage());
    }
  }
  return result;
}

// Compares regardless of key order.
boolean sameConfig(JSONObject a, JSONObject b) {
  if (a.size() != b.size()) return false;
  for (Object k : a.keys()) {
    String name = (String) k;
    if (!b.hasKey(name)) return false;
    Object x = a.get(name), y = b.get(name);
    boolean same = x instanceof JSONObject && y instanceof JSONObject
      ? sameConfig((JSONObject) x, (JSONObject) y) : x.toString().equals(y.toString());
    if (!same) return false;
  }
  return true;
}

void openFavorites() {
  if (sheet != null && sheet.favorites) {
    sheet = null;
    status = "";
    return;
  }
  ArrayList<JSONObject> found = loadFavorites(favoritesFolder());
  if (found.isEmpty()) {
    status = "No favorites yet. Press M to save the current image.";
    return;
  }
  sheet = new Sheet(found, true);
  status = favoritesStatus();
}

String favoritesStatus() {
  return "Favorites: " + sheet.configs.size() + ", page " + (sheet.page + 1) + " of " + sheet.pages();
}
