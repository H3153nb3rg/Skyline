// Saves previews, print files and proofs, each with a sidecar.

import java.awt.Point;
import java.awt.color.ColorSpace;
import java.awt.color.ICC_Profile;
import java.awt.image.BufferedImage;
import java.awt.image.DataBufferInt;
import java.awt.image.DirectColorModel;
import java.awt.image.Raster;
import java.awt.image.WritableRaster;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.zip.DeflaterOutputStream;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageTypeSpecifier;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.metadata.IIOMetadata;
import javax.imageio.metadata.IIOMetadataNode;
import javax.imageio.plugins.tiff.BaselineTIFFTagSet;
import javax.imageio.plugins.tiff.TIFFDirectory;
import javax.imageio.plugins.tiff.TIFFField;
import javax.imageio.plugins.tiff.TIFFTag;
import javax.imageio.stream.ImageOutputStream;

final String[] FORMATS = { "tiff", "png" };
final float MM_PER_INCH = 25.4f;

String savePreview(String folder) {
  return export(folder, "preview", renderCity(city, config, 2), 2 * MM_PER_INCH, new String[] { "png" });
}

// The whole image at print resolution.
String savePrint(String folder) {
  float dpi = config.getJSONObject("print").getFloat("dpi");
  return export(folder, "print", renderCity(city, config, dpi / MM_PER_INCH), dpi, printFormats());
}

// Actual-size crop of the print file, for example for an A4 sheet.
String saveProof(String folder) {
  JSONObject p = config.getJSONObject("print");
  float dpi = p.getFloat("dpi");
  float pxPerMm = dpi / MM_PER_INCH;
  PImage full = renderCity(city, config, pxPerMm);
  int w = min(full.width, round(p.getJSONArray("proof_mm").getFloat(0) * pxPerMm));
  int h = min(full.height, round(p.getJSONArray("proof_mm").getFloat(1) * pxPerMm));
  // Centred on the main axis, with buildings, sky and some water.
  int x = constrain(round(city.axis * pxPerMm) - w / 2, 0, full.width - w);
  int y = constrain(round(city.horizon * pxPerMm) - round(h * 0.82f), 0, full.height - h);
  return export(folder, "proof", full.get(x, y, w, h), dpi, printFormats());
}

String[] printFormats() {
  JSONArray a = config.getJSONObject("print").getJSONArray("formats");
  String[] result = new String[a.size()];
  for (int i = 0; i < result.length; i++) result[i] = a.getString(i);
  return result;
}

// Writes the image in all formats plus a sidecar. Returns the file name without extension.
String export(String folder, String kind, PImage image, float dpi, String[] formats) {
  File dir = new File(folder);
  if (!dir.isDirectory() && !dir.mkdirs()) {
    throw new RuntimeException("Cannot write to folder: " + folder);
  }
  String base = freeName(dir, "skyline_" + config.getInt("seed") + "_"
    + round(city.pageW) + "x" + round(city.pageH) + "mm_" + kind);
  JSONArray files = new JSONArray();
  try {
    BufferedImage rgb = asRgb(image);
    for (String format : formats) {
      File file = new File(dir, base + "." + format);
      if (format.equals("tiff")) {
        writeTiff(rgb, file, dpi);
      } else {
        writePng(rgb, file, dpi);
      }
      JSONObject entry = new JSONObject();
      entry.setString("name", file.getName());
      entry.setString("sha256", sha256(file));
      files.append(entry);
    }
  } catch (IOException e) {
    throw new RuntimeException(e.getMessage(), e);
  }
  writeSidecar(dir, base, kind, image.width, image.height, dpi, files);
  return base;
}

void writeSidecar(File dir, String base, String kind, int w, int h, float dpi, JSONArray files) {
  JSONObject sidecar = new JSONObject();
  sidecar.setString("generator", GENERATOR_VERSION);
  sidecar.setString("kind", kind);
  sidecar.setInt("width_px", w);
  sidecar.setInt("height_px", h);
  if (dpi > 0) sidecar.setFloat("dpi", dpi);
  sidecar.setJSONArray("files", files);
  sidecar.setJSONObject("config", resolvedConfig());
  if (!saveJSONObject(sidecar, new File(dir, base + ".json").getAbsolutePath())) {
    throw new RuntimeException("Could not write the sidecar");
  }
}

// Appends a number so that no earlier export is overwritten.
String freeName(File dir, String base) {
  String name = base;
  for (int i = 2; new File(dir, name + ".json").exists(); i++) {
    name = base + "_" + i;
  }
  return name;
}

// View of the pixels without alpha channel and without copying, which saves about 200 MB at A2.
BufferedImage asRgb(PImage image) {
  image.loadPixels();
  int[] masks = { 0xFF0000, 0xFF00, 0xFF };
  DataBufferInt data = new DataBufferInt(image.pixels, image.pixels.length);
  WritableRaster raster = Raster.createPackedRaster(data, image.width, image.height, image.width, masks, new Point(0, 0));
  return new BufferedImage(new DirectColorModel(24, masks[0], masks[1], masks[2]), raster, false, null);
}

byte[] srgbProfile() {
  return ICC_Profile.getInstance(ColorSpace.CS_sRGB).getData();
}

void writeTiff(BufferedImage image, File file, float dpi) throws IOException {
  ImageWriter writer = ImageIO.getImageWritersByFormatName("tiff").next();
  ImageWriteParam param = writer.getDefaultWriteParam();
  param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
  param.setCompressionType("LZW");
  IIOMetadata meta = writer.getDefaultImageMetadata(ImageTypeSpecifier.createFromRenderedImage(image), param);
  TIFFDirectory dir = TIFFDirectory.createFromMetadata(meta);
  BaselineTIFFTagSet tags = BaselineTIFFTagSet.getInstance();
  long[][] resolution = { { round(dpi * 1000), 1000 } };
  dir.addTIFFField(new TIFFField(tags.getTag(BaselineTIFFTagSet.TAG_X_RESOLUTION), TIFFTag.TIFF_RATIONAL, 1, resolution));
  dir.addTIFFField(new TIFFField(tags.getTag(BaselineTIFFTagSet.TAG_Y_RESOLUTION), TIFFTag.TIFF_RATIONAL, 1, resolution));
  dir.addTIFFField(new TIFFField(tags.getTag(BaselineTIFFTagSet.TAG_RESOLUTION_UNIT), BaselineTIFFTagSet.RESOLUTION_UNIT_INCH));
  byte[] icc = srgbProfile();
  dir.addTIFFField(new TIFFField(tags.getTag(BaselineTIFFTagSet.TAG_ICC_PROFILE), TIFFTag.TIFF_UNDEFINED, icc.length, icc));
  write(writer, new IIOImage(image, null, dir.getAsMetadata()), param, file);
}

void writePng(BufferedImage image, File file, float dpi) throws IOException {
  ImageWriter writer = ImageIO.getImageWritersByFormatName("png").next();
  ImageWriteParam param = writer.getDefaultWriteParam();
  IIOMetadata meta = writer.getDefaultImageMetadata(ImageTypeSpecifier.createFromRenderedImage(image), param);
  String format = "javax_imageio_png_1.0";
  IIOMetadataNode root = new IIOMetadataNode(format);
  IIOMetadataNode phys = new IIOMetadataNode("pHYs");
  String perMeter = str(round(dpi / MM_PER_INCH * 1000));
  phys.setAttribute("pixelsPerUnitXAxis", perMeter);
  phys.setAttribute("pixelsPerUnitYAxis", perMeter);
  phys.setAttribute("unitSpecifier", "meter");
  root.appendChild(phys);
  ByteArrayOutputStream packed = new ByteArrayOutputStream();
  DeflaterOutputStream deflater = new DeflaterOutputStream(packed);
  deflater.write(srgbProfile());
  deflater.close();
  IIOMetadataNode icc = new IIOMetadataNode("iCCP");
  icc.setAttribute("profileName", "sRGB");
  icc.setAttribute("compressionMethod", "deflate");
  icc.setUserObject(packed.toByteArray());
  root.appendChild(icc);
  meta.mergeTree(format, root);
  write(writer, new IIOImage(image, null, meta), param, file);
}

void write(ImageWriter writer, IIOImage image, ImageWriteParam param, File file) throws IOException {
  ImageOutputStream out = ImageIO.createImageOutputStream(file);
  if (out == null) {
    throw new IOException("Cannot write file: " + file);
  }
  try {
    writer.setOutput(out);
    writer.write(null, image, param);
  } finally {
    out.close();
    writer.dispose();
  }
}

// Replaces every "auto" with the choice that was made. This keeps a sidecar valid
// even when palettes or hero buildings are added later.
JSONObject resolvedConfig() {
  JSONObject c = copyOf(config);
  Look look = new Look(city, config);
  c.getJSONObject("composition").setString("profile", city.profile);
  c.getJSONObject("composition").setString("disc", city.discR > 0 ? "on" : "none");
  c.getJSONObject("hero").setString("type", city.hero == null ? "none" : city.hero.type);
  JSONObject scene = c.getJSONObject("scene");
  scene.setString("bridge", city.scene.bridge);
  scene.setString("ferris_wheel", city.scene.wheel ? "on" : "none");
  scene.setString("ship", city.scene.ship ? "on" : "none");
  scene.setString("sky", city.air.object);
  scene.setString("clouds", city.air.clouds.isEmpty() ? "none" : "on");
  c.getJSONObject("look").setString("palette", look.paletteName);
  c.getJSONObject("look").setString("light", look.lightFromLeft ? "left" : "right");
  c.getJSONObject("label").setString("text", labelText(city, c.getJSONObject("label")));
  return c;
}

String sha256(File file) {
  try {
    java.security.MessageDigest digest = java.security.MessageDigest.getInstance("SHA-256");
    java.io.InputStream in = new java.io.FileInputStream(file);
    try {
      byte[] buffer = new byte[1 << 16];
      for (int n = in.read(buffer); n > 0; n = in.read(buffer)) digest.update(buffer, 0, n);
    } finally {
      in.close();
    }
    StringBuilder s = new StringBuilder();
    for (byte d : digest.digest()) s.append(String.format("%02x", d));
    return s.toString();
  } catch (java.security.GeneralSecurityException e) {
    throw new RuntimeException(e);
  } catch (IOException e) {
    throw new RuntimeException(e.getMessage(), e);
  }
}
