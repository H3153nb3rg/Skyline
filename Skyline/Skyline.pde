// Skyline: a parametric skyline generator for art prints.
// City model with look, selection, print export and animation.
//
// Keys:    Space new seed   Left/Right seed -1/+1, or page through the contact sheet
//          K contact sheet   M save favorite   V show favorites   click picks an image
//          P next palette   B label on/off   W play growth
//          S preview   D print file   A proof crop   F save film
//          R reload config   O open a config or sidecar   G settings window

import java.io.File;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Random;

final String GENERATOR_VERSION = "0.9.0";

String configPath;
JSONObject config;
City city;
PImage preview;
Sheet sheet;              // open contact sheet, otherwise null
GrowthShow show;          // running animation, otherwise null
String status = "";
char pendingExport = 0;   // key of the export that runs after the next frame
boolean exportAnnounced = false;

void settings() {
  int h = min(1000, displayHeight - 140);
  size(round(h * 0.80f), h);
  pixelDensity(displayDensity());
}

void setup() {
  configPath = dataPath("config.json");
  textFont(createFont("SansSerif", 13));
  loadConfig(configPath);
  noLoop();
}

void draw() {
  applySettingsInput();
  drawWindow();
  updateSettingsWindow();
}

void drawWindow() {
  background(70);
  if (city == null) {
    drawStatus();
    return;
  }
  if (show != null) {
    show.step();
  } else if (pendingExport != 0) {
    if (exportAnnounced) {
      runExport();
      noLoop();
    } else {
      status = "Exporting ...";
    }
    exportAnnounced = !exportAnnounced;
  }
  if (sheet != null) {
    sheet.display();
  } else {
    if (preview == null) preview = renderPreview();
    float w = preview.width / (float) pixelDensity;
    float h = preview.height / (float) pixelDensity;
    image(preview, (width - w) / 2, (height - 28 - h) / 2, w, h);
  }
  drawStatus();
}

void drawStatus() {
  fill(235);
  textAlign(LEFT, CENTER);
  String seedText = config == null ? "" : "Seed " + config.getInt("seed") + "   ";
  text(seedText + status, 12, height - 15);
}

void keyPressed() {
  if (pendingExport != 0) return;
  if (show != null) {
    // Any key ends the running animation or film export.
    show.stop("Stopped");
    redraw();
    return;
  }
  if (key == CODED) {
    if (city != null && keyCode == LEFT) browse(-1);
    if (city != null && keyCode == RIGHT) browse(1);
  } else {
    keyCommand(Character.toLowerCase(key));
  }
  redraw();
}

// Shared by the keyboard and the buttons in the settings window.
void keyCommand(char k) {
  if (k == 'r') {
    loadConfig(configPath);
  } else if (k == 'g') {
    if (settingsWindow != null) settingsWindow.toggle();
  } else if (k == 'o') {
    selectInput("Open a config or sidecar", "configSelected");
  } else if (city == null) {
    return;
  } else if (k == ' ') {
    setSeed(new Random().nextInt(1000000));
  } else if (k == 'k') {
    sheet = sheet == null ? new Sheet(seedConfigs(config.getInt("seed")), false) : null;
    status = "";
  } else if (k == 'v') {
    openFavorites();
  } else if (k == 'm') {
    status = sheet == null ? saveFavorite(favoritesFolder()) : "Click an image first, then save it as a favorite";
  } else if (k == 'p') {
    JSONObject look = config.getJSONObject("look");
    int next = 0;
    for (int i = 0; i < PALETTES.length; i++) {
      if (PALETTES[i].equals(look.getString("palette"))) next = (i + 1) % PALETTES.length;
    }
    look.setString("palette", PALETTES[next]);
    status = "Palette " + PALETTES[next];
    rebuild();
    refreshSheet();
  } else if (k == 'b') {
    JSONObject label = config.getJSONObject("label");
    label.setBoolean("show", !label.getBoolean("show"));
    rebuild();
    refreshSheet();
  } else if (k == 's') {
    startExport('s');
  } else if (k == 'd') {
    startExport('d');
  } else if (k == 'a') {
    startExport('a');
  } else if (k == 'w') {
    sheet = null;
    show = new GrowthShow(null);
  } else if (k == 'f') {
    sheet = null;
    show = new GrowthShow(sketchPath("output"));
  }
}

// Shows the message first and exports afterwards, because the export blocks the window.
void startExport(char kind) {
  pendingExport = kind;
  loop();
}

void runExport() {
  String folder = sketchPath("output");
  try {
    String name = pendingExport == 'd' ? savePrint(folder)
      : pendingExport == 'a' ? saveProof(folder) : savePreview(folder);
    status = "Saved in output: " + name;
  } catch (RuntimeException e) {
    status = "Export failed: " + e.getMessage();
  } catch (OutOfMemoryError e) {
    status = "Not enough memory. Raise the maximum memory in the Processing preferences to 2048 MB.";
  }
  println(status);
  pendingExport = 0;
}

void configSelected(File file) {
  if (file != null) {
    configPath = file.getAbsolutePath();
    loadConfig(configPath);
    redraw();
  }
}

void setSeed(int seed) {
  config.setInt("seed", seed);
  status = "";
  rebuild();
  if (sheet != null) sheet = new Sheet(seedConfigs(seed), false);
}

void loadConfig(String path) {
  try {
    config = readConfig(path);
    status = new File(path).getName();
    sheet = null;
    rebuild();
  } catch (RuntimeException e) {
    // The last valid image stays, the error appears in the status line.
    status = "Config error: " + e.getMessage();
    println(status);
  }
}

void rebuild() {
  city = new City(config);
  preview = null;
}

// Renders the preview as large as the window allows.
PImage renderPreview() {
  float scale = min((width - 40) / city.pageW, (height - 68) / city.pageH) * pixelDensity;
  return renderCity(city, config, scale);
}
