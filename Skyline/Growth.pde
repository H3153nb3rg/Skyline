// Animation of the growing skyline. Progress 1 yields exactly the print image.

// Sequence: disc, then the layers from back to front, the hero building last.
void setProgress(City c, float t) {
  c.discGrowth = phase(t, 0.02f, 0.16f);
  int count = c.layers.size();
  for (int i = 0; i < count; i++) {
    ArrayList<Building> buildings = c.layers.get(i).buildings;
    float start = 0.08f + 0.44f * i / count;
    for (int n = 0; n < buildings.size(); n++) {
      Random r = c.rng("growth", i, n);
      buildings.get(n).growth = phase(t, start + 0.16f * r.nextFloat(), lerp(0.10f, 0.18f, r.nextFloat()));
    }
  }
  if (c.hero != null) c.hero.growth = phase(t, 0.68f, 0.28f);
  for (int i = 0; i < c.barGrowth.length; i++) {
    c.barGrowth[i] = phase(t, 0.60f + 0.07f * i, 0.16f);
  }
  // The bridge has a constant pace, the ship slows down as it arrives.
  c.scene.bridgeGrowth = constrain((t - 0.55f) / 0.30f, 0, 1);
  c.scene.wheelGrowth = phase(t, 0.42f, 0.20f);
  c.scene.wheelTurn = (1 - t) * PI;
  c.scene.shipGrowth = phase(t, 0.55f, 0.43f);
  c.air.cloudGrowth = phase(t, 0.04f, 0.40f);
  c.air.growth = phase(t, 0.50f, 0.48f);
  c.labelGrowth = phase(t, 0.86f, 0.12f);
}

// Ease-out transition from 0 to 1.
float phase(float t, float start, float duration) {
  float x = constrain((t - start) / duration, 0, 1);
  return x == 1 ? 1 : 1 - pow(1 - x, 3);
}

// Plays the growth in the window or writes it to disk frame by frame.
class GrowthShow {
  private final City stage = new City(config);
  private final String folder;      // null = play only
  private final int frames;
  private final float fps;
  private final long begin = System.nanoTime();
  private String base;
  private File frameDir;
  private int index = 0;

  GrowthShow(String folder) {
    this.folder = folder;
    JSONObject a = config.getJSONObject("animation");
    fps = a.getFloat("fps");
    frames = max(2, round(a.getFloat("seconds") * fps));
    loop();
  }

  boolean isFilm() {
    return folder != null;
  }

  void step() {
    try {
      if (folder == null) {
        play();
      } else {
        writeFrame();
      }
    } catch (IOException e) {
      show.stop("Export failed: " + e.getMessage());
    } catch (RuntimeException e) {
      show.stop("Export failed: " + e.getMessage());
    }
  }

  private void play() {
    float t = (System.nanoTime() - begin) / 1e9f / (frames / fps);
    if (t >= 1) {
      stop("");
      return;
    }
    setProgress(stage, t);
    float scale = min((width - 40) / stage.pageW, (height - 68) / stage.pageH) * pixelDensity;
    preview = renderCity(stage, config, scale);
    status = "Press any key to stop the animation";
  }

  private void writeFrame() throws IOException {
    if (base == null) {
      File dir = new File(folder);
      base = freeName(dir, "skyline_" + config.getInt("seed") + "_film");
      frameDir = new File(dir, base);
      if (!frameDir.isDirectory() && !frameDir.mkdirs()) {
        throw new IOException("Cannot write to folder: " + folder);
      }
    }
    setProgress(stage, index / (float) (frames - 1));
    PImage frame = renderFrame();
    ImageIO.write(asRgb(frame), "png", new File(frameDir, String.format("%05d.png", index)));
    preview = frame.get();
    preview.resize(0, (height - 68) * pixelDensity);
    index++;
    status = "Film: frame " + index + " of " + frames + ", press any key to cancel";
    if (index == frames) {
      boolean video = encode();
      JSONArray files = new JSONArray();
      JSONObject entry = new JSONObject();
      entry.setString("name", video ? base + ".mp4" : base);
      if (video) entry.setString("sha256", sha256(new File(folder, base + ".mp4")));
      files.append(entry);
      writeSidecar(new File(folder), base, "film", frame.width, frame.height, 0, files);
      stop(video ? "Saved in output: " + base + ".mp4"
        : "Frames saved in output/" + base + ". Install ffmpeg to get a video.");
    }
  }

  // Even pixel dimensions, because video formats require them.
  private PImage renderFrame() {
    float scale = config.getJSONObject("animation").getInt("height_px") / stage.pageH;
    PImage image = renderCity(stage, config, scale);
    int w = image.width - image.width % 2, h = image.height - image.height % 2;
    return w == image.width && h == image.height ? image : image.get(0, 0, w, h);
  }

  // Joins the frames with ffmpeg. Returns false if ffmpeg is missing.
  private boolean encode() throws IOException {
    float hold = config.getJSONObject("animation").getFloat("hold_seconds");
    String filter = "tpad=stop_mode=clone:stop_duration=" + hold
      + ",scale=out_color_matrix=bt709:out_range=tv,format=yuv420p";
    ProcessBuilder command = new ProcessBuilder("ffmpeg", "-v", "error", "-y", "-framerate", str(fps),
      "-i", new File(frameDir, "%05d.png").getPath(), "-vf", filter, "-c:v", "libx264", "-crf", "16",
      "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
      "-movflags", "+faststart", new File(folder, base + ".mp4").getPath());
    command.inheritIO();
    Process process;
    try {
      process = command.start();
    } catch (IOException e) {
      return false;
    }
    try {
      if (process.waitFor() != 0) throw new IOException("ffmpeg reported an error, see console");
    } catch (InterruptedException e) {
      process.destroy();
      throw new IOException("ffmpeg was interrupted");
    }
    return true;
  }

  void stop(String message) {
    show = null;
    preview = null;
    status = message;
    noLoop();
  }
}
