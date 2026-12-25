using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using PixooFaces.Maker;
using Frame = PixooFaces.Maker.Frame;

namespace PixooFaces
{
    /// <summary>The tools on the left and the panel on the right.</summary>
    public sealed partial class MakerWindow
    {
        static readonly Key[] ToolKeys = { Key.P, Key.E, Key.F, Key.L, Key.R, Key.C, Key.I, Key.T, Key.S, Key.V };
        static readonly string[] ToolNames = { "Pencil", "Eraser", "Fill", "Line", "Box", "Circle", "Pick color", "Text", "Stamp", "Select" };
        static readonly string[] ToolShort = { "Pencil", "Eraser", "Fill", "Line", "Box", "Circle", "Pick", "Text", "Stamp", "Select" };
        static readonly string[] ToolHints = { "Draw freely. Right-click erases.", "Takes your drawing away. The background stays.", "Click an area to fill it with your color.", "Drag from one end to the other. Hold Shift for straight.", "Drag from corner to corner. Hold Shift for a square.", "Drag from corner to corner. Hold Shift for a round one.",
            "Click a color in your picture to use it.", "Type, then click where the words go.", "Choose one, then click where it goes.", "Drag a box around something, then drag it, or move it with the arrow keys." };
        readonly RadioButton[] tools = new RadioButton[10]; readonly RadioButton[] sizes = new RadioButton[4]; readonly RadioButton[] stampPicks = new RadioButton[Stamps.Names.Length];
        CheckBox mirrorX, mirrorY, gridOn; TextBox words; Tool beforePick; string stampName = "Heart"; bool stampFlip;

        static void OnPick(ToggleButton b, Action a) { b.Checked += delegate { a(); }; }
        static void OnSwitch(ToggleButton b, Action a) { b.Checked += delegate { a(); }; b.Unchecked += delegate { a(); }; }
        bool On(string name) { return Get<ToggleButton>(name).IsChecked == true; }
        Style Local(string key) { return (Style)Get<Grid>("Root").FindResource(key); }

        void SetUpTools()
        {
            var g = Get<UniformGrid>("Tools");
            for (int i = 0; i < tools.Length; i++)
            {
                var t = (Tool)i; var s = new StackPanel(); s.Children.Add(new PixelArt(Icons.Get(t.ToString()), 24)); s.Children.Add(new TextBlock { Text = ToolShort[i], HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 3, 0, 0) });
                var b = tools[i] = new RadioButton { Style = Local("Tool"), GroupName = "tool", Height = 52, Content = s, ToolTip = ToolNames[i] + " (" + ToolKeys[i] + ")" }; AutomationProperties.SetName(b, ToolNames[i]);
                OnPick(b, delegate { SetTool(t); }); g.Children.Add(b);
            }
            Func<string, string, string, CheckBox> toggle = delegate(string icon, string name, string tip) { var b = new CheckBox { Style = Local("IconToggle"), Height = 34, Content = new PixelArt(Icons.Get(icon), 24), ToolTip = tip }; AutomationProperties.SetName(b, name); Get<UniformGrid>("View").Children.Add(b); return b; };
            Action<string, string, string, Action> push = delegate(string icon, string name, string tip, Action go) { var b = new Button { Height = 34, Padding = new Thickness(0), Margin = new Thickness(2), Content = new PixelArt(Icons.Get(icon), 24), ToolTip = tip }; b.SetResourceReference(FrameworkElement.StyleProperty, "Quiet"); AutomationProperties.SetName(b, name); b.Click += delegate { go(); }; Get<UniformGrid>("View").Children.Add(b); };
            mirrorX = toggle("MirrorX", "Mirror sideways", "Mirror sideways: draw both halves at once (M)"); mirrorY = toggle("MirrorY", "Mirror up and down", "Mirror up and down (W)");
            gridOn = toggle("Grid", "Grid", "Grid (G)"); push("Fit", "Fit the window", "Fit the window (Ctrl+0)", delegate { canvas.SetZoom(1, null); });
            push("ZoomOut", "Zoom out", "Zoom out (Ctrl+wheel)", delegate { canvas.SetZoom(canvas.Zoom - 1, null); }); push("ZoomIn", "Zoom in", "Zoom in (Ctrl+wheel)", delegate { canvas.SetZoom(canvas.Zoom + 1, null); });
            OnSwitch(mirrorX, delegate { paint.MirrorX = mirrorX.IsChecked == true; Render(); }); OnSwitch(mirrorY, delegate { paint.MirrorY = mirrorY.IsChecked == true; Render(); });
            gridOn.IsChecked = true; OnSwitch(gridOn, delegate { canvas.Grid = gridOn.IsChecked == true; });

            for (int i = 0; i < 4; i++)
            {
                int n = i + 1; var b = sizes[i] = new RadioButton { Style = Local("Seg"), GroupName = "size", Content = new System.Windows.Shapes.Rectangle { Width = n * 4, Height = n * 4 }, Padding = new Thickness(0), Width = 36, ToolTip = n == 1 ? "1 pixel" : n + " pixels" };
                ((System.Windows.Shapes.Rectangle)b.Content).SetResourceReference(System.Windows.Shapes.Shape.FillProperty, "Ink"); AutomationProperties.SetName(b, "Thickness " + n); OnPick(b, delegate { SetSize(n); }); Get<StackPanel>("Sizes").Children.Add(b);
            }
            sizes[0].IsChecked = true;
            OnPick(Get<RadioButton>("Outline"), delegate { paint.Filled = false; RefreshOptions(); }); OnPick(Get<RadioButton>("Solid"), delegate { paint.Filled = true; RefreshOptions(); });
            OnPick(Get<RadioButton>("FillArea"), delegate { paint.ReplaceColor = false; RefreshOptions(); }); OnPick(Get<RadioButton>("FillColor"), delegate { paint.ReplaceColor = true; RefreshOptions(); });
            OnSwitch(Get<CheckBox>("FillFrames"), delegate { paint.EveryFrame = On("FillFrames"); });

            words = Get<TextBox>("Words"); words.Text = "HELLO"; words.TextChanged += delegate { MakeText(); };
            foreach (var n in new[] { "TextS", "TextM", "TextL" }) OnPick(Get<RadioButton>(n), delegate { MakeText(); });
            OnSwitch(Get<CheckBox>("TextDouble"), delegate { MakeText(); });

            var sg = Get<UniformGrid>("StampGrid");
            for (int i = 0; i < stampPicks.Length; i++)
            {
                string n = Stamps.Names[i]; var b = stampPicks[i] = new RadioButton { Style = Local("Tool"), GroupName = "stamp", Height = 36, Margin = new Thickness(1), Content = new PixelArt(Stamps.Get(n), 32), ToolTip = n }; AutomationProperties.SetName(b, n + " stamp");
                OnPick(b, delegate { stampName = n; MakeStamp(); }); sg.Children.Add(b);
            }
            SetIcon("StampFlip", "FlipX", 24); Get<Button>("StampFlip").Click += delegate { stampFlip = !stampFlip; MakeStamp(); };
            foreach (var n in new[] { "Stamp1", "Stamp2", "Stamp3" }) OnPick(Get<RadioButton>(n), delegate { MakeStamp(); });
            OnSwitch(Get<CheckBox>("StampTint"), delegate { MakeStamp(); });

            Get<Button>("SelCopy").Click += delegate { CopyPiece(); }; Get<Button>("SelPaste").Click += delegate { PastePiece(); };
            Get<Button>("SelDelete").Click += delegate { paint.DeleteSelected(); Render(); }; Get<Button>("SelAll").Click += delegate { SelectEverything(); };
            foreach (var n in new[] { "TabDraw", "TabPicture", "TabEffects" }) OnPick(Get<RadioButton>(n), delegate { if (fx != null) EndTrial(); ShowPage(); });
            foreach (var n in new[] { "Text", "Stamp", "Shape", "Size", "Fill", "Select" }) Show(Get<FrameworkElement>("Opt" + n), false);
        }

        void SetTool(Tool t)
        {
            if (paint.Tool != t && t == Tool.Pick) beforePick = paint.Tool;
            Settle(); paint.Tool = t; tools[(int)t].IsChecked = true; Get<RadioButton>("TabDraw").IsChecked = true;
            RefreshOptions(); Render();
        }
        void SetSize(int n) { paint.Size = Math.Max(1, Math.Min(4, n)); sizes[paint.Size - 1].IsChecked = true; Render(); }

        void RefreshOptions()
        {
            var t = paint.Tool; bool shape = t == Tool.Rectangle || t == Tool.Ellipse;
            if (tools[(int)t].IsChecked != true) tools[(int)t].IsChecked = true;       // pasting switches to Select by itself
            Get<TextBlock>("ToolName").Text = ToolNames[(int)t]; Get<TextBlock>("ToolHint").Text = t == Tool.Fill && paint.ReplaceColor ? "Click a color. All of it changes to yours." : ToolHints[(int)t];
            Show(Get<FrameworkElement>("OptText"), t == Tool.Text); Show(Get<FrameworkElement>("OptStamp"), t == Tool.Stamp); Show(Get<FrameworkElement>("OptShape"), shape); Show(Get<FrameworkElement>("OptFill"), t == Tool.Fill); Show(Get<FrameworkElement>("OptSelect"), t == Tool.Select);
            Show(Get<FrameworkElement>("OptSize"), t == Tool.Pencil || t == Tool.Eraser || t == Tool.Line || shape && !paint.Filled); Show(Get<FrameworkElement>("FillFrames"), paint.ReplaceColor && doc.Count > 1);
            Get<Button>("SelCopy").IsEnabled = Get<Button>("SelDelete").IsEnabled = paint.HasSelection; Get<Button>("SelPaste").IsEnabled = paint.CanPaste;
            if (t == Tool.Text && paint.Text == null || t == Tool.Stamp && paint.Stamp == null) MakePlacing();
        }
        void MakePlacing() { if (paint.Tool == Tool.Text) MakeText(); else MakeStamp(); }

        void MakeText()
        {
            int size = On("TextS") ? 0 : On("TextM") ? 1 : 2; paint.Text = PixelFont.Render(words.Text, size, paint.Color, On("TextDouble") ? 2 : 1);
            var note = Get<TextBlock>("TextNote"); string s = "";
            if (PixelFont.Missing(words.Text, size)) s = "Some of these signs don't exist in pixel letters. They are left out.";
            else if (paint.Text != null && paint.Text.W > 64) s = "Too wide for the Pixoo. Use a smaller size, press Enter for a new line, or try Moving text under Effects.";
            note.Text = s; Show(note, s != ""); Render();
        }
        void MakeStamp()
        {
            var s = Stamps.Get(stampName); if (stampFlip) s = s.FlippedX(); if (On("StampTint")) s = s.Tinted(paint.Color);
            paint.Stamp = s.Scaled(On("Stamp1") ? 1 : On("Stamp3") ? 3 : 2); if (paint.Tool == Tool.Stamp && !stampPicks.Any(b => b.IsChecked == true)) stampPicks[0].IsChecked = true; Render();
        }
        void CopyPiece() { if (paint.Copy()) { Notice("Copied. Paste puts it on any frame."); RefreshOptions(); } else Notice("Select something first."); }
        void PastePiece() { if (!paint.CanPaste) { Notice("Copy something first."); return; } paint.Paste(); Get<RadioButton>("TabDraw").IsChecked = true; RefreshOptions(); Render(); }
        void SelectEverything() { SetTool(Tool.Select); paint.SelectAll(); RefreshOptions(); Render(); }

        void ShowPage()
        {
            bool im = importing != null;
            Show(Get<FrameworkElement>("ImportPage"), im); Get<FrameworkElement>("Tabs").IsEnabled = !im; Get<FrameworkElement>("Tabs").Opacity = im ? 0.35 : 1;
            Show(Get<FrameworkElement>("DrawPage"), !im && On("TabDraw")); Show(Get<FrameworkElement>("PicturePage"), !im && On("TabPicture")); Show(Get<FrameworkElement>("EffectsPage"), !im && On("TabEffects"));
            ShowEffectOptions(); thumbsOld = true;
        }

        // ---- colors ----
        static readonly int[] PaletteColors = {
            0x000000, 0x2B2D38, 0x565E72, 0xA9B4CC, 0xFFFFFF, 0xFFE3C2, 0xD99A6C, 0x8B5A2B,
            0xFF3B4E, 0xFF8A1F, 0xFFCB2E, 0x3CCB5A, 0x25C7B7, 0x3FA7FF, 0xA06BFF, 0xFF4FD8,
            0xFF8FB0, 0xFFC08A, 0xFFF3B0, 0xA8F0A0, 0xA0F0E8, 0xB0DCFF, 0xD6BEFF, 0xFFB8F0,
            0x7A1028, 0xB0481A, 0x8A6A10, 0x1C7A42, 0x0E5A66, 0x1C3F94, 0x42208A, 0x7A1E70 };
        static readonly string[] PaletteNames = { "Black", "Charcoal", "Gray", "Light gray", "White", "Cream", "Tan", "Brown", "Red", "Orange", "Yellow", "Green", "Teal", "Blue", "Purple", "Pink", "Light red", "Peach", "Pale yellow", "Light green", "Light teal", "Light blue", "Lavender", "Light pink", "Dark red", "Rust", "Olive", "Dark green", "Dark teal", "Navy", "Dark purple", "Plum" };
        readonly List<int> recent = new List<int>(); Slider hue, sat, val; TextBox hex; Action<int> choose; double h0, s0, v0;

        static Brush Fill(int c) { var b = new SolidColorBrush(Wpf(c)); b.Freeze(); return b; }
        static Color Wpf(int c) { return Color.FromRgb((byte)(c >> 16), (byte)(c >> 8), (byte)c); }
        static string ColorName(int c) { int i = Array.IndexOf(PaletteColors, c); return i >= 0 ? PaletteNames[i] : Px.Hex(c); }
        Button Swatch(int c, Action<int> go) { var b = new Button { Style = Local("Swatch"), Background = Fill(c), ToolTip = ColorName(c) }; AutomationProperties.SetName(b, ColorName(c)); b.Click += delegate { go(c); }; return b; }

        void SetUpColors()
        {
            foreach (int c in PaletteColors) { Get<UniformGrid>("Palette").Children.Add(Swatch(c, SetColor)); Get<UniformGrid>("ChooserGrid").Children.Add(Swatch(c, delegate(int x) { CloseChooser(); choose(x); })); }
            w.PreviewMouseDown += delegate(object s, MouseButtonEventArgs e) { if (!Get<UniformGrid>("ChooserGrid").IsMouseOver) CloseChooser(); };
            w.Deactivated += delegate { if (!Get<Popup>("Chooser").IsKeyboardFocusWithin) CloseChooser(); }; w.LocationChanged += delegate { CloseChooser(); }; w.SizeChanged += delegate { CloseChooser(); };
            hue = Get<Slider>("Hue"); sat = Get<Slider>("Sat"); val = Get<Slider>("Val"); hex = Get<TextBox>("Hex");
            var rainbow = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(1, 0) }; for (int i = 0; i <= 6; i++) rainbow.GradientStops.Add(new GradientStop(Wpf(Px.FromHsv(i * 60, 1, 1)), i / 6.0)); hue.Background = rainbow;
            RoutedPropertyChangedEventHandler<double> h = delegate { if (refreshing) return; h0 = hue.Value; s0 = sat.Value / 100; v0 = val.Value / 100; Colored(Px.FromHsv(h0, s0, v0)); };
            hue.ValueChanged += h; sat.ValueChanged += h; val.ValueChanged += h;
            hex.TextChanged += delegate { int c; if (!refreshing && Px.TryHex(hex.Text, out c)) { Px.ToHsv(c, out h0, out s0, out v0); Colored(c); } };
            hex.LostKeyboardFocus += delegate { ShowColor(true); };
            Get<Button>("Mix").Click += delegate { Show(Get<FrameworkElement>("Mixer"), !Get<FrameworkElement>("Mixer").IsVisible); };
            paint.Picked = delegate(int c) { SetColor(c); };
            SetColor(paint.Color); Show(Get<FrameworkElement>("Recent"), false);
        }

        void SetColor(int c) { Px.ToHsv(c, out h0, out s0, out v0); Colored(c); }
        void Colored(int c) { paint.Color = c; ShowColor(!hex.IsKeyboardFocused); if (words != null && paint.Tool == Tool.Text) MakeText(); if (paint.Tool == Tool.Stamp && On("StampTint")) MakeStamp(); }
        void ShowColor(bool text)
        {
            refreshing = true; int c = paint.Color;
            Get<Border>("Now").Background = Fill(c); if (text) hex.Text = Px.Hex(c);
            hue.Value = h0; sat.Value = s0 * 100; val.Value = v0 * 100;
            sat.Background = new LinearGradientBrush(Wpf(Px.FromHsv(h0, 0, Math.Max(0.3, v0))), Wpf(Px.FromHsv(h0, 1, Math.Max(0.3, v0))), 0); val.Background = new LinearGradientBrush(Colors.Black, Wpf(Px.FromHsv(h0, s0, 1)), 0);
            var p = Get<UniformGrid>("Palette"); for (int i = 0; i < PaletteColors.Length; i++) ((Button)p.Children[i]).Tag = PaletteColors[i] == c ? "on" : null;
            refreshing = false;
        }
        /// <summary>Colors that were drawn with, newest first.</summary>
        void UsedColor(int c)
        {
            if (recent.Count > 0 && recent[0] == c) return;
            recent.Remove(c); recent.Insert(0, c); if (recent.Count > 8) recent.RemoveAt(8);
            var g = Get<UniformGrid>("Recent"); g.Children.Clear(); foreach (int r in recent) { var b = Swatch(r, SetColor); b.ToolTip = "Used lately: " + ColorName(r); AutomationProperties.SetName(b, "Used lately: " + ColorName(r)); g.Children.Add(b); }
            Show(g, true);
        }
        UIElement chooserWas; long chooserGone = -1000;
        /// <summary>Opens the small palette under a button. A second click on the button closes it.</summary>
        void Choose(UIElement at, Action<int> then)
        {
            if (chooserWas == at && clock.ElapsedMilliseconds - chooserGone < 250) return;
            choose = then; chooserWas = at; var p = Get<Popup>("Chooser"); p.PlacementTarget = at; p.IsOpen = true; Later(delegate { if (p.IsOpen) Get<UniformGrid>("ChooserGrid").Children[0].Focus(); });
        }
        /// <summary>True if it was open.</summary>
        bool CloseChooser() { var p = Get<Popup>("Chooser"); if (!p.IsOpen) return false; bool inside = p.IsKeyboardFocusWithin; p.IsOpen = false; chooserGone = clock.ElapsedMilliseconds; if (inside && chooserWas != null) chooserWas.Focus(); return true; }

        // ---- the whole picture ----
        static readonly string[] BackKinds = { "BackPlain", "BackDown", "BackAcross", "BackDiagonal", "BackRound" };
        static readonly string[] BackNames = { "Black", "Night", "Sunset", "Sky", "Meadow", "Sea", "Candy", "Spotlight" };
        static readonly Back[] BackIdeas = { Back.Black, new Back(BackKind.Down, 0x070B2A, 0x2C4C94), new Back(BackKind.Down, 0x3A1A6E, 0xFF7A5C), new Back(BackKind.Down, 0x2E86E8, 0xBFE6FF), new Back(BackKind.Down, 0x7CC8F0, 0x2E9A48), new Back(BackKind.Down, 0x1AA0B8, 0x062048), new Back(BackKind.Diagonal, 0xFF6FB5, 0x7A5CFF), new Back(BackKind.Round, 0x5A4A90, 0x0A0814) };
        void SetUpPicture()
        {
            var g = Get<UniformGrid>("Backs");
            for (int i = 0; i < BackIdeas.Length; i++)
            {
                var k = BackIdeas[i]; var art = new System.Windows.Shapes.Rectangle { Width = 49, Height = 34, RadiusX = 3, RadiusY = 3, Fill = BackBrush(k) }; var b = new Button { Style = Local("FrameTile"), Height = 40, Margin = new Thickness(2), Content = art, ToolTip = BackNames[i] }; AutomationProperties.SetName(b, BackNames[i] + " background");
                b.Click += delegate { SetBack(k, null); }; g.Children.Add(b);
            }
            for (int i = 0; i < BackKinds.Length; i++)
            {
                var kind = (BackKind)i; var b = Get<RadioButton>(BackKinds[i]); b.Padding = new Thickness(0); b.Width = 43; var art = new PixelArt(22); art.Set(new Back(kind, 0xFFC03A, 0x2B2D38).Pixels); b.Content = art;
                OnPick(b, delegate { if (!refreshing) { var now = doc.Frame.Back; SetBack(new Back(kind, now.A, kind == BackKind.Plain || now.Kind != BackKind.Plain ? now.B : Px.Mix(now.A, Px.Light(now.A) > 0.4 ? 0 : 0x5070C0, 0.7)), null); } });
            }
            var a = Get<Button>("BackA"); var z = Get<Button>("BackB");
            a.Click += delegate { Choose(a, delegate(int c) { SetBack(new Back(doc.Frame.Back.Kind, c, doc.Frame.Back.B), null); }); }; z.Click += delegate { Choose(z, delegate(int c) { SetBack(new Back(doc.Frame.Back.Kind, doc.Frame.Back.A, c), null); }); };
            Change("FlipX", "FlipX", "flip", Draw.FlipX); Change("FlipY", "FlipY", "flip", Draw.FlipY); Change("TurnL", "TurnL", "turn", delegate(int[] p) { return Draw.Turn(p, false); }); Change("TurnR", "TurnR", "turn", delegate(int[] p) { return Draw.Turn(p, true); });
            Change("ShiftL", "Left", "move all", delegate(int[] p) { return Draw.Shift(p, -1, 0); }); Change("ShiftR", "Right", "move all", delegate(int[] p) { return Draw.Shift(p, 1, 0); }); Change("ShiftU", "Up", "move all", delegate(int[] p) { return Draw.Shift(p, 0, -1); }); Change("ShiftD", "Down", "move all", delegate(int[] p) { return Draw.Shift(p, 0, 1); });
            Get<Button>("Wipe").Click += delegate { Settle(); doc.Map("clear", On("AllFrames"), delegate(Frame f) { return f.With(Px.Blank()); }); };
        }
        static Brush BackBrush(Back k)
        {
            if (k.Kind == BackKind.Round) return new RadialGradientBrush(Wpf(k.A), Wpf(k.B));
            return new LinearGradientBrush(Wpf(k.A), Wpf(k.B), new Point(0, 0), new Point(k.Kind == BackKind.Down ? 0 : 1, k.Kind == BackKind.Across ? 0 : 1));
        }
        void Change(string button, string icon, string what, Func<int[], int[]> how) { SetIcon(button, icon, 24); Get<Button>(button).Click += delegate { Settle(); paint.Deselect(); doc.Map(what, On("AllFrames"), delegate(Frame f) { return f.With(how(f.Pixels)); }); }; }
        void SetBack(Back b, object merge) { Settle(); doc.Map("background", On("AllFrames"), delegate(Frame f) { return new Frame(f.Pixels, b); }, merge); }
        void RefreshPicture()
        {
            var b = doc.Frame.Back; refreshing = true; Get<RadioButton>(BackKinds[(int)b.Kind]).IsChecked = true; refreshing = false;
            Get<Button>("BackA").Background = Fill(b.A); Get<Button>("BackB").Background = Fill(b.B); Show(Get<Button>("BackB"), b.Kind != BackKind.Plain); Show(Get<CheckBox>("AllFrames"), doc.Count > 1);
        }

        // ---- effects ----
        static readonly string[] EffectAbouts = { "Words that run across your picture.", "Flakes fall and sway.", "Drops fall fast.", "Stars that twinkle.", "Glints on the bright parts of your drawing.", "Your drawing dims and lights up again.", "Your drawing slides in and stays a moment.", "Rainbow colors run through your drawing." };
        static readonly int[] EffectColors = { 0xFFFFFF, 0xFFFFFF, 0x7CC4FF, 0xFFF3C0, 0xFFFFFF, 0, 0, 0 };
        string fx; readonly int[] fxColors = (int[])EffectColors.Clone(); readonly List<Tuple<string, PixelArt, Button>> fxCards = new List<Tuple<string, PixelArt, Button>>(); readonly Dictionary<string, int[][]> fxReels = new Dictionary<string, int[][]>(); readonly Dictionary<string, int> fxSpeeds = new Dictionary<string, int>(); bool thumbsOld = true;

        void SetUpEffects()
        {
            foreach (var n in Effects.Names)
            {
                string name = n; var art = new PixelArt(64); var s = new StackPanel { Margin = new Thickness(0, 1, 0, 1) }; s.Children.Add(art); s.Children.Add(new TextBlock { Text = name, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 0) });
                var b = new Button { Style = Local("FrameTile"), Margin = new Thickness(3, 2, 3, 2), Content = s }; AutomationProperties.SetName(b, name + " effect"); b.SetResourceReference(Control.ForegroundProperty, "Ink"); b.Background = Brushes.Transparent; b.Click += delegate { TryEffect(name); };
                fxCards.Add(Tuple.Create(name, art, b)); Get<UniformGrid>("EffectGrid").Children.Add(b);
            }
            Action again = delegate { if (fx != null && !refreshing) TryEffect(fx); };
            foreach (var n in new[] { "FxS", "FxM", "FxL", "FxTop", "FxMiddle", "FxBottom", "FxLittle", "FxSome", "FxLots", "FxLeft", "FxRight", "FxAbove", "FxBelow", "FxStripes", "FxHues" }) OnPick(Get<RadioButton>(n), again);
            OnSwitch(Get<CheckBox>("FxBehind"), again); Get<TextBox>("FxWords").Text = "HELLO"; Get<TextBox>("FxWords").TextChanged += delegate { again(); };
            var color = Get<Button>("FxColor"); color.Click += delegate { Choose(color, delegate(int c) { fxColors[Array.IndexOf(Effects.Names, fx)] = c; again(); }); };
            Get<Button>("FxCancel").Click += delegate { EndTrial(); };
            Get<Button>("FxUse").Click += delegate { UseEffect(); };
            ShowEffectOptions();
        }

        EffectOptions Options(string name)
        {
            int i = Array.IndexOf(Effects.Names, name);
            return new EffectOptions { Text = Get<TextBox>("FxWords").Text, TextSize = On("FxS") ? 0 : On("FxM") ? 1 : 2, Color = fxColors[i], Amount = On("FxLittle") ? 0 : On("FxLots") ? 2 : 1, Behind = On("FxBehind"), Stripes = On("FxStripes"),
                Direction = name == "Moving text" ? (On("FxTop") ? 0 : On("FxMiddle") ? 1 : 2) : On("FxLeft") ? 0 : On("FxRight") ? 1 : On("FxAbove") ? 2 : 3 };
        }

        void TryEffect(string name)
        {
            if (fx != name && (name == "Snow" || name == "Rain" || name == "Stars")) { refreshing = true; Get<CheckBox>("FxBehind").IsChecked = true; refreshing = false; }
            int speed; var f = Effects.Build(name, doc.Frames, Options(name), out speed); if (doc.Count > 1) speed = doc.SpeedMs;     // frames that move already keep their speed
            fx = name; playing = false; StartTrial(f, speed, "Trying " + name.ToLowerInvariant()); ShowEffectOptions();
        }

        void ShowEffectOptions()
        {
            bool text = fx == "Moving text", falls = fx == "Snow" || fx == "Rain" || fx == "Stars";
            Show(Get<FrameworkElement>("EffectBox"), fx != null); Show(Get<FrameworkElement>("EffectHint"), fx == null); foreach (var c in fxCards) c.Item3.Tag = c.Item1 == fx ? "on" : null;
            if (fx == null) return;
            Color back = Wpf(fxColors[Array.IndexOf(Effects.Names, fx)]); Get<Button>("FxColor").Background = new SolidColorBrush(back);
            string about = EffectAbouts[Array.IndexOf(Effects.Names, fx)];
            if (text && PixelFont.Missing(Get<TextBox>("FxWords").Text, 2)) about = "Some of these signs don't exist in pixel letters. They are left out.";
            else if (text && Effects.TextStep(Options(fx)) > 4) about = "That's long, so it moves in big jumps. Fewer words or a smaller size run smoother.";
            Get<TextBlock>("EffectAbout").Text = about;
            Show(Get<FrameworkElement>("FxWords"), text); Show(Get<FrameworkElement>("FxSizes"), text); Show(Get<FrameworkElement>("FxPlaces"), text); Show(Get<FrameworkElement>("FxAmounts"), falls || fx == "Sparkle" || fx == "Pulse");
            Show(Get<FrameworkElement>("FxFrom"), fx == "Slide in"); Show(Get<FrameworkElement>("FxRainbow"), fx == "Rainbow"); Show(Get<FrameworkElement>("FxLook"), text || falls || fx == "Sparkle"); Show(Get<FrameworkElement>("FxBehind"), falls); Show(Get<FrameworkElement>("FxColorText"), !falls);
        }

        void UseEffect()
        {
            if (fx == null || trial == null) return;
            if (fx == "Moving text" && PixelFont.Plain(Get<TextBox>("FxWords").Text).Trim() == "") { Get<TextBox>("FxWords").Focus(); Notice("Type your words first."); return; }
            var f = trial; int speed = trialSpeed; string name = fx; EndTrial(); paint.Deselect(); doc.SetAll(name.ToLowerInvariant(), f, speed); Play(true);
            Notice(name + " is in, as " + doc.Count + " frames. Undo takes it out again.");
        }

        void TickEffects()
        {
            if (!Get<FrameworkElement>("EffectsPage").IsVisible) return;
            if (thumbsOld && trial == null)
            {
                thumbsOld = false;
                foreach (var c in fxCards) { int speed; var o = Options(c.Item1); if (c.Item1 == "Moving text" && PixelFont.Plain(o.Text).Trim() == "") o.Text = "HELLO"; fxReels[c.Item1] = Effects.Build(c.Item1, doc.Frames, o, out speed).Select(f => f.Flat()).ToArray(); fxSpeeds[c.Item1] = doc.Count > 1 ? doc.SpeedMs : speed; }
            }
            foreach (var c in fxCards) { int[][] r; if (fxReels.TryGetValue(c.Item1, out r)) c.Item2.Set(r[clock.ElapsedMilliseconds / fxSpeeds[c.Item1] % r.Length]); }
        }

        // ---- bringing in a picture ----
        string importing; bool importFresh; Opened importFit, importCrop;
        void SetUpImport()
        {
            OnPick(Get<RadioButton>("FitCrop"), delegate { if (!refreshing) TryImport(); }); OnPick(Get<RadioButton>("FitWhole"), delegate { if (!refreshing) TryImport(); });
            Get<Button>("ImportCancel").Click += delegate { bool f = importFresh; EndTrial(); if (f) ShowStart(); };
            Get<Button>("ImportUse").Click += delegate
            {
                var o = Import; string name = Path.GetFileNameWithoutExtension(importing); bool f = importFresh; EndTrial(); paint.Deselect();
                if (f) { Begin(o.Frames, o.SpeedMs, null, name); doc.MarkUnsaved(); Refresh(); } else { doc.SetAll("add picture", o.Frames, o.Frames.Length > 1 ? o.SpeedMs : doc.SpeedMs); if (faceName.Text.Trim() == "") faceName.Text = name; }
            };
            Get<Button>("ImportAdd").Click += delegate { var o = Import; EndTrial(); paint.Deselect(); int room = Document.MaxFrames - doc.Count; doc.Insert("add picture", o.Frames); if (o.Frames.Length > room) Notice("Only " + room + " of its frames fit. A face holds " + Document.MaxFrames + "."); };
        }
        Opened Import { get { return On("FitCrop") && importCrop != null ? importCrop : importFit; } }
        void StartImport(string file, Opened whole, bool fresh)
        {
            Opened crop = null; if (whole.Width != whole.Height) try { crop = Files.Open(file, true); } catch (InvalidDataException) { } catch (IOException) { }
            if (trial != null) EndTrial(); if (fresh) { bool was = started; HideStart(); started = was; }
            importing = file; importFresh = fresh; importFit = whole; importCrop = crop; playing = false;
            refreshing = true; Get<RadioButton>(crop != null ? "FitCrop" : "FitWhole").IsChecked = true; refreshing = false; Show(Get<FrameworkElement>("ImportFit"), crop != null);
            Get<TextBlock>("ImportName").Text = Path.GetFileName(file); Show(Get<Button>("ImportAdd"), !fresh && doc.Count < Document.MaxFrames); Get<Button>("ImportUse").Content = fresh ? "Use it" : "Replace my face with it";
            int n = whole.Frames.Length; string note = "It becomes 64 by 64 pixels" + (n > 1 ? " and has " + n + " frames" : "") + ". ";
            if (whole.SourceFrames > n) note += "The GIF has " + whole.SourceFrames + ", but a face holds " + Document.MaxFrames + ". "; if (whole.Exact) note = n > 1 ? "It has " + n + " frames." : "It fits exactly.";
            Get<TextBlock>("ImportNote").Text = note.Trim(); ShowPage(); TryImport(); Get<Button>("ImportUse").Focus();
        }
        void TryImport() { var o = Import; StartTrial(o.Frames, o.SpeedMs, "Trying your picture"); }

        // ---- frames ----
        static readonly int[] Speeds = { 2000, 1500, 1000, 700, 500, 400, 300, 250, 200, 150, 120, 100, 80, 60, 50, 40 };
        CheckBox onion; Slider speed; bool narrow; readonly List<Tuple<Button, PixelArt>> tiles = new List<Tuple<Button, PixelArt>>(); readonly List<Frame> tileFrames = new List<Frame>(); Point dragFrom; int dragTile = -1, dragTo = -1; bool dragged; int lastSelected = -1;

        void SetUpStrip()
        {
            onion = Get<CheckBox>("Onion"); speed = Get<Slider>("Speed"); speed.Maximum = Speeds.Length - 1; SetIcon("Play", "Play", 24); SetIcon("Earlier", "Left", 24); SetIcon("Later", "Right", 24); SetIcon("Copy", "Copy", 24); SetIcon("Remove", "Trash", 24);
            Get<Button>("Play").Click += delegate { if (trial == null) Play(!playing); }; Get<Button>("Earlier").Click += delegate { MoveFrame(-1); }; Get<Button>("Later").Click += delegate { MoveFrame(1); };
            Get<Button>("Copy").Click += delegate { if (Free()) { doc.Duplicate(); FullNote(); } }; Get<Button>("Remove").Click += delegate { DeleteFrame(); }; Get<Button>("AddFrame").Click += delegate { if (Free()) { doc.AddBlank(); FullNote(); } };
            // short words when the window is small, so the speed slider keeps its room
            w.SizeChanged += delegate { bool n = w.ActualWidth < 1040; if (n == narrow) return; narrow = n; onion.Content = n ? "Before" : "Show frame before"; Get<TextBlock>("FrameText").Width = n ? 60 : 98; RefreshStrip(); };
            AutomationProperties.SetName(onion, "Show frame before"); OnSwitch(onion, delegate { Render(); }); speed.ValueChanged += delegate { if (!refreshing && Free()) { double at = playing ? (clock.ElapsedMilliseconds - playFrom) / (double)doc.SpeedMs : 0; doc.SetSpeed(Speeds[(int)speed.Value]); if (playing) playFrom = clock.ElapsedMilliseconds - (long)(at * doc.SpeedMs); } };
            var scroll = Get<ScrollViewer>("StripScroll"); scroll.PreviewMouseWheel += delegate(object s, MouseWheelEventArgs e) { scroll.ScrollToHorizontalOffset(scroll.HorizontalOffset - e.Delta); e.Handled = true; };
            var strip = Get<StackPanel>("Strip");
            strip.PreviewMouseLeftButtonDown += delegate(object s, MouseButtonEventArgs e) { dragFrom = e.GetPosition(strip); dragTile = (int)(dragFrom.X / Pitch); dragged = false; };
            strip.PreviewMouseMove += delegate(object s, MouseEventArgs e)
            {
                if (dragTile < 0 || e.LeftButton != MouseButtonState.Pressed || trial != null) return;
                double x = e.GetPosition(strip).X; if (!dragged && Math.Abs(x - dragFrom.X) < 8) return;
                dragged = true; dragTo = Math.Max(0, Math.Min(doc.Count, (int)Math.Round(x / Pitch))); var m = Get<Border>("DropMark"); m.Margin = new Thickness(Math.Max(0, dragTo * Pitch - 4.5), 0, 0, 0); Show(m, true);
            };
            strip.PreviewMouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e)
            {
                if (dragged && dragTile < doc.Count) { e.Handled = true; if (Mouse.Captured != null) Mouse.Captured.ReleaseMouseCapture(); playing = false; doc.Move(dragTile, dragTo > dragTile ? dragTo - 1 : dragTo); }
                dragTile = -1; dragged = false; Show(Get<Border>("DropMark"), false);
            };
        }
        const double Pitch = 58;
        bool Free() { if (trial == null) { Settle(); return true; } Notice(importing != null ? "Use this picture or cancel first." : "Use this effect or cancel it first."); return false; }
        void FullNote() { if (doc.Count == Document.MaxFrames) Notice("That's " + Document.MaxFrames + " frames, the most a face can hold."); }
        void MoveFrame(int by) { if (Free()) { playing = false; doc.Move(doc.Current, doc.Current + by); } }
        void StepFrame(int by) { if (Free()) { playing = false; doc.Select((doc.Current + by + doc.Count) % doc.Count); Refresh(); } }
        void DeleteFrame() { if (!Free()) return; if (doc.Count == 1) Notice("A face needs at least one frame. Clear the drawing is under Picture."); else doc.Delete(); }

        void RefreshStrip()
        {
            var strip = Get<StackPanel>("Strip"); var f = doc.Frames;
            while (tiles.Count > f.Count) { tiles.RemoveAt(tiles.Count - 1); tileFrames.RemoveAt(tileFrames.Count - 1); strip.Children.RemoveAt(strip.Children.Count - 1); }
            while (tiles.Count < f.Count)
            {
                int n = tiles.Count; var art = new PixelArt(46); var b = new Button { Style = Local("FrameTile"), Width = 52, Height = 52, Content = art }; AutomationProperties.SetName(b, "Frame " + (n + 1));
                b.Click += delegate { if (Free()) { playing = false; doc.Select(n); Refresh(); } }; tiles.Add(Tuple.Create(b, art)); tileFrames.Add(null); strip.Children.Add(b);
            }
            for (int i = 0; i < f.Count; i++) { if (!ReferenceEquals(tileFrames[i], f[i])) { tileFrames[i] = f[i]; tiles[i].Item2.Set(f[i].Flat()); } }
            if (!playing) MarkPlaying(doc.Current);
            Get<Button>("Play").Content = new PixelArt(Icons.Get(playing ? "Pause" : "Play"), 24); AutomationProperties.SetName(Get<Button>("Play"), playing ? "Pause" : "Play"); Get<Button>("Play").ToolTip = playing ? "Pause (Space)" : "Play (Space)";
            Get<Button>("Play").IsEnabled = f.Count > 1; Get<Button>("Earlier").IsEnabled = doc.Current > 0; Get<Button>("Later").IsEnabled = doc.Current < f.Count - 1; Get<Button>("Remove").IsEnabled = f.Count > 1; Get<Button>("Copy").IsEnabled = Get<Button>("AddFrame").IsEnabled = f.Count < Document.MaxFrames;
            onion.IsEnabled = f.Count > 1; Get<FrameworkElement>("SpeedBox").IsEnabled = f.Count > 1; Get<FrameworkElement>("SpeedBox").Opacity = f.Count > 1 ? 1 : 0.5;
            refreshing = true; int near = 0; for (int i = 0; i < Speeds.Length; i++) if (Math.Abs(Math.Log(Speeds[i] / (double)doc.SpeedMs)) < Math.Abs(Math.Log(Speeds[near] / (double)doc.SpeedMs))) near = i; speed.Value = near; refreshing = false;
            double ps = 1000.0 / doc.SpeedMs; Get<TextBlock>("SpeedText").Text = ps >= 1 ? ps.ToString(ps < 9.5 && Math.Abs(ps - Math.Round(ps)) > 0.05 ? "0.#" : "0") + " a second" : (doc.SpeedMs / 1000.0).ToString("0.#") + " sec each";
        }
        void MarkPlaying(int at)
        {
            string s1 = (at + 1) + " of " + doc.Count; var ft = Get<TextBlock>("FrameText"); ft.Text = narrow ? s1 : "Frame " + s1; AutomationProperties.SetName(ft, "Frame " + s1);
            for (int i = 0; i < tiles.Count; i++) { object on = i == at ? "on" : null; if (tiles[i].Item1.Tag != on) { tiles[i].Item1.Tag = on; AutomationProperties.SetItemStatus(tiles[i].Item1, i == at ? "shown" : ""); } }
            if (at != lastSelected && at < tiles.Count)
            {
                lastSelected = at; var s = Get<ScrollViewer>("StripScroll"); double l = at * Pitch, v = s.ViewportWidth;
                if (v > 0 && (l < s.HorizontalOffset || l + Pitch > s.HorizontalOffset + v)) s.ScrollToHorizontalOffset(playing ? l : l - v / 2);
            }
        }
    }
}
