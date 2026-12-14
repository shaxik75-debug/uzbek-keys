package uz.uzbekkeys;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.media.AudioManager;
import android.os.Bundle;
import android.provider.Settings;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.CompoundButton;
import android.widget.EditText;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.RadioButton;
import android.widget.RadioGroup;
import android.widget.ScrollView;
import android.widget.SeekBar;
import android.widget.TextView;
import android.widget.Toast;

import java.util.HashMap;

/**
 * Setup screen: turn the keyboard on, keyboards, look, typing settings, try it, what's new, updates.
 * The language of this screen is chosen at the top: Özbekça, Русский, English. by işax
 */
public class MainActivity extends Activity {

    private static final int GREEN = 0xFF29923F;
    private static final String AUTHOR = "by işax";

    private static final String[] PAINT_LAT = {"qwertyuiop", "asdfghjkl'", "zxcvbnm"};
    private static final String[] PAINT_UZC = {"йцукенгшўзх", "фқвапролджэ", "ячсмитғбюҳ"};
    private static final String[] PAINT_RU = {"йцукенгшщзх", "фывапролджэ", "ячсмитьбю"};
    private static final String[][] PAINT_SPECIAL = {
            {"SHIFT", "⇧"}, {"DEL", "⌫"}, {"SYM1", "123"}, {"LANG", "🌐"},
            {"EMOJI", "😊"}, {"TOGGLE", "öğ"}, {"SPACE", "___"}, {"RET", "↵"}
    };

    private interface IntCb {
        void on(int v);
    }

    private KeyPrefs kp;
    private int ui = 1;
    private TextView status;
    private TextView updateText;
    private TextView newText;
    private TextView updateHeading;
    private Button downloadButton;
    private ScrollView scroll;
    private LinearLayout colorBox;
    private int paintLayout = 0;

    /** Text in the language chosen at the top of the screen. */
    private String t(String uz, String ru, String en) {
        return ui == 0 ? uz : (ui == 2 ? en : ru);
    }

    private String[] t(String[] uz, String[] ru, String[] en) {
        return ui == 0 ? uz : (ui == 2 ? en : ru);
    }

    private int dp(float v) {
        return (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, getResources().getDisplayMetrics());
    }

    private TextView text(LinearLayout parent, String s, int sp) {
        TextView tv = new TextView(this);
        tv.setText(s);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        tv.setPadding(0, dp(4), 0, dp(4));
        tv.setLineSpacing(0, 1.15f);
        parent.addView(tv);
        return tv;
    }

    private TextView heading(LinearLayout parent, String s) {
        TextView tv = text(parent, s, 18);
        tv.setTypeface(Typeface.DEFAULT_BOLD);
        tv.setTextColor(GREEN);
        tv.setPadding(0, dp(18), 0, dp(4));
        return tv;
    }

    private void steps(LinearLayout parent, String... items) {
        for (int i = 0; i < items.length; i++) {
            text(parent, (i + 1) + ".  " + items[i], 15);
        }
    }

    private Button button(LinearLayout parent, String s, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(s);
        b.setAllCaps(false);
        b.setOnClickListener(l);
        parent.addView(b, new LinearLayout.LayoutParams(-1, -2));
        return b;
    }

    private CheckBox check(LinearLayout parent, String s, boolean on, CompoundButton.OnCheckedChangeListener l) {
        CheckBox cb = new CheckBox(this);
        cb.setText(s);
        cb.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
        cb.setChecked(on);
        cb.setOnCheckedChangeListener(l);
        cb.setPadding(dp(4), dp(6), 0, dp(6));
        parent.addView(cb);
        return cb;
    }

    /** A row of radio buttons; cb gets the index of the chosen one. */
    private void choice(LinearLayout parent, String title, String[] labels, int selected, final IntCb cb) {
        TextView tv = text(parent, title, 15);
        tv.setPadding(0, dp(12), 0, 0);
        HorizontalScrollView hs = new HorizontalScrollView(this);
        hs.setHorizontalScrollBarEnabled(false);
        RadioGroup g = new RadioGroup(this);
        g.setOrientation(LinearLayout.HORIZONTAL);
        final int[] ids = new int[labels.length];
        for (int i = 0; i < labels.length; i++) {
            RadioButton rb = new RadioButton(this);
            rb.setText(labels[i]);
            rb.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
            rb.setPadding(0, 0, dp(12), 0);
            ids[i] = View.generateViewId();
            rb.setId(ids[i]);
            g.addView(rb);
        }
        if (selected >= 0 && selected < ids.length) g.check(ids[selected]);
        g.setOnCheckedChangeListener((group, checkedId) -> {
            for (int i = 0; i < ids.length; i++) {
                if (ids[i] == checkedId) cb.on(i);
            }
        });
        hs.addView(g);
        parent.addView(hs);
    }

    /** Colour circles; cb gets the chosen colour. */
    private void swatches(LinearLayout parent, int selected, final IntCb cb) {
        HorizontalScrollView hs = new HorizontalScrollView(this);
        hs.setHorizontalScrollBarEnabled(false);
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        for (final int c : KeyPrefs.SWATCHES) {
            View v = new View(this);
            GradientDrawable d = new GradientDrawable();
            d.setShape(GradientDrawable.OVAL);
            d.setColor(c);
            boolean on = c == selected;
            d.setStroke(dp(on ? 3 : 1), on ? 0xFF0A84FF : 0x55000000);
            v.setBackground(d);
            v.setOnClickListener(x -> cb.on(c));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(dp(34), dp(34));
            lp.setMargins(0, dp(4), dp(8), dp(4));
            row.addView(v, lp);
        }
        hs.addView(row);
        parent.addView(hs);
    }

    /** Özb / Рус / Eng buttons at the top: the language of this screen. */
    private void languageButtons(LinearLayout parent) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_HORIZONTAL);
        String[] names = {"Özb", "Рус", "Eng"};
        for (int i = 0; i < names.length; i++) {
            final int idx = i;
            Button b = new Button(this);
            b.setText(names[i]);
            b.setAllCaps(false);
            b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
            GradientDrawable d = new GradientDrawable();
            d.setCornerRadius(dp(18));
            if (i == ui) {
                d.setColor(GREEN);
                b.setTextColor(0xFFFFFFFF);
                b.setTypeface(Typeface.DEFAULT_BOLD);
            } else {
                d.setColor(0x00000000);
                d.setStroke(dp(1), GREEN);
                b.setTextColor(GREEN);
            }
            b.setBackground(d);
            b.setOnClickListener(v -> {
                if (idx == ui) return;
                kp.putInt("ui", idx);
                recreate();
            });
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(dp(78), dp(38));
            lp.setMargins(dp(4), 0, dp(4), 0);
            row.addView(b, lp);
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.setMargins(0, 0, 0, dp(12));
        parent.addView(row, lp);
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        kp = new KeyPrefs(this);
        ui = kp.ui();
        ScrollView sv = new ScrollView(this);
        scroll = sv;
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        int pad = dp(20);
        l.setPadding(pad, pad, pad, pad);
        sv.addView(l);

        languageButtons(l);

        TextView logo = text(l, "ö ğ ş ç", 40);
        logo.setTextColor(GREEN);
        logo.setTypeface(Typeface.DEFAULT_BOLD);
        logo.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView title = text(l, "Uzbek Keys " + Updater.localName(this), 24);
        title.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView sub = text(l, t("Özbek harflari uçun klaviatura", "Клавиатура для узбекских букв",
                "Keyboard for Uzbek letters"), 15);
        sub.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView author = text(l, AUTHOR, 15);
        author.setGravity(Gravity.CENTER_HORIZONTAL);
        author.setTypeface(Typeface.DEFAULT_BOLD);
        author.setTextColor(GREEN);

        // ---- turn on
        heading(l, t("Yoqiş", "Как включить", "Turn on"));
        status = text(l, "", 16);
        button(l, t("1. Klaviaturani yoqiş", "1. Включить клавиатуру", "1. Enable the keyboard"),
                v -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        button(l, t("2. Klaviaturani tanlaş", "2. Выбрать клавиатуру", "2. Choose the keyboard"), v -> {
            InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
            if (imm != null) imm.showInputMethodPicker();
        });

        // ---- keyboards
        heading(l, t("Klaviaturalar", "Клавиатуры", "Keyboards"));
        text(l, t("Keraklilarini belgilang. Bayroqli tugma ular orasida almaştiradi.",
                "Отметьте нужные. Кнопка с флагом переключает между ними.",
                "Tick the ones you need. The flag key switches between them."), 14);
        for (int i = 0; i < KeyPrefs.LANG_IDS.length; i++) {
            final String id = KeyPrefs.LANG_IDS[i];
            if (!KeyPrefs.isAvailable(id)) continue;
            check(l, KeyPrefs.LANG_FLAGS[i] + "  " + KeyPrefs.LANG_NAMES[i] + "   (" + KeyPrefs.LANG_DESC[i] + ")",
                    kp.isLangOn(id), (b, on) -> {
                        if (!kp.setLangOn(id, on)) {
                            b.setChecked(true);
                            Toast.makeText(this, t("Hech bölmasa bitta klaviatura kerak",
                                    "Нужна хотя бы одна клавиатура", "At least one keyboard is needed"),
                                    Toast.LENGTH_SHORT).show();
                        }
                    });
        }

        // ---- look
        heading(l, t("Körinişi", "Внешний вид", "Look"));
        choice(l, t("Tugmalar rangi", "Цвет клавиш", "Key colour"),
                t(new String[]{"Apple", "Bir rang", "Kamalak", "Har biri özgaça"},
                        new String[]{"Apple", "Один цвет", "Радуга", "Каждая своя"},
                        new String[]{"Apple", "One colour", "Rainbow", "Each its own"}),
                kp.colorMode(), v -> {
                    kp.putInt("cmode", v);
                    refreshColors();
                });
        colorBox = new LinearLayout(this);
        colorBox.setOrientation(LinearLayout.VERTICAL);
        l.addView(colorBox);
        refreshColors();

        final String trTitle = t("Tugmalar şaffofligi", "Прозрачность клавиш", "Key transparency");
        final TextView trText = text(l, trTitle + ": " + kp.transparency() + "%", 15);
        trText.setPadding(0, dp(12), 0, 0);
        SeekBar tr = new SeekBar(this);
        tr.setMax(90);
        tr.setProgress(kp.transparency());
        tr.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            @Override
            public void onProgressChanged(SeekBar s, int v, boolean fromUser) {
                trText.setText(trTitle + ": " + v + "%");
            }

            @Override
            public void onStartTrackingTouch(SeekBar s) {
            }

            @Override
            public void onStopTrackingTouch(SeekBar s) {
                kp.putInt("transp", s.getProgress());
            }
        });
        l.addView(tr, new LinearLayout.LayoutParams(-1, -2));

        choice(l, t("Tugmalar şakli", "Форма клавиш", "Key shape"),
                t(new String[]{"Apple", "Yumaloq burçak", "Dumaloq"},
                        new String[]{"Apple", "Скруглённые", "Круглые"},
                        new String[]{"Apple", "Rounded", "Round"}),
                kp.shape(), v -> kp.putInt("shape", v));
        choice(l, t("Tugmalar balandligi", "Высота клавиш", "Key height"),
                t(new String[]{"Past", "Örta", "Baland"},
                        new String[]{"Низкая", "Средняя", "Высокая"},
                        new String[]{"Low", "Medium", "High"}),
                kp.height(), v -> kp.putInt("height", v));
        int w = 1;
        for (int i = 0; i < KeyPrefs.WEIGHTS.length; i++) {
            if (KeyPrefs.WEIGHTS[i] == kp.weight()) w = i;
        }
        choice(l, t("Harflar qalinligi", "Жирность клавиш", "Letter weight"),
                t(new String[]{"Ingiçka", "Oddiy", "Örta", "Qalin"},
                        new String[]{"Тонкий", "Обычный", "Средний", "Жирный"},
                        new String[]{"Light", "Regular", "Medium", "Bold"}),
                w, v -> kp.putInt("weight", KeyPrefs.WEIGHTS[v]));
        choice(l, t("Mavzu", "Тема", "Theme"),
                t(new String[]{"Telefondagidek", "Yoruğ", "Qoronği"},
                        new String[]{"Как в телефоне", "Светлая", "Тёмная"},
                        new String[]{"Like the phone", "Light", "Dark"}),
                kp.theme(), v -> kp.putInt("theme", v));

        // ---- typing
        heading(l, t("Yoziş", "Ввод", "Typing"));
        check(l, t("Harflarni almaştiriş (o' → ö, sh → ş)", "Замена букв (o' → ö, sh → ş)",
                "Replace letters (o' → ö, sh → ş)"), kp.replace(), (b, on) -> kp.setReplace(on));
        check(l, t("Tezkor iboralar", "Быстрые фразы", "Quick phrases")
                        + "\naa, Aa, AA → Assalomu Alaykum · vv → Va Alaykum Assalom · rr → Rahmat",
                kp.phrases(), (b, on) -> kp.putBool("phrases", on));
        check(l, t("Söz takliflari", "Подсказки слов", "Word suggestions"), kp.suggest(),
                (b, on) -> kp.putBool("suggest", on));
        final String volTitle = t("Ovoz balandligi", "Громкость звука клавиш", "Key click volume");
        final TextView volText = text(l, volTitle + ": " + kp.volume() + "%", 15);
        volText.setPadding(0, dp(12), 0, 0);
        SeekBar sb = new SeekBar(this);
        sb.setMax(100);
        sb.setProgress(kp.volume());
        sb.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            @Override
            public void onProgressChanged(SeekBar s, int v, boolean fromUser) {
                volText.setText(volTitle + ": " + v + "%");
            }

            @Override
            public void onStartTrackingTouch(SeekBar s) {
            }

            @Override
            public void onStopTrackingTouch(SeekBar s) {
                int v = s.getProgress();
                kp.putInt("volume", v);
                AudioManager am = (AudioManager) getSystemService(AUDIO_SERVICE);
                if (am != null && v > 0) am.playSoundEffect(AudioManager.FX_KEYPRESS_STANDARD, v / 100f);
            }
        });
        l.addView(sb, new LinearLayout.LayoutParams(-1, -2));
        button(l, t("Söz xotirasini tozalaş", "Очистить память слов", "Clear word memory"), v -> {
            kp.clearWordMemory(this);
            Toast.makeText(this, t("Tozalandi", "Очищено", "Cleared"), Toast.LENGTH_SHORT).show();
        });

        // ---- how to use
        heading(l, t("Qanday foydalaniş", "Как пользоваться", "How to use"));
        if (ui == 0) {
            steps(l,
                    "Odatdagidek yozing — harflar özi almaşadi:\no' → ö    g' → ğ    sh → ş    ch → ç",
                    "aa + probel → Assalomu Alaykum\nvv + probel → Va Alaykum Assalom\nrr + probel → Rahmat\n(Aa va AA ham işlaydi)",
                    "Almaşiş kerak bölmasa (masalan, inglizça «sh») — darhol ⌫ ni bosing.",
                    "Bayroqli tugma (🇺🇿 YA) — klaviaturani almaştiradi. Bosib tursangiz — telefondagi boşqa klaviaturalar.",
                    "😊 — smayliklar. «öğ» tugmasi — almaşişni yoqadi / öçiradi.",
                    "Klaviatura köp yozgan sözlaringizni eslab qoladi va tepada taklif qiladi.",
                    "o, g, s, c ni bosib turing — ö, ğ, ş, ç. Ruscha: е ni bosib turing — ё, ь — ъ.",
                    "Ikki marta probel — nuqta. Probelni bosib turib suring — kursor yuradi.");
        } else if (ui == 2) {
            steps(l,
                    "Type as usual — the letters change by themselves:\no' → ö    g' → ğ    sh → ş    ch → ç",
                    "aa + space → Assalomu Alaykum\nvv + space → Va Alaykum Assalom\nrr + space → Rahmat\n(Aa and AA work too)",
                    "Don't want the change (for example English «sh»)? Tap ⌫ right away.",
                    "The flag key (🇺🇿 YA) switches the keyboard. Hold it for the phone's other keyboards.",
                    "😊 — emoji. The «öğ» key turns the replacement on and off.",
                    "The keyboard remembers the words you type often and suggests them at the top.",
                    "Hold o, g, s, c for ö, ğ, ş, ç. Russian: hold е for ё, ь for ъ.",
                    "Double space types a full stop. Hold the space bar and slide to move the cursor.");
        } else {
            steps(l,
                    "Пишите как обычно — буквы меняются сами:\no' → ö    g' → ğ    sh → ş    ch → ç",
                    "aa + пробел → Assalomu Alaykum\nvv + пробел → Va Alaykum Assalom\nrr + пробел → Rahmat\n(работают и Aa, AA)",
                    "Если замена не нужна (например, английское «sh») — сразу нажмите ⌫.",
                    "Кнопка с флагом (🇺🇿 YA) — сменить клавиатуру. Если удерживать — другие клавиатуры телефона.",
                    "😊 — смайлики. Кнопка «öğ» — включить / выключить замену.",
                    "Клавиатура запоминает ваши частые слова и подсказывает их сверху.",
                    "Удерживайте o, g, s, c — ö, ğ, ş, ç. В русской: удерживайте е — ё, ь — ъ.",
                    "Два пробела — точка. Удерживайте пробел и ведите пальцем — курсор.");
        }

        heading(l, t("Sinab köring", "Проверка", "Try it"));
        EditText test = new EditText(this);
        test.setHint(t("Bu yerda yozing", "Пишите здесь", "Type here"));
        test.setMinLines(3);
        l.addView(test, new LinearLayout.LayoutParams(-1, -2));

        // ---- updates
        updateHeading = heading(l, t("Yangilaniş", "Обновления", "Updates"));
        updateText = text(l, "", 14);
        newText = text(l, "", 14);
        newText.setVisibility(View.GONE);
        button(l, t("Yangilanişni tekşiriş", "Проверить обновления", "Check for updates"), v -> checkUpdate());
        downloadButton = button(l, t("Yuklab oliş", "Скачать обновление", "Download the update"),
                v -> Updater.openDownload(MainActivity.this));
        downloadButton.setVisibility(View.GONE);

        String mine = Updater.localWhatsNew(this);
        if (mine.length() > 0) {
            heading(l, t("Yangiliklar", "Что нового", "What's new") + " (" + Updater.localName(this) + ")");
            text(l, mine, 14);
        }

        TextView footer = text(l, "Uzbek Keys " + Updater.localName(this) + "  ·  " + AUTHOR, 13);
        footer.setGravity(Gravity.CENTER_HORIZONTAL);
        footer.setPadding(0, dp(24), 0, dp(8));

        setContentView(sv);
        checkUpdate();
    }

    // ---------------------------------------------------------------- key colours

    private void refreshColors() {
        colorBox.removeAllViews();
        int mode = kp.colorMode();
        if (mode == KeyPrefs.COLOR_APPLE) {
            text(colorBox, t("Apple kabi.", "Как у Apple.", "Like Apple."), 14);
        } else if (mode == KeyPrefs.COLOR_RAINBOW) {
            text(colorBox, t("Har bir tugma özgaça rangda.", "Все клавиши разного цвета.",
                    "Every key has its own colour."), 14);
        } else if (mode == KeyPrefs.COLOR_ONE) {
            text(colorBox, t("Harflar", "Буквы", "Letters"), 14);
            swatches(colorBox, kp.oneColor(), v -> {
                kp.putInt("one", v);
                refreshColors();
            });
            text(colorBox, t("Xizmat tugmalari (⇧ ⌫ 123 ↵)", "Служебные клавиши (⇧ ⌫ 123 ↵)",
                    "Function keys (⇧ ⌫ 123 ↵)"), 14);
            swatches(colorBox, kp.oneSpecial(), v -> {
                kp.putInt("oneSp", v);
                refreshColors();
            });
        } else {
            text(colorBox, t("1. Rangni tanlang", "1. Выберите цвет", "1. Pick a colour"), 14);
            swatches(colorBox, kp.brush(), v -> {
                kp.putInt("brush", v);
                refreshColors();
            });
            text(colorBox, t("2. Tugmaga bosing — u böyaladi", "2. Нажмите на клавишу — она окрасится",
                    "2. Tap a key to paint it"), 14);
            choice(colorBox, t("Klaviatura", "Раскладка", "Layout"),
                    new String[]{t("Lotin", "Латиница", "Latin"), "Ўзбекча", "Русский"},
                    paintLayout, v -> {
                        paintLayout = v;
                        refreshColors();
                    });
            paintGrid(colorBox);
            button(colorBox, t("Ranglarni tiklaş", "Сбросить цвета", "Reset colours"), v -> {
                kp.clearCustomColors();
                refreshColors();
            });
        }
    }

    private void paintGrid(LinearLayout parent) {
        String[] rows = paintLayout == 1 ? PAINT_UZC : (paintLayout == 2 ? PAINT_RU : PAINT_LAT);
        HashMap<String, Integer> custom = kp.customColors();
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setBackgroundColor(0xFFD3D6DC);
        box.setPadding(dp(3), dp(6), dp(3), dp(6));
        for (String r : rows) {
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            for (int i = 0; i < r.length(); i++) {
                String ch = String.valueOf(r.charAt(i));
                row.addView(paintKey(ch, ch, custom), keyLp(1));
            }
            box.addView(row);
        }
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        for (String[] s : PAINT_SPECIAL) {
            row.addView(paintKey(s[0], s[1], custom), keyLp(s[0].equals("SPACE") ? 2.2f : 1));
        }
        box.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.setMargins(0, dp(6), 0, dp(6));
        parent.addView(box, lp);
    }

    private LinearLayout.LayoutParams keyLp(float weight) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, -2, weight);
        lp.setMargins(dp(2), dp(3), dp(2), dp(3));
        return lp;
    }

    private TextView paintKey(final String id, String label, HashMap<String, Integer> custom) {
        TextView tv = new TextView(this);
        tv.setText(label);
        tv.setGravity(Gravity.CENTER);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15);
        tv.setSingleLine(true);
        Integer c = custom.get(id);
        int bg = c != null ? c : 0xFFFFFFFF;
        GradientDrawable d = new GradientDrawable();
        d.setCornerRadius(dp(5));
        d.setColor(bg);
        tv.setBackground(d);
        tv.setTextColor(KeyPrefs.textOn(bg));
        tv.setPadding(0, dp(9), 0, dp(9));
        tv.setOnClickListener(v -> {
            kp.setCustomColor(id, kp.brush());
            refreshColors();
        });
        return tv;
    }

    // ---------------------------------------------------------------- status and updates

    @Override
    protected void onResume() {
        super.onResume();
        refreshStatus();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) refreshStatus();
    }

    private void refreshStatus() {
        InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        boolean on = false;
        if (imm != null) {
            for (InputMethodInfo info : imm.getEnabledInputMethodList()) {
                if (info.getPackageName().equals(getPackageName())) on = true;
            }
        }
        String current = Settings.Secure.getString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD);
        boolean chosen = current != null && current.startsWith(getPackageName() + "/");
        String s;
        if (!on) {
            s = t("⚠ Klaviatura yoqilmagan — 1 ni bosing", "⚠ Клавиатура не включена — нажмите 1",
                    "⚠ The keyboard is off — tap 1");
        } else if (!chosen) {
            s = t("⚠ Klaviatura tanlanmagan — 2 ni bosing", "⚠ Клавиатура не выбрана — нажмите 2",
                    "⚠ The keyboard isn't chosen — tap 2");
        } else {
            s = t("✅ Hammasi tayyor", "✅ Всё готово", "✅ All set");
        }
        status.setText(s);
    }

    /** Shows what the new build adds or fixes, above the download button. */
    private void showRemoteWhatsNew() {
        Updater.fetchWhatsNew(this, txt -> {
            if (txt == null || txt.length() == 0) {
                newText.setVisibility(View.GONE);
                return;
            }
            newText.setText(t("Yangi versiyada:", "В новой версии:", "In the new version:") + "\n" + txt);
            newText.setVisibility(View.VISIBLE);
        });
    }

    private void checkUpdate() {
        updateText.setText(t("Tekşirilmoqda…", "Проверяю…", "Checking…"));
        Updater.check(this, (remote, local) -> {
            if (remote < 0) {
                updateText.setText(t("Internet yöq", "Нет связи с сервером обновлений",
                        "No connection to the update server"));
                downloadButton.setVisibility(View.GONE);
                newText.setVisibility(View.GONE);
            } else if (remote > local) {
                updateText.setText(t("Yangi versiya: " + remote + " (sizda " + local + ")",
                        "Есть новая версия: " + remote + " (у вас " + local + ")",
                        "New version: " + remote + " (you have " + local + ")"));
                downloadButton.setVisibility(View.VISIBLE);
                showRemoteWhatsNew();
                scroll.post(() -> scroll.smoothScrollTo(0, updateHeading.getTop()));
            } else {
                updateText.setText(t("Eng söngi versiya (" + local + ")", "Последняя версия (" + local + ")",
                        "You have the latest version (" + local + ")"));
                downloadButton.setVisibility(View.GONE);
                newText.setVisibility(View.GONE);
            }
        });
    }
}
