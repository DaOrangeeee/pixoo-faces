using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Threading;
using PixooFaces.Maker;
using Frame = PixooFaces.Maker.Frame;

namespace PixooFaces
{
    /// <summary>The face maker. The drawing itself lives in Document and Painter; this shows them and passes clicks on.
    /// It is a window of its own, so it stays open when the main window goes to the tray. All calls must come from the window's thread.</summary>
    public sealed partial class MakerWindow
    {
        readonly Window w; readonly string folder; readonly Action<FaceImage> preview; readonly Action<string> saved;
        readonly Document doc = new Document(); readonly Painter paint; readonly MakerCanvas canvas = new MakerCanvas();
        readonly DispatcherTimer tick, noticeTimer; readonly Stopwatch clock = Stopwatch.StartNew();
        string path;                    // the file this face was opened from or saved to, null if none yet
        bool ready, open, closing, asking, refreshing;
        bool playing; long playFrom; int playShown = -1;
        IList<Frame> trial; int trialSpeed; int[][] trialFlat;       // an effect or picture that is being tried out
        FaceImage lastSent; long lastSentAt = -100000; bool toSend, sentAny;

        T Get<T>(string name) where T : class { var r = w.FindName(name) as T; if (r == null) throw new InvalidOperationException("Maker.xaml has no " + name); return r; }
        Brush B(string key) { return (Brush)w.FindResource(key); }
        static void Show(UIElement e, bool on) { e.Visibility = on ? Visibility.Visible : Visibility.Collapsed; }

        public MakerWindow(Window owner, string facesFolder, string openPath, Action<FaceImage> preview, Action<string> saved)
        {
            folder = facesFolder; this.preview = preview; this.saved = saved; paint = new Painter(doc);
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("Maker.xaml")) w = (Window)XamlReader.Load(s);
            if (owner != null) { w.Resources = owner.Resources; w.Icon = owner.Icon; Place(owner); } else w.WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Get<ContentControl>("CanvasSpot").Content = canvas; AutomationProperties.SetName(canvas, "Drawing");
            AutomationProperties.SetHelpText(canvas, "Arrow keys move, Enter draws.");
            SetUpTop(); SetUpTools(); SetUpColors(); SetUpPicture(); SetUpEffects(); SetUpImport(); SetUpStrip(); SetUpStart(); SetUpCanvas();
            w.PreviewKeyDown += delegate(object s, KeyEventArgs e) { if (KeyPressed(e.Key == Key.System ? e.SystemKey : e.Key, Keyboard.Modifiers)) e.Handled = true; };
            w.SourceInitialized += delegate { Shell.DarkTitleBar(w); };
            w.DragOver += delegate(object s, DragEventArgs e) { bool ok = e.Data.GetDataPresent(DataFormats.FileDrop) && !asking; e.Effects = ok ? DragDropEffects.Copy : DragDropEffects.None; Show(Get<Border>("DropHint"), ok); e.Handled = true; };
            w.DragLeave += delegate { Show(Get<Border>("DropHint"), false); };
            w.Drop += delegate(object s, DragEventArgs e) { Show(Get<Border>("DropHint"), false); var f = e.Data.GetData(DataFormats.FileDrop) as string[]; if (f != null && f.Length > 0) w.Dispatcher.BeginInvoke(new Action(delegate { OpenFile(f[0], false); })); };
            w.Closing += delegate(object s, System.ComponentModel.CancelEventArgs e) { if (!closing && !MayLeave()) e.Cancel = true; };
            w.Closed += delegate { open = false; tick.Stop(); noticeTimer.Stop(); StopSending(); };
            tick = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(20) }; tick.Tick += delegate { Tick(); };
            noticeTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(6) }; noticeTimer.Tick += delegate { noticeTimer.Stop(); Show(Get<Border>("NoticeBox"), false); };
            doc.Changed += delegate { Refresh(); }; ready = true;
            if (openPath != null) { if (!OpenFile(openPath, true)) ShowStart(); } else ShowStart();
            Refresh();
        }

        void Place(Window owner)
        {
            // over the main window, a little lower, and never outside the screen
            var a = SystemParameters.WorkArea; bool usable = owner.IsVisible && owner.WindowState == WindowState.Normal && !double.IsNaN(owner.Left);
            w.Width = Math.Min(w.Width, a.Width); w.Height = Math.Min(w.Height, a.Height);
            if (!usable) { w.WindowStartupLocation = WindowStartupLocation.CenterScreen; return; }
            w.Left = owner.Left + 32; w.Top = owner.Top + 32;
            if (w.Left >= a.Left && w.Top >= a.Top && w.Left < a.Right && w.Top < a.Bottom) { w.Left = Math.Max(a.Left, Math.Min(w.Left, a.Right - w.Width)); w.Top = Math.Max(a.Top, Math.Min(w.Top, a.Bottom - w.Height)); }
        }

        // ---- for the app ----
        public bool IsOpen { get { return open; } }
        public void Show() { open = true; tick.Start(); w.Show(); }
        public void Focus() { if (!open) return; if (w.WindowState == WindowState.Minimized) w.WindowState = WindowState.Normal; w.Activate(); Shell.Focus(w); }
        /// <summary>Asks about unsaved work, then closes. False if the person wants to keep working.</summary>
        public bool TryClose()
        {
            if (!open) return true;
            if (asking) { Focus(); return false; }
            if (Unsaved) Focus();
            if (!MayLeave()) return false;
            closing = true; w.Close(); return true;
        }

        bool Unsaved { get { return doc.Dirty; } }
        bool MayLeave()
        {
            if (asking) return false;
            if (!Unsaved) return true;
            int a = Ask("Save this face first?", "Your changes are lost if you don't.", "Save", "Don't save", "Keep working");
            return a == 1 || a == 0 && SaveFace();
        }

        // ---- top row ----
        TextBox faceName; CheckBox live; Button undo, redo;
        void SetIcon(string button, string icon, double size) { Get<ContentControl>(button).Content = new PixelArt(Icons.Get(icon), size); }
        void SetUpTop()
        {
            faceName = Get<TextBox>("FaceName"); live = Get<CheckBox>("Live"); undo = Get<Button>("Undo"); redo = Get<Button>("Redo");
            SetIcon("Undo", "Undo", 24); SetIcon("Redo", "Redo", 24);
            undo.Click += delegate { Undo(); }; redo.Click += delegate { Redo(); };
            Get<Button>("Save").Click += delegate { SaveFace(); }; Get<Button>("New").Click += delegate { NewFace(); };
            Get<Button>("Import").Click += delegate { PickFile(); }; Get<Button>("Help").Click += delegate { ShowKeys(); };
            Show(live, preview != null);
            RoutedEventHandler h = delegate { if (live.IsChecked == true) { toSend = true; lastSent = null; } else StopSending(); };
            live.Checked += h; live.Unchecked += h;
        }
        void Undo() { Settle(); if (trial != null) { EndTrial(); return; } if (doc.CanUndo) doc.Undo(); }
        void Redo() { Settle(); if (trial == null && doc.CanRedo) doc.Redo(); }
        /// <summary>Ends what the mouse is in the middle of.</summary>
        void Settle() { if (paint.Busy) { paint.Cancel(); canvas.Busy = false; canvas.ReleaseMouseCapture(); } }

        // ---- showing ----
        IList<Frame> Reel { get { return trial ?? doc.Frames; } }
        int ReelSpeed { get { return trial != null ? trialSpeed : doc.SpeedMs; } }
        int ReelAt { get { return (int)((clock.ElapsedMilliseconds - playFrom) / ReelSpeed % Reel.Count); } }
        bool Moving { get { return trial != null || playing; } }

        void Play(bool on)
        {
            if (on && doc.Count < 2) { Notice("Add a frame first, or pick something under Effects."); return; }
            Settle(); int stop = playing ? ReelAt : doc.Current; playing = on; playShown = -1; playFrom = clock.ElapsedMilliseconds - (long)doc.Current * doc.SpeedMs;
            if (!on) doc.Select(stop);
            Refresh();
        }

        void Refresh()
        {
            if (doc.Count < 2) playing = false;
            undo.IsEnabled = doc.CanUndo || trial != null; redo.IsEnabled = doc.CanRedo && trial == null;
            undo.ToolTip = doc.CanUndo ? "Undo " + doc.UndoName + " (Ctrl+Z)" : "Nothing to undo"; redo.ToolTip = doc.CanRedo ? "Redo " + doc.RedoName + " (Ctrl+Y)" : "Nothing to redo";
            w.Title = (Unsaved ? "\u2022 " : "") + (faceName.Text.Trim() == "" ? "Face maker" : faceName.Text.Trim() + " - Face maker");
            RefreshStrip(); RefreshPicture(); RefreshOptions(); toSend = true; thumbsOld = true; playShown = -1; Render();
        }

        void Render()
        {
            if (!ready) return;
            canvas.MirrorX = paint.MirrorX; canvas.MirrorY = paint.MirrorY; bool still = !Moving; canvas.Moving = Moving;
            canvas.Selection = still && paint.HasSelection ? new Int32Rect(paint.SelX, paint.SelY, paint.SelW, paint.SelH) : new Int32Rect();
            bool thick = paint.Tool == Tool.Pencil || paint.Tool == Tool.Eraser || paint.Tool == Tool.Line;
            canvas.Brush = !still || paint.Placing != null && !canvas.ByKeys ? 0 : thick ? paint.Size : 1;
            if (still)
            {
                bool ghost = paint.Placing != null && !paint.Busy && canvas.AtX >= 0;
                var layer = ghost ? paint.Ghost(canvas.AtX, canvas.AtY) : paint.Showing; var back = doc.Frame.Back;
                var flat = Frame.Flatten(layer, back);
                if (onion.IsChecked == true && doc.Current > 0) { var was = doc.Frames[doc.Current - 1].Pixels; for (int i = 0; i < flat.Length; i++) if (layer[i] < 0 && was[i] >= 0) flat[i] = Px.Mix(flat[i], was[i], 0.35); }
                canvas.Show(flat);
            }
            else { int f = ReelAt; if (f != playShown) { playShown = f; canvas.Show(trialFlat != null ? trialFlat[f] : Reel[f].Flat()); if (trial == null) MarkPlaying(f); } }
            canvas.InvalidateVisual();
        }

        void Tick()
        {
            if (Moving) { int f = ReelAt; if (f != playShown) Render(); }
            TickEffects(); TickStart(); Send();
        }

        // ---- Show on Pixoo ----
        /// <summary>The Pixoo shows what the canvas shows: the frame that is being drawn, or the whole animation while it plays.</summary>
        void Send()
        {
            if (!toSend || live.IsChecked != true || preview == null || !open || clock.ElapsedMilliseconds - lastSentAt < 1000) return;
            toSend = false;
            var i = Moving ? Files.Image(Reel, ReelSpeed) : Files.Image(new[] { new Frame(paint.Showing, doc.Frame.Back) }, 0);
            if (lastSent != null && i.SameAs(lastSent)) return;
            lastSent = i; lastSentAt = clock.ElapsedMilliseconds; sentAny = true; preview(i);
        }
        void StopSending() { lastSent = null; if (sentAny && preview != null) { sentAny = false; preview(null); } }

        // ---- trying something out ----
        void StartTrial(IList<Frame> frames, int speed, string badge)
        {
            Settle(); HideNotice(); trial = frames; trialSpeed = speed; trialFlat = frames.Select(f => f.Flat()).ToArray(); playFrom = clock.ElapsedMilliseconds; playShown = -1;
            Get<TextBlock>("BadgeText").Text = badge; Show(Get<Border>("Badge"), true); Get<StackPanel>("Strip").Opacity = 0.35;
            undo.IsEnabled = true; undo.ToolTip = "Stop trying this out"; toSend = true; Render();
        }
        void EndTrial()
        {
            if (trial == null) return;
            trial = null; trialFlat = null; Show(Get<Border>("Badge"), false); Get<StackPanel>("Strip").Opacity = 1; importing = null; fx = null; ShowPage(); Refresh();
        }

        // ---- canvas ----
        void SetUpCanvas()
        {
            canvas.Pressed = delegate(int x, int y, bool right) { Press(x, y, right, Keyboard.Modifiers); };
            canvas.Dragged = delegate(int x, int y) { paint.Drag(x, y, (Keyboard.Modifiers & ModifierKeys.Shift) != 0); toSend = true; };
            canvas.Released = delegate { Release(); };
            canvas.Hovered = delegate { if (!canvas.ByKeys) Show(Get<TextBlock>("Where"), false); if (!Moving) Render(); };
        }
        void Press(int x, int y, bool right, ModifierKeys mods)
        {
            if (trial != null) { Notice(importing != null ? "Use this picture or cancel first." : "Use this effect or cancel it first."); return; }
            if (playing) { Play(false); return; }
            if ((mods & ModifierKeys.Alt) != 0 && paint.Tool != Tool.Pick) { var t = paint.Tool; paint.Tool = Tool.Pick; paint.Press(x, y, false, false); paint.Release(); paint.Tool = t; Render(); return; }
            if (paint.Tool == Tool.Text && paint.Text == null) { words.Focus(); Notice("Type your words first."); return; }
            if (paint.Tool != Tool.Pick && paint.Tool != Tool.Eraser && paint.Tool != Tool.Select && !right) UsedColor(paint.Color);
            paint.Press(x, y, right, (mods & ModifierKeys.Shift) != 0); canvas.Busy = paint.Busy; Render();
        }
        void Release() { if (!paint.Busy) { canvas.Busy = false; return; } bool pick = paint.Tool == Tool.Pick; canvas.Busy = false; paint.Release(); if (pick) SetTool(beforePick); Render(); }

        string Spot() { return "Column " + (canvas.AtX + 1) + ", row " + (canvas.AtY + 1); }
        void Walk(int dx, int dy)
        {
            if (Moving) return;
            if (paint.Tool == Tool.Select && paint.HasSelection && !paint.Busy) { paint.Nudge(dx, dy); Render(); return; }
            canvas.Step(dx, dy); var t = Get<TextBlock>("Where"); t.Text = Spot() + (paint.Busy ? ", drawing" : ""); Show(t, true); Speak(t);
        }
        static void Speak(TextBlock t) { var p = UIElementAutomationPeer.FromElement(t) ?? UIElementAutomationPeer.CreatePeerForElement(t); if (p != null && AutomationPeer.ListenerExists(AutomationEvents.LiveRegionChanged)) p.RaiseAutomationEvent(AutomationEvents.LiveRegionChanged); }

        /// <summary>Enter draws at the pointed square. Shapes, lines and selections start with one Enter and end with the next.</summary>
        void KeyDraw(ModifierKeys mods)
        {
            if (canvas.AtX < 0) { Walk(0, 0); if (canvas.AtX < 0) return; }
            if (paint.Busy) { Release(); return; }
            Press(canvas.AtX, canvas.AtY, false, mods & ModifierKeys.Shift);
            bool two = paint.Tool == Tool.Line || paint.Tool == Tool.Rectangle || paint.Tool == Tool.Ellipse || paint.Tool == Tool.Select;
            if (paint.Busy && !two) Release();
        }

        // ---- keys ----
        /// <summary>Internal so the tests can press keys without taking over the keyboard.</summary>
        internal bool KeyPressed(Key k, ModifierKeys m)
        {
            if (asking) { if (k == Key.Escape) { Answer(-1); return true; } return false; }
            if (k == Key.Escape && CloseChooser()) return true;
            if (Get<Grid>("StartPage").IsVisible) { if (k == Key.Escape && Get<Button>("StartBack").IsVisible) { HideStart(); return true; } return false; }
            bool ctrl = m == ModifierKeys.Control, shift = m == ModifierKeys.Shift, none = m == ModifierKeys.None;
            if (ctrl && k == Key.S) { SaveFace(); return true; }
            if (ctrl && k == Key.N) { NewFace(); return true; }
            if (ctrl && k == Key.O) { PickFile(); return true; }
            if (k == Key.F1) { ShowKeys(); return true; }
            var box = Keyboard.FocusedElement as TextBox; bool typing = box != null && !box.IsReadOnly;
            if (typing) { if (k == Key.Escape || k == Key.Enter && !box.AcceptsReturn) { canvas.Focus(); return true; } return false; }
            if (ctrl && k == Key.Z) { Undo(); return true; }
            if (ctrl && k == Key.Y || k == Key.Z && m == (ModifierKeys.Control | ModifierKeys.Shift)) { Redo(); return true; }
            if (ctrl && (k == Key.OemPlus || k == Key.Add)) { canvas.SetZoom(canvas.Zoom + 1, null); return true; }
            if (ctrl && (k == Key.OemMinus || k == Key.Subtract)) { canvas.SetZoom(canvas.Zoom - 1, null); return true; }
            if (ctrl && (k == Key.D0 || k == Key.NumPad0)) { canvas.SetZoom(1, null); return true; }
            if (k == Key.Escape)
            {
                if (paint.Busy) { Settle(); Render(); } else if (trial != null) EndTrial(); else if (paint.HasSelection) { paint.Deselect(); RefreshOptions(); Render(); }
                return true;
            }
            bool onCanvas = canvas.IsKeyboardFocused;
            if (onCanvas && (none || shift))
            {
                int n = shift ? 8 : 1;
                if (k == Key.Left) { Walk(-n, 0); return true; } if (k == Key.Right) { Walk(n, 0); return true; } if (k == Key.Up) { Walk(0, -n); return true; } if (k == Key.Down) { Walk(0, n); return true; }
                if (k == Key.Enter) { KeyDraw(m); return true; }
                if (k == Key.Space) { Play(!playing); return true; }
            }
            if (trial != null || paint.Busy) return false;
            if (ctrl && k == Key.C) { CopyPiece(); return true; }
            if (ctrl && k == Key.X) { if (paint.Copy()) { paint.DeleteSelected(); Render(); } return true; }
            if (ctrl && k == Key.V) { PastePiece(); return true; }
            if (ctrl && k == Key.A) { SelectEverything(); return true; }
            if (ctrl && k == Key.Left) { MoveFrame(-1); return true; }
            if (ctrl && k == Key.Right) { MoveFrame(1); return true; }
            if (shift && k == Key.Delete) { DeleteFrame(); return true; }
            if (!none) return false;
            switch (k)
            {
                case Key.Delete: case Key.Back: if (paint.HasSelection) { paint.DeleteSelected(); Render(); } return true;
                case Key.OemOpenBrackets: SetSize(paint.Size - 1); return true;
                case Key.OemCloseBrackets: SetSize(paint.Size + 1); return true;
                case Key.OemComma: StepFrame(-1); return true;
                case Key.OemPeriod: StepFrame(1); return true;
                case Key.N: doc.AddBlank(); FullNote(); return true;
                case Key.D: doc.Duplicate(); FullNote(); return true;
                case Key.O: onion.IsChecked = onion.IsChecked != true; return true;
                case Key.G: gridOn.IsChecked = gridOn.IsChecked != true; return true;
                case Key.M: mirrorX.IsChecked = mirrorX.IsChecked != true; return true;
                case Key.W: mirrorY.IsChecked = mirrorY.IsChecked != true; return true;
            }
            for (int i = 0; i < ToolKeys.Length; i++) if (k == ToolKeys[i]) { SetTool((Tool)i); if ((Tool)i == Tool.Text) { words.Focus(); words.SelectAll(); } return true; }
            return false;
        }

        // ---- notices and questions ----
        void Notice(string text) { var t = Get<TextBlock>("NoticeText"); t.Text = text; Show(Get<Border>("NoticeBox"), true); noticeTimer.Stop(); noticeTimer.Start(); Speak(t); }

        void HideNotice() { noticeTimer.Stop(); Show(Get<Border>("NoticeBox"), false); }

        DispatcherFrame waiting; int answer;
        void Answer(int n) { if (waiting == null) return; answer = n; waiting.Continue = false; }
        /// <summary>Shows a question inside the window and waits. Returns the number of the button, or -1 for Escape. The first button has the focus, so it must be safe.</summary>
        int Ask(string title, string text, params string[] buttons)
        {
            Settle(); HideNotice(); asking = true; answer = -1; var before = Keyboard.FocusedElement;
            Get<TextBlock>("AskTitle").Text = title; var body = Get<TextBlock>("AskText"); body.Text = text; Show(body, text != ""); var row = Get<StackPanel>("AskButtons"); row.Children.Clear();
            for (int i = 0; i < buttons.Length; i++) { int n = i; var b = new Button { Content = buttons[i], MinWidth = 84, Margin = new Thickness(0, 0, 8, 0) }; b.SetResourceReference(FrameworkElement.StyleProperty, i == 0 ? (object)"Primary" : typeof(Button)); b.Click += delegate { Answer(n); }; row.Children.Add(b); }
            var over = Get<Grid>("Over"); Show(over, true); Get<Grid>("Work").IsEnabled = Get<Grid>("StartPage").IsEnabled = false; w.UpdateLayout(); ((Button)row.Children[0]).Focus();
            waiting = new DispatcherFrame(); EventHandler gone = delegate { Answer(-1); }; w.Closed += gone;
            Dispatcher.PushFrame(waiting);      // the window keeps working while it waits
            w.Closed -= gone; waiting = null; asking = false; Show(over, false); Show(Get<Grid>("Keys"), false); Get<Grid>("Work").IsEnabled = Get<Grid>("StartPage").IsEnabled = true;
            if (before != null) before.Focus();
            return answer;
        }

        void ShowKeys()
        {
            if (asking) return;
            var g = Get<Grid>("Keys"); Show(g, true);
            if (g.Children.Count == 0)
            {
                string[] l = { "P  E  F  L  R  C", "Pencil, eraser, fill, line, box, circle", "I  T  S  V", "Pick color, text, stamp, select", "[   ]", "Thinner, thicker", "Shift + drag", "Straight lines, squares, round circles", "Right-click", "Erase", "Alt + click", "Pick a color", "M   W", "Mirror sideways, mirror up and down", "G   O", "Grid, show frame before",
                    "N   D", "Add a frame, duplicate it", ",   .", "Frame before, frame after", "Space", "Play or pause", "Ctrl + wheel", "Zoom. Drag with the wheel pressed to move around.", "Arrows, Enter", "Draw without a mouse" };
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto }); g.ColumnDefinitions.Add(new ColumnDefinition());
                for (int i = 0; i < l.Length; i++)
                {
                    if (i % 2 == 0) g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
                    var t = new TextBlock { Text = l[i], Margin = new Thickness(0, 3, 22, 3), FontWeight = i % 2 == 0 ? FontWeights.SemiBold : FontWeights.Normal, TextWrapping = TextWrapping.Wrap }; if (i % 2 == 1) t.SetResourceReference(TextBlock.ForegroundProperty, "Muted");
                    Grid.SetRow(t, i / 2); Grid.SetColumn(t, i % 2); g.Children.Add(t);
                }
            }
            Ask("Keyboard shortcuts", "", "Close");
        }

        // ---- new, open, save ----
        void NewFace() { if (asking || !MayLeave()) return; EndTrial(); ShowStart(); }

        void Begin(IList<Frame> frames, int speed, string file, string name)
        {
            Settle(); trial = null; EndTrial(); paint.Deselect(); path = file; faceName.Text = name; playing = false; HideStart(); doc.Start(frames, speed); canvas.SetZoom(1, null);
        }

        void PickFile()
        {
            if (asking) return;
            var d = new Microsoft.Win32.OpenFileDialog { Title = "Choose a picture or GIF", Filter = "Pictures and GIFs|*.png;*.gif;*.jpg;*.jpeg;*.bmp|All files|*.*" };
            if (d.ShowDialog(w) == true) OpenFile(d.FileName, false);
        }

        /// <summary>edit: opened from the app to be changed. Otherwise it is a picture to bring in.</summary>
        internal bool OpenFile(string file, bool edit)
        {
            Opened o; string name = Path.GetFileNameWithoutExtension(file);
            try { o = Files.Open(file, false); }
            catch (InvalidDataException e) { return Trouble(name, e.Message); }
            catch (IOException) { return Trouble(name, "The file could not be read. It may be open in another program."); }
            catch (UnauthorizedAccessException) { return Trouble(name, "Windows does not allow reading that file."); }
            catch (NotSupportedException) { return Trouble(name, "That is not a file name that can be opened."); }
            catch (ArgumentException) { return Trouble(name, "That is not a file name that can be opened."); }
            bool fresh = Get<Grid>("StartPage").IsVisible || edit;
            if (fresh && o.Width == o.Height)
            {
                bool mine = o.Exact && string.Equals(Path.GetDirectoryName(Path.GetFullPath(file)).TrimEnd('\\'), Path.GetFullPath(folder).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase) && Files.Extension(o.Frames.Length) == Path.GetExtension(file).ToLowerInvariant();
                Begin(o.Frames, o.SpeedMs, mine ? file : null, name);
                if (o.SourceFrames > o.Frames.Length) Notice("This GIF has " + o.SourceFrames + " frames. The Pixoo holds " + Document.MaxFrames + ", so some were left out.");
                return true;
            }
            StartImport(file, o, fresh); return true;
        }
        bool Trouble(string name, string why) { Later(delegate { Ask("\"" + name + "\" can't be opened", why, "OK"); }); return false; }
        void Later(Action a) { w.Dispatcher.BeginInvoke(a, DispatcherPriority.Background); }

        internal bool SaveFace()
        {
            if (asking || Get<Grid>("StartPage").IsVisible) return false;
            if (trial != null) { Notice(importing != null ? "Use this picture or cancel first." : "Use this effect or cancel it first."); return false; }
            Settle(); string name = Files.SafeName(faceName.Text);
            if (name == "") { faceName.Text = ""; faceName.Focus(); Notice("Give your face a name first."); return false; }
            if (name != faceName.Text) faceName.Text = name;
            string ext = Files.Extension(doc.Count), to = Path.Combine(folder, name + ext), old = path;
            bool same = path != null && string.Equals(path, to, StringComparison.OrdinalIgnoreCase);
            if (Directory.Exists(to)) { faceName.Focus(); Notice("There is a folder with that name. Choose another."); return false; }
            if (!same && File.Exists(to))
            {
                int a = Ask("Replace \"" + name + "\"?", "You already have a face with this name.", "Keep both", "Replace it", "Cancel");
                if (a == 0) { name = Files.FreeName(folder, name); faceName.Text = name; to = Path.Combine(folder, name + ext); } else if (a != 1) { faceName.Focus(); faceName.SelectAll(); return false; }
            }
            try { Directory.CreateDirectory(folder); Files.Save(to, doc.Frames, doc.SpeedMs); }
            catch (IOException e) { Log.Write("Face maker, save: " + e.Message); Ask("It wasn't saved", "Windows says: " + e.Message, "OK"); return false; }
            catch (UnauthorizedAccessException) { Ask("It wasn't saved", "Windows doesn't allow writing to " + folder + ".", "OK"); return false; }
            path = to; doc.MarkSaved(); Refresh(); Notice("Saved. \"" + name + "\" is in your faces now.");
            // a still picture that became an animation is a different file; two faces with one name would be confusing
            if (old != null && File.Exists(old) && !string.Equals(old, to, StringComparison.OrdinalIgnoreCase) && string.Equals(Path.ChangeExtension(old, ext), to, StringComparison.OrdinalIgnoreCase)
                && Ask("Remove the older version?", doc.Count > 1 ? "\"" + name + "\" moves now, so it was saved as a GIF. The still picture is there too." : "\"" + name + "\" is one picture now. The moving version is there too.", "Move it to the Recycle Bin", "Keep both") == 0 && !Shell.Recycle(old))
                Notice("The older version could not be removed.");
            if (saved != null) saved(to);
            return true;
        }

        // ---- the first page ----
        List<Tuple<PixelArt, int[][], int>> startArt;
        void SetUpStart()
        {
            Get<Button>("StartBack").Click += delegate { HideStart(); };
        }
        void FillStart()
        {
            startArt = new List<Tuple<PixelArt, int[][], int>>(); var g = Get<UniformGrid>("StartGrid");
            Action<string, PixelArt, Action> card = delegate(string name, PixelArt art, Action go)
            {
                var s = new StackPanel(); s.Children.Add(new Border { Width = 128, Height = 128, CornerRadius = new CornerRadius(6), Background = Brushes.Black, Child = art }); s.Children.Add(new TextBlock { Text = name, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 9, 0, 0) });
                var b = new Button { Content = s, Style = (Style)Get<Grid>("Root").FindResource("StartCard") }; AutomationProperties.SetName(b, name); b.Click += delegate { go(); }; g.Children.Add(b);
            };
            card("Blank", new PixelArt(Icons.Get("Blank"), 48), delegate { Begin(new[] { new Frame(Px.Blank(), Back.Black) }, 200, null, ""); canvas.Focus(); });
            foreach (var n in Starters.Names)
            {
                string name = n; int speed; var f = Starters.Make(name, out speed); var art = new PixelArt(128); art.Set(f[0].Flat());
                startArt.Add(Tuple.Create(art, f.Select(x => x.Flat()).ToArray(), speed)); card(name, art, delegate { Begin(f, speed, null, ""); canvas.Focus(); });
            }
            card("My own picture", new PixelArt(Icons.Get("Picture"), 48), delegate { PickFile(); });
        }
        bool started;
        void ShowStart() { if (startArt == null) FillStart(); Settle(); Show(Get<Button>("StartBack"), started); Show(Get<Grid>("StartPage"), true); Get<Grid>("Work").Visibility = Visibility.Hidden; Later(delegate { if (Get<Grid>("StartPage").IsVisible && !asking) ((Button)Get<UniformGrid>("StartGrid").Children[0]).Focus(); }); }
        void HideStart() { started = true; Show(Get<Grid>("StartPage"), false); Get<Grid>("Work").Visibility = Visibility.Visible; }
        void TickStart() { if (startArt != null && Get<Grid>("StartPage").IsVisible) foreach (var a in startArt) a.Item1.Set(a.Item2[clock.ElapsedMilliseconds / a.Item3 % a.Item2.Length]); }
    }
}
