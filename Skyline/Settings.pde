// Settings window next to the sketch. It uses Swing, which is part of Java, so no library is needed.
//
// The window never touches the config itself. It queues edits and commands, and the
// sketch applies them at the start of the next frame.

import java.awt.BorderLayout;
import java.awt.Component;
import java.awt.Dimension;
import java.awt.Font;
import java.awt.GridBagConstraints;
import java.awt.GridBagLayout;
import java.awt.GridLayout;
import java.awt.Insets;
import java.awt.Rectangle;
import java.util.LinkedHashMap;
import javax.swing.BorderFactory;
import javax.swing.JButton;
import javax.swing.JCheckBox;
import javax.swing.JComboBox;
import javax.swing.JComponent;
import javax.swing.JFrame;
import javax.swing.JLabel;
import javax.swing.JPanel;
import javax.swing.JScrollPane;
import javax.swing.JSlider;
import javax.swing.JSpinner;
import javax.swing.JTabbedPane;
import javax.swing.JTextField;
import javax.swing.SpinnerNumberModel;
import javax.swing.SwingUtilities;
import javax.swing.UIManager;
import javax.swing.event.DocumentEvent;
import javax.swing.event.DocumentListener;

SettingsWindow settingsWindow;
String shownConfig = "";      // config the window shows, to notice changes made elsewhere

// Waiting input. Only the latest value of a parameter counts, so dragging a slider never piles up.
final LinkedHashMap<String, Edit> queuedEdits = new LinkedHashMap<String, Edit>();
final ArrayList<String> queuedCommands = new ArrayList<String>();

class Edit {
  final String group, name;   // group is empty for top-level values
  final Object value;

  Edit(String group, String name, Object value) {
    this.group = group;
    this.name = name;
    this.value = value;
  }

  void apply(JSONObject c) {
    JSONObject target = group.isEmpty() ? c : c.getJSONObject(group);
    if (value instanceof Integer) target.setInt(name, (Integer) value);
    else if (value instanceof Double) target.setDouble(name, (Double) value);
    else if (value instanceof Boolean) target.setBoolean(name, (Boolean) value);
    else if (value instanceof JSONArray) target.setJSONArray(name, (JSONArray) value);
    else target.setString(name, (String) value);
  }

  boolean changesImage() {
    return !group.equals("animation") && !name.equals("dpi") && !name.equals("formats") && !name.equals("proof_mm");
  }
}

// Called from the Swing thread.
void queueEdit(Edit e) {
  synchronized (queuedEdits) {
    queuedEdits.put(e.group + "." + e.name, e);
    loop();
  }
}

void queueCommand(String name) {
  synchronized (queuedEdits) {
    queuedCommands.add(name);
    loop();
  }
}

// While files are being written, the config must not change.
boolean isBusy() {
  return pendingExport != 0 || (show != null && show.isFilm());
}

// Runs at the start of every frame.
void applySettingsInput() {
  ArrayList<Edit> edits;
  ArrayList<String> commands;
  synchronized (queuedEdits) {
    edits = new ArrayList<Edit>(queuedEdits.values());
    commands = new ArrayList<String>(queuedCommands);
    queuedEdits.clear();
    queuedCommands.clear();
  }
  if (edits.isEmpty() && commands.isEmpty()) return;
  if (isBusy()) {
    if (commands.contains("cancel") && show != null) show.stop("Stopped");
    shownConfig = "";
    return;
  }
  boolean wasPlaying = show != null;
  if (wasPlaying) show.stop("");
  if (!edits.isEmpty() && config != null) applyEdits(edits);
  for (String name : commands) {
    if (wasPlaying && name.equals("w")) continue;
    runCommand(name);
  }
}

void applyEdits(ArrayList<Edit> edits) {
  JSONObject before = copyOf(config);
  boolean imageChanged = false;
  try {
    for (Edit e : edits) {
      e.apply(config);
      imageChanged |= e.changesImage();
    }
    validate(config);
    if (imageChanged) rebuild();
    status = "";
    shownConfig = config.toString();
  } catch (RuntimeException e) {
    config = before;
    rebuild();
    status = "Setting not possible: " + e.getMessage();
    shownConfig = "";
  }
  if (imageChanged && sheet != null) {
    if (sheet.favorites) sheet = null;
    else refreshSheet();
  }
}

void runCommand(String name) {
  if (name.equals("save_startup")) {
    status = saveStartup(dataPath("config.json"));
  } else if (name.equals("load_startup")) {
    configPath = dataPath("config.json");
    loadConfig(configPath);
  } else if (name.equals("defaults")) {
    int seed = config == null ? 0 : config.getInt("seed");
    config = defaultConfig();
    if (city != null) config.setInt("seed", seed);
    status = "Default settings";
    sheet = null;
    rebuild();
  } else if (name.length() == 1) {
    keyCommand(name.charAt(0));
  }
}

// Writes the current settings to the config that loads on start. The previous file is kept as a backup.
String saveStartup(String path) {
  if (config == null) return "";
  File file = new File(path);
  try {
    if (file.exists()) {
      java.nio.file.Files.copy(file.toPath(), new File(file.getParentFile(), "config.previous.json").toPath(),
        java.nio.file.StandardCopyOption.REPLACE_EXISTING);
    }
  } catch (IOException e) {
    return "Could not save the settings: " + e.getMessage();
  }
  if (!saveJSONObject(config, path)) return "Could not save the settings";
  configPath = path;
  return "Saved. These settings load on the next start.";
}

// Runs at the end of every frame: keeps the window up to date and pauses the sketch when nothing is left to do.
void updateSettingsWindow() {
  if (settingsWindow == null) settingsWindow = new SettingsWindow((Component) surface.getNative());
  settingsWindow.setBusy(isBusy(), show != null && show.isFilm());
  if (config != null && show == null && !config.toString().equals(shownConfig)) {
    shownConfig = config.toString();
    settingsWindow.display(copyOf(config));
  }
  synchronized (queuedEdits) {
    if (queuedEdits.isEmpty() && queuedCommands.isEmpty() && show == null && pendingExport == 0) noLoop();
    else loop();
  }
}

// One parameter in the window.
abstract class Setting {
  abstract void display(JSONObject c);
}

class SettingsWindow {
  private final ArrayList<Setting> settings = new ArrayList<Setting>();
  private final ArrayList<JComponent> inputs = new ArrayList<JComponent>();
  private JFrame frame;
  private JButton film;
  private boolean loading = false;      // true while values are filled in, so that they do not count as edits
  private boolean busy = false, filming = false;

  SettingsWindow(final Component sketchCanvas) {
    onSwing(() -> build(sketchCanvas));
  }

  void toggle() {
    onSwing(() -> frame.setVisible(!frame.isVisible()));
  }

  void display(JSONObject c) {
    onSwing(() -> {
      loading = true;
      for (Setting s : settings) s.display(c);
      loading = false;
    });
  }

  void setBusy(boolean nowBusy, boolean nowFilming) {
    if (nowBusy == busy && nowFilming == filming) return;
    busy = nowBusy;
    filming = nowFilming;
    onSwing(() -> {
      for (JComponent input : inputs) input.setEnabled(!nowBusy);
      film.setEnabled(!nowBusy || nowFilming);
      film.setText(nowFilming ? "Cancel film" : "Save film");
    });
  }

  private void onSwing(Runnable task) {
    SwingUtilities.invokeLater(task);
  }

  private void build(Component sketchCanvas) {
    try {
      UIManager.setLookAndFeel(UIManager.getSystemLookAndFeelClassName());
    } catch (Exception e) {
      // The default look works as well.
    }
    JTabbedPane tabs = new JTabbedPane();
    tabs.addTab("Image", scrolling(imageForm()));
    tabs.addTab("Print and film", scrolling(outputForm()));
    JPanel content = new JPanel(new BorderLayout(0, 8));
    content.setBorder(BorderFactory.createEmptyBorder(8, 8, 8, 8));
    content.add(tabs, BorderLayout.CENTER);
    content.add(buttons(), BorderLayout.SOUTH);
    frame = new JFrame("Skyline settings");
    frame.setDefaultCloseOperation(JFrame.HIDE_ON_CLOSE);
    frame.setAutoRequestFocus(false);
    frame.setContentPane(content);
    frame.pack();
    place(sketchCanvas);
    frame.setVisible(true);
  }

  // Right of the sketch. If there is too little room, the sketch moves to the left first.
  private void place(Component sketchCanvas) {
    java.awt.Window sketch = SwingUtilities.getWindowAncestor(sketchCanvas);
    Rectangle s = sketch.getBounds();
    Rectangle screen = sketch.getGraphicsConfiguration().getBounds();
    Insets edge = sketch.getToolkit().getScreenInsets(sketch.getGraphicsConfiguration());
    int bottom = screen.y + screen.height - edge.bottom;
    int right = screen.x + screen.width - edge.right;
    int h = min(max(frame.getHeight(), s.height), bottom - screen.y - edge.top);
    int w = frame.getWidth();
    if (s.x + s.width + 8 + w > right) {
      s.x = max(screen.x, right - w - 8 - s.width);
      sketch.setLocation(s.x, s.y);
    }
    frame.setSize(w, h);
    frame.setLocation(max(screen.x, min(s.x + s.width + 8, right - w)), max(screen.y + edge.top, min(s.y, bottom - h)));
  }

  private JPanel imageForm() {
    Form f = new Form();
    f.heading("City");
    seedRow(f);
    f.number("Layers", "city", "layers", 1, 8, 1);
    f.number("Density", "city", "density", 0, 1, 0.01d);
    f.range("Building width", "city", "width_range", 0.02d, 0.5d, 0.01d, true);
    f.range("Building height", "city", "height_range", 0.02d, 0.8d, 0.01d, true);
    f.choice("Height profile", "composition", "profile", PROFILES);
    f.number("Horizon", "composition", "horizon", 0.5d, 0.95d, 0.01d);
    f.number("Main axis", "composition", "axis", 0.15d, 0.85d, 0.01d);
    f.choice("Hero building", "hero", "type", HEROES);
    f.number("Hero height", "hero", "height", 0.2d, 0.8d, 0.01d);
    f.heading("Extras");
    f.number("Chance if auto", "scene", "chance", 0, 1, 0.01d);
    f.choice("Bridge", "scene", "bridge", BRIDGES);
    f.choice("Ferris wheel", "scene", "ferris_wheel", SWITCHES);
    f.choice("Ship", "scene", "ship", SWITCHES);
    f.choice("In the sky", "scene", "sky", SKIES);
    f.choice("Clouds", "scene", "clouds", SWITCHES);
    f.choice("Disc", "composition", "disc", SWITCHES);
    f.heading("Look");
    f.choice("Palette", "look", "palette", PALETTES);
    f.choice("Light", "look", "light", LIGHTS);
    f.number("Haze", "look", "haze", 0, 1, 0.01d);
    f.number("Vignette", "look", "vignette", 0, 1, 0.01d);
    f.choice("Texture", "texture", "type", TEXTURES);
    f.number("Grain (mm)", "texture", "grain_mm", 0.05d, 5, 0.05d);
    f.number("Texture strength", "texture", "strength", 0, 0.5d, 0.01d);
    f.heading("Label");
    f.check("Show label", "label", "show");
    f.text("Text (auto = invented)", "label", "text");
    f.finish();
    return f.panel;
  }

  private JPanel outputForm() {
    Form f = new Form();
    f.heading("Print");
    f.number("Width (mm)", "print", "width_mm", 50, 2000, 1);
    f.number("Height (mm)", "print", "height_mm", 50, 2000, 1);
    f.number("Resolution (dpi)", "print", "dpi", 72, 1440, 1);
    formatsRow(f);
    f.range("Proof crop (mm)", "print", "proof_mm", 10, 2000, 1, false);
    f.heading("Growth film");
    f.number("Growth (seconds)", "animation", "seconds", 1, 120, 1);
    f.number("Still at the end (s)", "animation", "hold_seconds", 0, 60, 1);
    f.number("Frames per second", "animation", "fps", 10, 60, 1);
    f.number("Film height (px)", "animation", "height_px", 240, 4320, 10);
    f.finish();
    return f.panel;
  }

  private void seedRow(Form f) {
    final JSpinner seed = new JSpinner(new SpinnerNumberModel(0, Integer.MIN_VALUE, Integer.MAX_VALUE, 1));
    JSpinner.NumberEditor editor = new JSpinner.NumberEditor(seed, "0");
    editor.getTextField().setColumns(8);
    seed.setEditor(editor);
    seed.addChangeListener(e -> {
      if (!loading) queueEdit(new Edit("", "seed", ((Number) seed.getValue()).intValue()));
    });
    f.row("Seed", input(seed), button("Random", " "));
    settings.add(new Setting() {
      void display(JSONObject c) {
        seed.setValue(c.getInt("seed"));
      }
    });
  }

  private void formatsRow(Form f) {
    final JCheckBox[] boxes = new JCheckBox[FORMATS.length];
    JPanel line = new JPanel(new GridLayout(1, 0));
    for (int i = 0; i < FORMATS.length; i++) {
      final JCheckBox box = new JCheckBox(FORMATS[i].toUpperCase());
      boxes[i] = box;
      line.add(input(box));
      box.addActionListener(e -> {
        JSONArray chosen = new JSONArray();
        for (int n = 0; n < boxes.length; n++) {
          if (boxes[n].isSelected()) chosen.append(FORMATS[n]);
        }
        // At least one format stays selected.
        if (chosen.size() == 0) box.setSelected(true);
        else queueEdit(new Edit("print", "formats", chosen));
      });
    }
    f.row("File formats", line, null);
    settings.add(new Setting() {
      void display(JSONObject c) {
        String chosen = c.getJSONObject("print").getJSONArray("formats").toString();
        for (int i = 0; i < boxes.length; i++) boxes[i].setSelected(chosen.contains(FORMATS[i]));
      }
    });
  }

  private JPanel buttons() {
    JPanel p = new JPanel(new GridLayout(0, 3, 6, 6));
    p.add(button("Contact sheet", "k"));
    p.add(button("Favorites", "v"));
    p.add(button("Save favorite", "m"));
    p.add(button("Save preview", "s"));
    p.add(button("Save print", "d"));
    p.add(button("Save proof", "a"));
    p.add(button("Play growth", "w"));
    film = new JButton("Save film");
    film.addActionListener(e -> queueCommand(filming ? "cancel" : "f"));
    p.add(film);
    p.add(button("Open file ...", "o"));
    p.add(button("Save as startup", "save_startup"));
    p.add(button("Load startup", "load_startup"));
    p.add(button("Defaults", "defaults"));
    return p;
  }

  private JButton button(String text, final String command) {
    JButton b = new JButton(text);
    b.addActionListener(e -> queueCommand(command));
    input(b);
    return b;
  }

  // Registers a control that is disabled while files are written.
  private JComponent input(JComponent c) {
    inputs.add(c);
    return c;
  }

  private JScrollPane scrolling(JPanel form) {
    JPanel top = new JPanel(new BorderLayout());
    top.add(form, BorderLayout.NORTH);
    JScrollPane pane = new JScrollPane(top, JScrollPane.VERTICAL_SCROLLBAR_AS_NEEDED, JScrollPane.HORIZONTAL_SCROLLBAR_NEVER);
    pane.setBorder(BorderFactory.createEmptyBorder());
    pane.getVerticalScrollBar().setUnitIncrement(24);
    Dimension d = pane.getPreferredSize();
    pane.setPreferredSize(new Dimension(d.width + pane.getVerticalScrollBar().getPreferredSize().width, min(d.height, 560)));
    return pane;
  }

  // Lays out labeled rows: name, control, exact value.
  class Form {
    final JPanel panel = new JPanel(new GridBagLayout());
    private int line = 0;

    void heading(String text) {
      JLabel l = new JLabel(text);
      l.setFont(l.getFont().deriveFont(Font.BOLD));
      add(l, 0, 3, new Insets(line == 0 ? 8 : 16, 8, 4, 8));
      line++;
    }

    void row(String text, JComponent control, JComponent extra) {
      add(new JLabel(text), 0, 1, new Insets(2, 8, 2, 8));
      add(control, 1, extra == null ? 2 : 1, new Insets(2, 0, 2, 8));
      if (extra != null) add(extra, 2, 1, new Insets(2, 0, 2, 8));
      line++;
    }

    void finish() {
      add(new JLabel(" "), 0, 3, new Insets(0, 0, 0, 0));
    }

    private void add(JComponent c, int x, int columns, Insets space) {
      GridBagConstraints g = new GridBagConstraints();
      g.gridx = x;
      g.gridy = line;
      g.gridwidth = columns;
      g.insets = space;
      g.fill = GridBagConstraints.HORIZONTAL;
      g.anchor = GridBagConstraints.WEST;
      g.weightx = x == 1 ? 1 : 0;
      panel.add(c, g);
    }

    void number(String text, final String group, final String name, double low, double high, double step) {
      final Dial dial = new Dial(this, text, low, high, step);
      dial.onChange = () -> queueEdit(new Edit(group, name, dial.value()));
      settings.add(new Setting() {
        void display(JSONObject c) {
          dial.set(c.getJSONObject(group).getDouble(name));
        }
      });
    }

    // Two values in one array. If ordered, the first can never exceed the second.
    void range(String text, final String group, final String name, double low, double high, double step, final boolean ordered) {
      final Dial a = new Dial(this, text + (ordered ? " min" : " width"), low, high, step);
      final Dial b = new Dial(this, text + (ordered ? " max" : " height"), low, high, step);
      final Runnable send = () -> {
        JSONArray pair = new JSONArray();
        pair.setDouble(0, a.number());
        pair.setDouble(1, b.number());
        queueEdit(new Edit(group, name, pair));
      };
      a.onChange = () -> {
        if (ordered && a.number() > b.number()) b.setQuietly(a.number());
        send.run();
      };
      b.onChange = () -> {
        if (ordered && a.number() > b.number()) a.setQuietly(b.number());
        send.run();
      };
      settings.add(new Setting() {
        void display(JSONObject c) {
          JSONArray pair = c.getJSONObject(group).getJSONArray(name);
          a.set(pair.getDouble(0));
          b.set(pair.getDouble(1));
        }
      });
    }

    void choice(String text, final String group, final String name, final String[] options) {
      String[] readable = new String[options.length];
      for (int i = 0; i < options.length; i++) readable[i] = options[i].replace('_', ' ');
      final JComboBox<String> box = new JComboBox<String>(readable);
      box.setMaximumRowCount(options.length);
      box.addActionListener(e -> {
        if (!loading) queueEdit(new Edit(group, name, options[box.getSelectedIndex()]));
      });
      row(text, input(box), null);
      settings.add(new Setting() {
        void display(JSONObject c) {
          String value = c.getJSONObject(group).getString(name);
          for (int i = 0; i < options.length; i++) {
            if (options[i].equals(value)) box.setSelectedIndex(i);
          }
        }
      });
    }

    void check(String text, final String group, final String name) {
      final JCheckBox box = new JCheckBox();
      box.addActionListener(e -> queueEdit(new Edit(group, name, box.isSelected())));
      row(text, input(box), null);
      settings.add(new Setting() {
        void display(JSONObject c) {
          box.setSelected(c.getJSONObject(group).getBoolean(name));
        }
      });
    }

    void text(String text, final String group, final String name) {
      final JTextField field = new JTextField(12);
      field.getDocument().addDocumentListener(new DocumentListener() {
        public void insertUpdate(DocumentEvent e) {
          send();
        }
        public void removeUpdate(DocumentEvent e) {
          send();
        }
        public void changedUpdate(DocumentEvent e) {
        }
        private void send() {
          if (!loading) queueEdit(new Edit(group, name, field.getText()));
        }
      });
      row(text, input(field), null);
      settings.add(new Setting() {
        void display(JSONObject c) {
          String value = c.getJSONObject(group).getString(name);
          if (!field.getText().equals(value)) field.setText(value);
        }
      });
    }
  }

  // Processing reads 0.01 as a float, so the numbers of this window carry a "d" to stay exact.
  // A slider for quick changes together with a field for the exact value.
  class Dial {
    Runnable onChange;
    private final JSlider slider;
    private final JSpinner field;
    private final double low, step;
    private final boolean whole;
    private boolean linking = false;    // slider and field are being matched
    private boolean quiet = false;

    Dial(Form form, String text, double low, double high, double step) {
      this.low = low;
      this.step = step;
      whole = step >= 1;
      slider = new JSlider(0, (int) Math.round((high - low) / step), 0);
      field = new JSpinner(new SpinnerNumberModel(low, low, high, step));
      JSpinner.NumberEditor editor = new JSpinner.NumberEditor(field, whole ? "0.##" : "0.00##");
      editor.getTextField().setColumns(5);
      field.setEditor(editor);
      slider.addChangeListener(e -> {
        if (!linking) field.setValue(tidy(this.low + slider.getValue() * this.step));
      });
      field.addChangeListener(e -> {
        linking = true;
        slider.setValue((int) Math.round((number() - this.low) / this.step));
        linking = false;
        if (!loading && !quiet) onChange.run();
      });
      form.row(text, input(slider), input(field));
    }

    double number() {
      return ((Number) field.getValue()).doubleValue();
    }

    // Whole numbers stay integers in the config.
    Object value() {
      double v = number();
      if (whole && v == Math.rint(v)) return (int) v;
      return v;
    }

    void set(double v) {
      field.setValue(tidy(v));
    }

    void setQuietly(double v) {
      quiet = true;
      set(v);
      quiet = false;
    }

    private double tidy(double v) {
      return Math.round(v * 10000) / 10000d;
    }
  }
}
