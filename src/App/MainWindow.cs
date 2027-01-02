using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace PixooFaces
{
    /// <summary>The main window. All decisions are made in Controller; this only shows them and passes clicks on.</summary>
    sealed class MainWindow
    {
        public readonly Window W;
        readonly Controller c;
        readonly Action quit;
        readonly ObservableCollection<FaceCard> cards = new ObservableCollection<FaceCard>();
        readonly Dictionary<string, FaceCard> known = new Dictionary<string, FaceCard>();
        readonly Player player = new Player();
        readonly AmbientLight light = new AmbientLight();
        readonly DispatcherTimer frames, notice;
        readonly Stopwatch clock = Stopwatch.StartNew();
        readonly LedView led; readonly Image ambient;
        readonly TextBlock nowName, nowAbout, problemText, linkText, linkHelp, noticeText, brightText, emptyTitle, emptyText, addressError;
        readonly Border problemBox, noticeBox, dropHint; readonly System.Windows.Shapes.Ellipse linkDot;
        readonly Button checkAgain; readonly Slider bright; readonly CheckBox screen, startup, night; readonly StackPanel nightTimes; readonly TextBox nightFrom, nightTo; readonly TextBox search, addressBox, folderBox;
        readonly RadioButton autoAddress, typedAddress; readonly FrameworkElement right, settingsPage, empty;
        bool refreshing; int queued; bool settingsUseOwn;

        T Get<T>(string name) where T : class { return (T)W.FindName(name); }
        Brush B(string key) { return (Brush)W.FindResource(key); }

        public MainWindow(Controller controller, Action quitApp, string dataFolder)
        {
            data = dataFolder; updater = new Updater(Program.UpdateServer);
            c = controller; quit = quitApp;
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("MainWindow.xaml")) W = (Window)XamlReader.Load(s);
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("icon.ico")) W.Icon = BitmapFrame.Create(s, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
            led = Get<LedView>("Led"); ambient = Get<Image>("Ambient"); ambient.Source = light.Bitmap;
            nowName = Get<TextBlock>("NowName"); nowAbout = Get<TextBlock>("NowAbout"); problemText = Get<TextBlock>("ProblemText"); linkText = Get<TextBlock>("LinkText"); linkHelp = Get<TextBlock>("LinkHelp"); noticeText = Get<TextBlock>("NoticeText"); brightText = Get<TextBlock>("BrightText");
            emptyTitle = Get<TextBlock>("EmptyTitle"); emptyText = Get<TextBlock>("EmptyText"); addressError = Get<TextBlock>("AddressError");
            problemBox = Get<Border>("ProblemBox"); noticeBox = Get<Border>("NoticeBox"); dropHint = Get<Border>("DropHint"); linkDot = Get<System.Windows.Shapes.Ellipse>("LinkDot");
            checkAgain = Get<Button>("CheckAgain"); bright = Get<Slider>("Bright"); screen = Get<CheckBox>("Screen"); startup = Get<CheckBox>("Startup");
            search = Get<TextBox>("Search"); addressBox = Get<TextBox>("AddressBox"); folderBox = Get<TextBox>("FolderBox"); autoAddress = Get<RadioButton>("AutoAddress"); typedAddress = Get<RadioButton>("TypedAddress");
            right = Get<FrameworkElement>("Right"); settingsPage = Get<FrameworkElement>("SettingsPage"); empty = Get<FrameworkElement>("Empty");
            night = Get<CheckBox>("Night"); nightTimes = Get<StackPanel>("NightTimes"); nightFrom = Get<TextBox>("NightFrom"); nightTo = Get<TextBox>("NightTo");
            Get<ItemsControl>("Grid").ItemsSource = cards;

            checkAgain.Click += delegate { c.Link.CheckNow(); };
            RoutedEventHandler nightChanged = delegate { nightTimes.IsEnabled = night.IsChecked == true; };
            night.Checked += nightChanged; night.Unchecked += nightChanged;
            bright.ValueChanged += delegate { brightText.Text = (int)bright.Value + "%"; if (!refreshing) c.Link.SetBrightness((int)bright.Value); };
            RoutedEventHandler screenChanged = delegate { if (!refreshing) c.SetScreen(screen.IsChecked == true); };     // not Click, which screen readers do not raise
            screen.Checked += screenChanged; screen.Unchecked += screenChanged;
            search.TextChanged += delegate { Refresh(); };
            search.PreviewKeyDown += delegate(object s, KeyEventArgs e) { if (e.Key == Key.Escape) { search.Text = ""; e.Handled = true; } };
            Get<Button>("Add").Click += delegate { PickFiles(); };
            Get<Button>("OpenFolder").Click += delegate { OpenFolder(c.Settings.Folder); };
            Get<Button>("OpenSettings").Click += delegate { ShowSettings(true); };
            Get<Button>("Calibrate").Click += delegate
            {
                var n = ColorWindow.Show(W, c); if (n == null) return;
                c.Settings.Color = n; bool saved = c.Settings.Save(); ShowColorNote(); Notice(!saved ? "The colors could not be saved. Windows did not allow writing to the app's Data folder." : n.IsOff ? "Color correction is off." : "Colors saved. Every face uses them now.");
            };
            Get<Button>("CancelSettings").Click += delegate { ShowSettings(false); };
            Get<Button>("SaveSettings").Click += delegate { SaveSettings(); };
            Get<Button>("Quit").Click += delegate { quit(); };
            Get<Button>("OpenLog").Click += delegate { OpenPath(Program.LogFile); };
            Get<Button>("Browse").Click += delegate { string p = Shell.PickFolder(W, folderBox.Text); if (p != null) { folderBox.Text = p; settingsUseOwn = false; } };
            Get<Button>("OwnFolder").Click += delegate { settingsUseOwn = true; folderBox.Text = Path.Combine(Program.AppFolder, "Faces"); };
            typedAddress.Checked += delegate { addressBox.IsEnabled = true; if (!refreshing) addressBox.Focus(); };
            autoAddress.Checked += delegate { addressBox.IsEnabled = false; addressError.Visibility = Visibility.Collapsed; };
            W.PreviewKeyDown += delegate(object s, KeyEventArgs e)
            {
                if (e.Key == Key.F && Keyboard.Modifiers == ModifierKeys.Control && right.IsVisible) { search.Focus(); search.SelectAll(); e.Handled = true; }
                else if (e.Key == Key.Escape && settingsPage.IsVisible) { ShowSettings(false); e.Handled = true; }
            };
            W.DragOver += delegate(object s, DragEventArgs e) { bool ok = e.Data.GetDataPresent(DataFormats.FileDrop); e.Effects = ok ? DragDropEffects.Copy : DragDropEffects.None; dropHint.Visibility = ok ? Visibility.Visible : Visibility.Collapsed; e.Handled = true; };
            W.DragLeave += delegate { dropHint.Visibility = Visibility.Collapsed; };
            W.Drop += delegate(object s, DragEventArgs e) { dropHint.Visibility = Visibility.Collapsed; var f = e.Data.GetData(DataFormats.FileDrop) as string[]; if (f != null) AddFaces(f); };
            W.SourceInitialized += delegate { Shell.DarkTitleBar(W); };
            led.LayoutUpdated += delegate { PlaceLight(); };

            c.Changed += delegate { if (System.Threading.Interlocked.Exchange(ref queued, 1) == 0) W.Dispatcher.BeginInvoke(new Action(delegate { queued = 0; Refresh(); })); };
            SetUpTutorial(); SetUpUpdates(); SetUpGallery();
            frames = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(25) };
            frames.Tick += delegate { Tick(); };
            notice = new DispatcherTimer { Interval = TimeSpan.FromSeconds(8) };
            notice.Tick += delegate { notice.Stop(); noticeBox.Visibility = Visibility.Collapsed; };
            W.IsVisibleChanged += delegate { Run(); }; W.StateChanged += delegate { Run(); };
            Refresh();
            if (!c.Settings.TutorialDone) ShowStep(1);
        }

        // ---- tutorial ----
        FrameworkElement tutorial; int step;
        static readonly string[] Titles = { "", "Connect your Pixoo 64", "Pick a face", "You're set" };
        static readonly string[] Texts = { "",
            "Pixoo Faces puts pictures, GIFs and live info on your Pixoo from this PC. First, let's find it.",
            "Show now puts a face on the Pixoo right away. Make default also brings it back every time the app starts. Some faces ask for a city or channel first: choose Set up. Try one, and watch the panel on the left.",
            "A few things that are good to know." };

        void SetUpTutorial()
        {
            tutorial = Get<FrameworkElement>("TutorialPage"); Get<ItemsControl>("StepFaces").ItemsSource = cards;
            Get<Button>("ShowTutorial").Click += delegate { ShowSettings(false); ShowStep(1); };
            Get<Button>("StepNext").Click += delegate { if (step < 3) ShowStep(step + 1); else EndTutorial(); };
            Get<Button>("StepBack").Click += delegate { ShowStep(step - 1); };
            Get<Button>("StepSkip").Click += delegate { EndTutorial(); };
            Get<Button>("FindAgain").Click += delegate { c.Link.CheckNow(); };
            Get<Button>("FindUse").Click += delegate
            {
                bool ok = PixooLink.LooksLikeAddress(Get<TextBox>("FindAddress").Text);
                Get<TextBlock>("FindError").Visibility = ok ? Visibility.Collapsed : Visibility.Visible;
                if (ok) c.SetAddress(Get<TextBox>("FindAddress").Text);
            };
            Get<Button>("FindAuto").Click += delegate { Get<TextBox>("FindAddress").Text = ""; c.SetAddress(""); };
            var start = Get<CheckBox>("StepStartup"); start.IsChecked = Shell.StartsWithWindows;
            RoutedEventHandler h = delegate { if (!refreshing) Shell.StartsWithWindows = start.IsChecked == true; };
            start.Checked += h; start.Unchecked += h;
        }

        void ShowStep(int n)
        {
            step = n; search.Text = "";
            right.Visibility = settingsPage.Visibility = Visibility.Collapsed; tutorial.Visibility = Visibility.Visible;
            Get<TextBlock>("StepCount").Text = "Step " + n + " of 3"; Get<TextBlock>("StepTitle").Text = Titles[n]; Get<TextBlock>("StepText").Text = Texts[n];
            for (int i = 1; i <= 3; i++) Get<FrameworkElement>("Step" + i).Visibility = i == n ? Visibility.Visible : Visibility.Collapsed;
            Get<Button>("StepBack").Visibility = n > 1 ? Visibility.Visible : Visibility.Collapsed;
            Get<Button>("StepSkip").Visibility = n < 3 ? Visibility.Visible : Visibility.Collapsed;
            if (n == 3) { refreshing = true; Get<CheckBox>("StepStartup").IsChecked = Shell.StartsWithWindows; refreshing = false; }
            Refresh(); W.Dispatcher.BeginInvoke(new Action(delegate { Get<Button>("StepNext").Focus(); }));
        }

        void EndTutorial()
        {
            step = 0; tutorial.Visibility = Visibility.Collapsed; right.Visibility = Visibility.Visible;
            c.Settings.TutorialDone = true; c.Settings.Save();
        }

        void RefreshTutorial(LinkState st)
        {
            if (step == 0) return;
            Get<System.Windows.Shapes.Ellipse>("FindDot").Fill = B(st == LinkState.Connected ? "Good" : st == LinkState.Missing ? "Bad" : "Muted");
            Get<TextBlock>("FindTitle").Text = st == LinkState.Connected ? "Found your Pixoo" : st == LinkState.Missing ? "No Pixoo found yet" : "Looking for your Pixoo";
            Get<TextBlock>("FindText").Text = st == LinkState.Connected ? "It's connected and ready." : st == LinkState.Missing ? WhyMissing() : "This takes a few seconds.";
            Get<FrameworkElement>("FindHelp").Visibility = st == LinkState.Missing ? Visibility.Visible : Visibility.Collapsed;
            Get<FrameworkElement>("FindAgain").Visibility = st == LinkState.Missing ? Visibility.Visible : Visibility.Collapsed;
            Get<FrameworkElement>("FindAuto").Visibility = c.Settings.PixooAddress != "" ? Visibility.Visible : Visibility.Collapsed;
            Get<Button>("StepNext").Style = (Style)W.FindResource(step == 1 && st != LinkState.Connected ? (object)typeof(Button) : "Primary");
            Get<Button>("StepNext").Content = step == 3 ? "Done" : step == 1 && st != LinkState.Connected ? "Continue anyway" : "Next";
        }

        string WhyMissing()
        {
            if (c.Settings.PixooAddress != "") return "Nothing answered at " + c.Settings.PixooAddress + ". Check the address, or choose Find it automatically below.";
            return c.Link.Message.Contains("Divoom") ? "Divoom's lookup didn't answer. Check this PC's internet connection, or type the address below." : "Go through the list below. This page updates by itself.";
        }

        /// <summary>The page with the faces, where updates report how they are going.</summary>
        void ShowFaces() { step = 0; tutorial.Visibility = settingsPage.Visibility = Visibility.Collapsed; right.Visibility = Visibility.Visible; }

        // ---- updates ----
        readonly Updater updater; readonly string data; UpdateInfo update; bool updating; DispatcherTimer daily;

        void SetUpUpdates()
        {
            Get<Button>("CheckUpdates").Click += delegate { LookForUpdate(true); };
            Get<Button>("UpdateNow").Click += delegate { Install(); };
            Get<Button>("UpdateNews").Click += delegate { OpenPath(Updater.ProjectPage + "/releases/latest"); };
            Get<Button>("UpdateLater").Click += delegate { Get<Border>("UpdateBox").Visibility = Visibility.Collapsed; };
            Get<Button>("Star").Click += delegate { OpenPath(Updater.ProjectPage); }; Get<Button>("StepStar").Click += delegate { OpenPath(Updater.ProjectPage); };
            Get<Button>("OpenDiscord").Click += delegate { OpenPath("https://discord.gg/GNHTNJZ9vy"); };
            Get<Button>("OpenProject").Click += delegate { OpenPath(Updater.ProjectPage); };
            daily = new DispatcherTimer { Interval = TimeSpan.FromSeconds(Program.UpdateServer != null ? 1 : 3) };
            daily.Tick += delegate { daily.Interval = TimeSpan.FromHours(24); if (c.Settings.CheckForUpdates) LookForUpdate(false); };
            daily.Start();
        }

        /// <summary>A new version was found while the window is closed.</summary>
        public event Action<UpdateInfo> UpdateFound;
        public UpdateInfo Update { get { return update; } }
        void ShowVersion(string more) { Get<TextBlock>("VersionText").Text = "You have version " + Program.Version + ". " + more; }

        void LookForUpdate(bool asked)
        {
            if (asked) ShowVersion("Checking...");
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                UpdateInfo u = null; string failed = null;
                try { u = updater.Check(Program.Version); } catch (Exception e) { failed = e is InvalidDataException ? e.Message : "Couldn't reach GitHub. Check the internet and try again."; Log.Write("Update check: " + e.Message); }
                W.Dispatcher.BeginInvoke(new Action(delegate
                {
                    if (failed != null && !asked) daily.Interval = TimeSpan.FromMinutes(2);     // the Wi-Fi may not be up yet
                    if (asked) ShowVersion(failed ?? (u == null ? "That's the newest one." : "Version " + u.Version + " is ready. You'll find Update and restart above your faces."));
                    if (u == null || updating) return;
                    update = u; OfferUpdate("Version " + u.Version + " of Pixoo Faces is ready. You have " + Program.Version + ".");
                    var h = UpdateFound; if (h != null && !asked && !W.IsVisible) h(u);
                }));
            });
        }

        void OfferUpdate(string text) { Get<TextBlock>("UpdateText").Text = text; Get<Border>("UpdateBox").Visibility = Visibility.Visible; }

        public void Install()
        {
            if (update == null || updating || !CloseMaker()) return;
            ShowFaces(); updating = true; var u = update; Get<Button>("UpdateNow").IsEnabled = Get<Button>("UpdateLater").IsEnabled = false; OfferUpdate("Downloading version " + u.Version + "...");
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                string wrong = null;
                try { updater.Install(u, Shell.Exe, data); }
                catch (UnauthorizedAccessException) { wrong = "Windows did not allow changing the app's folder. Choose What's new to download it yourself."; }
                catch (Exception e) { wrong = "The update didn't work. " + e.Message; }
                W.Dispatcher.BeginInvoke(new Action(delegate
                {
                    if (wrong == null) { if (Program.Restart(quit)) return; updating = false; update = null; OfferUpdate("Version " + u.Version + " is in place. It starts the next time you open Pixoo Faces."); Get<Button>("UpdateNow").Visibility = Visibility.Collapsed; Get<Button>("UpdateLater").IsEnabled = true; return; }
                    Log.Write(wrong); updating = false; Get<Button>("UpdateNow").IsEnabled = Get<Button>("UpdateLater").IsEnabled = true; OfferUpdate(wrong);
                }));
            });
        }

        void Run() { if (W.IsVisible && W.WindowState != WindowState.Minimized) { Refresh(); frames.Start(); } else frames.Stop(); }

        void Tick()
        {
            long ms = clock.ElapsedMilliseconds;
            var f = player.Next(ms, false);
            if (f != null) { led.SetFrame(f); light.Paint(f, led.Off); }
            bool still = !SystemParameters.ClientAreaAnimation;     // Windows setting "Animation effects"
            if (getting) { foreach (var x in getCards) x.Tick(ms, still); } else foreach (var x in cards) x.Tick(ms, still);
        }

        Rect lightAt;
        void PlaceLight()
        {
            if (!led.IsVisible) return;
            var f = led.Frame; if (f.Width < 1) return;
            var p = led.TranslatePoint(new Point(f.X, f.Y), (UIElement)W.Content);
            double n = f.Width * AmbientLight.Scale; var r = new Rect(p.X - (n - f.Width) / 2, p.Y - (n - f.Width) / 2, n, n);
            if (r == lightAt) return;
            lightAt = r; ambient.Width = ambient.Height = n; ambient.Margin = new Thickness(r.X, r.Y, -n, -n);
        }

        public void Notice(string text) { noticeText.Text = text; noticeBox.Visibility = Visibility.Visible; notice.Stop(); notice.Start(); }

        // ---- the buttons of the face that is on ----
        string buttonsNow = ""; readonly List<Action<Dictionary<string, string>>> buttonValues = new List<Action<Dictionary<string, string>>>();

        void ShowButtons(Face f)
        {
            var p = Get<WrapPanel>("NowButtons"); var v = f == null || f.Buttons.Count == 0 || c.NeedsSetUp(f) ? null : c.Choices.For(f.Id, f.Settings);
            var all = v == null ? new List<FaceButton>() : f.Buttons.Where(b => b.Text(v) != null).ToList();
            string now = f == null ? "" : f.Id + "\n" + f.Stamp + "\n" + string.Join("\n", all.Select(b => b.Text(v)));
            if (now != buttonsNow)      // made again only when they change, so the keyboard stays where it is
            {
                buttonsNow = now; p.Children.Clear(); buttonValues.Clear();
                foreach (var b in all) p.Children.Add(b.Add != null ? Counter(f, b, b.Text(v)) : b.Flip != null ? Flip(f, b, b.Text(v)) : Plain(f, b, b.Text(v), 1, b.Text(v)));
            }
            foreach (var a in buttonValues) a(v);
            p.Visibility = all.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        }

        void Press(Face f, FaceButton b, int times) { if (!c.Press(f.Id, b, times)) Notice("Windows did not let the app save this. It lasts until you quit."); }

        Button Plain(Face f, FaceButton b, string text, int times, string name)
        {
            var k = new Button { Content = new TextBlock { Text = text, MaxWidth = 210, TextTrimming = TextTrimming.CharacterEllipsis }, Margin = new Thickness(0, 0, 8, 8) };
            System.Windows.Automation.AutomationProperties.SetName(k, name); k.Click += delegate { Press(f, b, times); }; return k;
        }

        /// <summary>Minus, the name with its number, and plus, in one piece.</summary>
        UIElement Counter(Face f, FaceButton b, string text)
        {
            var less = Plain(f, b, "\u2212", -1, text + " minus"); var more = Plain(f, b, "+", 1, text + " plus"); less.Margin = more.Margin = new Thickness(0);
            less.Padding = more.Padding = new Thickness(13, 6, 13, 8); less.FontSize = more.FontSize = 16;
            var n = new TextBlock { FontWeight = FontWeights.SemiBold, MinWidth = 18, TextAlignment = TextAlignment.Center }; buttonValues.Add(delegate(Dictionary<string, string> v) { n.Text = v[b.Add]; });
            var s = new StackPanel { Orientation = Orientation.Horizontal }; s.Children.Add(less); s.Children.Add(new TextBlock { Text = text, Foreground = B("Muted"), MaxWidth = 110, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 7, 1) });
            n.VerticalAlignment = VerticalAlignment.Center; n.Margin = new Thickness(0, 0, 8, 1); s.Children.Add(n); s.Children.Add(more);
            return new Border { Child = s, Background = B("Surface"), CornerRadius = new CornerRadius(7), Margin = new Thickness(0, 0, 8, 8) };
        }

        UIElement Flip(Face f, FaceButton b, string text)
        {
            var k = new CheckBox { Style = (Style)W.FindResource("Switch"), Content = new TextBlock { Text = text, MaxWidth = 150, TextTrimming = TextTrimming.CharacterEllipsis }, Margin = new Thickness(0, 2, 18, 10) };
            System.Windows.Automation.AutomationProperties.SetName(k, text); RoutedEventHandler turn = delegate { if (!refreshing) Press(f, b, 1); }; k.Checked += turn; k.Unchecked += turn;       // not Click, which screen readers don't cause
            buttonValues.Add(delegate(Dictionary<string, string> v) { k.IsChecked = v[b.Flip] == "1"; }); return k;
        }

        void Refresh()
        {
            refreshing = true;
            try
            {
                string on = c.CurrentId; var all = c.Store.Faces; var cur = on == null ? null : c.Store.Get(on);
                string find = search.Text.Trim(); var show = new List<FaceCard>();
                foreach (var f in all)
                {
                    FaceCard k;
                    if (!known.TryGetValue(f.Id, out k)) known[f.Id] = k = new FaceCard(f.Id, c.ShowNow, c.MakeDefault, More, Locate, SetUp);
                    k.Update(f, c.PreviewOf(f), Same(f.Id, on), Same(f.Id, c.Settings.DefaultFace), c.Link.State != LinkState.Connected ? "Waiting for the Pixoo" : c.Link.ScreenOn == false ? "Screen is off" : "On now", f.IsScript && c.InBackground(f.Id), f.IsScript ? c.ScriptProblem(f.Id) : null, c.NeedsSetUp(f));
                    if (!getting && category != null && f.Category != category) continue;
                    if (getting || find == "" || (f.Name + " " + f.Description).IndexOf(find, StringComparison.CurrentCultureIgnoreCase) >= 0) show.Add(k);
                }
                foreach (var gone in known.Keys.Where(k => !all.Any(f => f.Id == k)).ToList()) known.Remove(gone);
                if (!show.SequenceEqual(cards)) { cards.Clear(); foreach (var k in show) cards.Add(k); }

                if (getting) RefreshGallery(find);
                else
                {
                    ShowChips(all.Select(f => f.Category).Distinct().ToList());
                    empty.Visibility = show.Count == 0 && c.Store.Loaded ? Visibility.Visible : Visibility.Collapsed;
                    emptyTitle.Text = c.Store.Problem != null ? "Can't open the Faces folder" : all.Count == 0 ? "No faces yet" : find == "" ? "No faces here" : "No faces match \"" + find + "\"";
                    emptyText.Text = c.Store.Problem ?? (all.Count == 0 ? "Make one, get some from the gallery, or drop a picture here." : "Try another word or category.");
                    var eb = Get<Button>("EmptyButton"); eb.Content = "Get faces"; eb.Visibility = c.Store.Problem == null && all.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
                }

                nowName.Text = cur != null ? cur.Name : on ?? "Nothing on yet";
                nowAbout.Text = cur != null ? cur.Description : on == null ? "Pick a face and choose Show now. Until then the Pixoo keeps what it has." : "";
                if (cur != null && cur.IsScript && c.Image == null && c.FaceProblem == null) nowAbout.Text = "Waiting for the first picture.";
                if (on != null && c.Link.State == LinkState.Connected && c.Link.ScreenOn == false) nowAbout.Text = "The Pixoo screen is off.";
                if (on != null && c.Link.State == LinkState.Missing) nowAbout.Text = "Goes back on when the Pixoo is found.";
                if (c.AlertFrom != null) nowAbout.Text = "Pop-up from " + c.AlertFrom + ".";
                ShowButtons(cur);
                string bad = c.FaceProblem ?? (c.Link.Refused != "" ? c.Link.Refused : null);
                problemBox.Visibility = bad == null ? Visibility.Collapsed : Visibility.Visible; problemText.Text = bad ?? ""; problemText.ToolTip = bad;

                var st = c.Link.State;
                RefreshTutorial(st);
                linkDot.Fill = B(st == LinkState.Connected ? "Good" : st == LinkState.Missing ? "Bad" : "Muted");
                string[] say = c.Link.Message.Split(new[] { ". " }, 2, StringSplitOptions.None);
                linkHelp.Text = say.Length > 1 ? say[1] : ""; linkHelp.Visibility = st == LinkState.Missing ? Visibility.Visible : Visibility.Collapsed;
                led.Opacity = st == LinkState.Missing ? 0.45 : 1; ambient.Opacity = st == LinkState.Missing ? 0 : 1;
                linkText.Text = st == LinkState.Missing ? say[0] : st == LinkState.Looking ? "Looking for the Pixoo" : on != null && c.Image != null && !c.Link.UpToDate ? "Sending to the Pixoo" : c.Link.ScreenOn == false ? "Pixoo connected, screen is off" : "Pixoo connected";
                linkText.ToolTip = st == LinkState.Connected ? "Address: " + c.Link.Address : null;
                linkText.Foreground = B(st == LinkState.Missing ? "Bad" : "Muted");
                checkAgain.Visibility = st == LinkState.Missing ? Visibility.Visible : Visibility.Collapsed;
                bright.IsEnabled = screen.IsEnabled = st == LinkState.Connected;
                if (c.Link.Brightness != null) { if (!bright.IsMouseCaptureWithin) bright.Value = c.Link.Brightness.Value; } else brightText.Text = "";
                screen.IsChecked = c.Link.ScreenOn != false;
                bool off = c.Link.ScreenOn == false && st == LinkState.Connected;
                if (off != led.Off) { led.Off = off; player.Again(); }
                var img = c.Image ?? (cur != null || on == null ? null : player.Image);
                if (img == null) { player.Set(null); led.SetFrame(null); light.Paint(null, true); } else player.Set(img);
            }
            finally { refreshing = false; }
        }

        static bool Same(string a, string b) { return string.Equals(a, b, StringComparison.OrdinalIgnoreCase); }

        void More(FaceCard k, object from)
        {
            var m = new ContextMenu { PlacementTarget = from as UIElement, Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom }; m.Resources = W.Resources;
            if (k.Face.IsScript)
            {
                bool now = c.InBackground(k.Id);
                Item(m, "Run in background", delegate { c.SetBackground(k.Id, !now); if (!now) Notice(k.Name + " now runs whenever the app does, and can pop up over other faces."); }).IsChecked = now;
                if (k.Face.Keys.Count + k.Face.Settings.Count > 0) Item(m, "Set up", delegate { SetUp(k); });
                m.Items.Add(new Separator());
            }
            if (k.Face.Problem == null)
            {
                Item(m, "Copy picture for sharing", delegate { CopyPicture(k); });
                string draw = !k.Face.IsScript ? k.Face.PictureFile : null;
                if (draw != null) Item(m, "Edit in face maker", delegate { OpenMaker(draw); });
                if (k.Face.Folder == null || Same(k.Face.Folder.TrimEnd('\\'), c.Store.Root.TrimEnd('\\')) || !Gallery.CameFromGallery(k.Face.Folder)) Item(m, "Share with the community", delegate { AccountWindows.Share(W, community, k.Face, Path.Combine(data, "Shared"), Notice, AccountChanged); });
                m.Items.Add(new Separator());
            }
            Item(m, "Open file location", delegate { Locate(k); });
            if (k.IsDefault) Item(m, "Stop using as default", delegate { c.ClearDefault(); });
            Item(m, "Remove from Faces folder", delegate { Remove(k); });
            m.IsOpen = true;
        }

        void Locate(FaceCard k) { Process.Start("explorer.exe", "/select,\"" + PathOf(k.Face) + "\""); }

        static MenuItem Item(ItemsControl m, string text, Action act) { var i = new MenuItem { Header = text }; i.Click += delegate { act(); }; m.Items.Add(i); return i; }

        void SetUp(FaceCard k) { FaceWindows.SetUp(W, c, k.Face, OpenPath, Notice, delegate { if (c.CurrentId == null || !k.IsOn) c.ShowNow(k.Id); }); }

        void CopyPicture(FaceCard k)
        {
            var i = k.IsOn && c.Image != null ? c.Image : c.PreviewOf(k.Face);
            if (i == null) { Notice(k.Name + " has no picture yet. Show it once first."); return; }
            try
            {
                var p = SharePicture.Draw(i.Frames[0]); string file = SharePicture.Save(p, k.Name, Program.PicturesFolder);
                try { Clipboard.SetImage(p); Notice("Copied. Paste it into Discord or any chat with Ctrl+V. It is also in " + Path.GetDirectoryName(file) + "."); }
                catch (System.Runtime.InteropServices.COMException) { Notice("Saved as " + file + "."); }       // another program holds the clipboard
            }
            catch (IOException e) { Notice("The picture could not be saved. " + e.Message); }
            catch (UnauthorizedAccessException e) { Notice("The picture could not be saved. " + e.Message); }
        }

        // ---- face maker ----
        MakerWindow maker;
        void OpenMaker(string path)
        {
            if (maker != null && maker.IsOpen) { if (path == null) { maker.Focus(); return; } if (!maker.TryClose()) return; }
            try { Directory.CreateDirectory(c.Settings.Folder); } catch (IOException e) { Notice(e.Message); return; } catch (UnauthorizedAccessException e) { Notice(e.Message); return; }
            maker = new MakerWindow(W, c.Settings.Folder, path, c.TryOut, delegate(string file)
            {
                foreach (var other in new[] { ".png", ".gif" }) { string was = Path.ChangeExtension(file, other); if (!Same(was, file) && !File.Exists(was)) c.Renamed(Path.GetFileName(was), Path.GetFileName(file)); }
                ShowTab(false); category = null; search.Text = ""; Notice("Saved " + Path.GetFileNameWithoutExtension(file) + ". It's with your faces now."); });
            maker.Show();
        }
        /// <summary>False when the person wants to go back to unsaved work.</summary>
        public bool CloseMaker() { return maker == null || !maker.IsOpen || maker.TryClose(); }

        // ---- the two pages and their categories ----
        string category; bool getting; readonly List<string> chipNames = new List<string>();

        void ShowTab(bool get)
        {
            if (getting == get) return;
            getting = get; category = null;
            Get<RadioButton>(get ? "TabGet" : "TabMine").IsChecked = true;
            Get<FrameworkElement>("Scroller").Visibility = get ? Visibility.Collapsed : Visibility.Visible; Get<FrameworkElement>("GetScroller").Visibility = get ? Visibility.Visible : Visibility.Collapsed;
            Get<FrameworkElement>("Add").Visibility = Get<FrameworkElement>("OpenFolder").Visibility = get ? Visibility.Collapsed : Visibility.Visible;
            Get<FrameworkElement>("AccountButton").Visibility = get ? Visibility.Visible : Visibility.Collapsed;
            if (get) { statesAt = DateTime.MinValue; LoadGallery(false); }      // the list may have grown since the app started
            Refresh();
        }

        void ShowChips(IEnumerable<string> present)
        {
            var names = Categories.All.Where(present.Contains).ToList();
            if (names.Count < 2) names.Clear(); else names.Insert(0, "All");
            if (category != null && !names.Contains(category)) category = null;
            var p = Get<WrapPanel>("Chips");
            if (!names.SequenceEqual(chipNames))
            {
                chipNames.Clear(); chipNames.AddRange(names); p.Children.Clear();
                foreach (var n in names)
                {
                    string me = n == "All" ? null : n; var b = new RadioButton { Content = n, GroupName = "chips", Style = (Style)W.FindResource("Chip"), Tag = me };
                    b.Checked += delegate { if (!refreshing) { category = me; Refresh(); } }; p.Children.Add(b);
                }
            }
            foreach (RadioButton b in p.Children) b.IsChecked = (string)b.Tag == category;
            p.Visibility = names.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
        }

        // ---- get faces ----
        Gallery gallery; Community community; int waiting; List<GalleryCard> offers; bool loading; string galleryProblem;
        readonly ObservableCollection<GalleryCard> getCards = new ObservableCollection<GalleryCard>();

        void SetUpGallery()
        {
            community = new Community(data, Program.CommunityServer); AccountChanged();
            Get<Button>("AccountButton").Click += delegate { OpenAccount(); }; Get<Button>("OpenAccount").Click += delegate { OpenAccount(); };
            gallery = new Gallery(data, Program.GalleryServer) { SharedFile = community.PublicFile }; Get<ItemsControl>("GetGrid").ItemsSource = getCards;
            Get<RadioButton>("TabMine").Checked += delegate { ShowTab(false); }; Get<RadioButton>("TabGet").Checked += delegate { ShowTab(true); };
            Get<Button>("Make").Click += delegate { OpenMaker(null); };
            Get<Button>("EmptyButton").Click += delegate { if (getting) LoadGallery(true); else ShowTab(true); };
        }

        void OpenAccount() { AccountWindows.Open(W, community, Notice, AccountChanged, Review); }
        void Review() { ReviewWindow.Open(W, community, delegate { AccountChanged(); LoadGallery(true); }); }

        /// <summary>After logging in or out. Owners also see how many faces wait for them.</summary>
        void AccountChanged()
        {
            waiting = 0; ShowAccount();
            if (community.LoggedIn) System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                int n = 0; try { if (community.Me().Owner) n = community.WaitingCount(); } catch (Exception e) { Log.Write("Account: " + e.Message); }
                W.Dispatcher.BeginInvoke(new Action(delegate { waiting = n; ShowAccount(); }));
            });
        }

        void ShowAccount() { Get<Button>("AccountButton").Content = Get<Button>("OpenAccount").Content = !community.LoggedIn ? "Log in" : waiting > 0 ? "Account (" + waiting + ")" : "Account"; }

        /// <summary>The menu on a face that someone shared through the app.</summary>
        void MoreShared(GalleryCard k, object from)
        {
            var m = new ContextMenu { PlacementTarget = from as UIElement, Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom }; m.Resources = W.Resources;
            Item(m, "Report this face", delegate { AccountWindows.Report(W, community, k.Face, Notice, AccountChanged); });
            m.IsOpen = true;
        }

        void LoadGallery(bool fresh)
        {
            if (loading) return;
            loading = true; galleryProblem = null; Refresh();
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                List<GalleryFace> got = null; string wrong = null;
                try { got = gallery.Load(fresh); var more = community.Approved(); gallery.Tidy(more, "shared"); got.AddRange(more); } catch (GalleryException e) { wrong = e.Message; } catch (Exception e) { Log.Write("Gallery: " + e); wrong = "The gallery could not be read. Try again later."; }
                W.Dispatcher.BeginInvoke(new Action(delegate
                {
                    loading = false; galleryProblem = wrong;
                    if (got != null)
                    {
                        var had = offers ?? new List<GalleryCard>(); statesAt = DateTime.MinValue;
                        offers = got.Select(f => had.FirstOrDefault(k => k.Face.Id == f.Id && k.Face.Revision == f.Revision && k.Face.Files.Select(x => x.Sha256).SequenceEqual(f.Files.Select(x => x.Sha256))) ?? new GalleryCard(f, GetFace, MoreShared)).OrderBy(k => k.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
                        if (gallery.FromCache) Notice("GitHub can't be reached right now, so this is the list from last time."); }
                    Refresh(); LoadPreviews();
                }));
            });
        }

        void LoadPreviews()
        {
            if (offers == null) return;
            var todo = offers.Where(k => !k.Asked).ToList(); foreach (var k in todo) k.Asked = true;
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                foreach (var x in todo) { var k = x; FaceImage i = null; try { i = gallery.Preview(k.Face); } catch (Exception e) { Log.Write("Preview: " + e.Message); } W.Dispatcher.BeginInvoke(new Action(delegate { k.SetPreview(i); })); }
            });
        }

        readonly HashSet<string> adding = new HashSet<string>(); Dictionary<string, InstallState> states; DateTime statesAt;
        void GetFace(GalleryCard k)
        {
            if (k.Face.Kind == "script" && (k.Shared || !c.Settings.ScriptsExplained))
            {
                if (!FaceWindows.Ask(W, "Add " + k.Name, "\"" + k.Name + "\" is a live face" + (k.Shared ? " that someone from the community made" : "") + ". It runs a small script on this PC. A person checked it before it was added here, but as with any program, add only what you want.\n\nIt starts only when you show it, make it the default or run it in the background.", "Add it", "Cancel")) return;
                c.Settings.ScriptsExplained = true; c.Settings.Save();
            }
            string folder = c.Settings.Folder, id = Gallery.FolderFor(k.Face); bool update = k.State == InstallState.UpdateReady;
            if (update && gallery.HasOwnChanges(k.Face, folder) && !FaceWindows.Ask(W, "Update " + k.Name, "You changed \"" + k.Name + "\". The update keeps your version beside it as a copy.", "Update", "Cancel")) return;
            string installed = update ? gallery.InstalledFolder(k.Face, folder) ?? id : id;
            adding.Add(k.Face.Id); k.Set(k.State, true);
            if (!update && !Directory.Exists(Path.Combine(folder, id))) c.StartClean(id);
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                string wrong = null;
                try
                {
                    Directory.CreateDirectory(folder); if (update) c.Hold(installed, true);
                    string name = gallery.Install(k.Face, folder); if (!update && !Same(name, id)) c.StartClean(name);
                } catch (GalleryException e) { wrong = e.Message; } catch (Exception e) { Log.Write("Install: " + e); wrong = "It could not be added. " + e.Message; }
                finally { if (update) c.Hold(installed, false); }
                W.Dispatcher.BeginInvoke(new Action(delegate
                {
                    adding.Remove(k.Face.Id); statesAt = DateTime.MinValue; Refresh();
                    if (wrong != null) LoadGallery(true);       // perhaps the list was older than the files
                    Notice(wrong ?? (update ? k.Name + " is up to date." : k.Name + " is in My faces now." + (k.Needs == "" && k.Face.Kind == "script" ? " To change its options, open its \u22EF menu and choose Set up." : "")) + (k.Needs == "" || update ? "" : " " + k.Needs + ", so choose Set up there first."));
                }));
            });
        }

        void RefreshGallery(string find)
        {
            var all = offers ?? new List<GalleryCard>(); ShowChips(all.Select(k => k.Face.Category).Distinct().ToList());
            var show = all.Where(k => (category == null || k.Face.Category == category) && (find == "" || (k.Name + " " + k.About + " " + k.By).IndexOf(find, StringComparison.CurrentCultureIgnoreCase) >= 0)).ToList();
            if ((DateTime.UtcNow - statesAt).TotalSeconds > 3 || states == null) { states = gallery.StatesOf(all.Select(k => k.Face), c.Settings.Folder); statesAt = DateTime.UtcNow; }
            foreach (var k in all) { bool busy = adding.Contains(k.Face.Id); InstallState s; if (busy || !states.TryGetValue(k.Face.Id, out s)) s = k.State; if (s != k.State || busy != (k.Button == "Adding")) k.Set(s, busy); }
            if (!show.SequenceEqual(getCards)) { getCards.Clear(); foreach (var k in show) getCards.Add(k); }
            empty.Visibility = show.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
            emptyTitle.Text = loading && all.Count == 0 ? "Loading faces" : galleryProblem != null && all.Count == 0 ? "Can't open the gallery" : all.Count == 0 ? "No faces here yet" : "Nothing matches";
            emptyText.Text = loading && all.Count == 0 ? "This takes a few seconds." : all.Count == 0 && galleryProblem != null ? galleryProblem : (all.Count == 0 ? "Be the first: make a face, then choose Share with the community in its menu." : "Try another word or category.");
            var b = Get<Button>("EmptyButton"); b.Content = "Try again"; b.Visibility = galleryProblem != null && all.Count == 0 && !loading ? Visibility.Visible : Visibility.Collapsed;
        }

        string PathOf(Face f) { return Path.Combine(c.Store.Root, f.Id); }

        void Remove(FaceCard k)
        {
            if (!FaceWindows.Ask(W, "Remove " + k.Name, "Move \"" + k.Name + "\" to the Recycle Bin?" + (k.IsDefault ? " It is your default face." : ""), "Remove", "Keep it")) return;
            string p = PathOf(k.Face);
            bool on = k.IsOn, isDefault = k.IsDefault, background = c.InBackground(k.Id);
            c.LetGo(k.Id);
            if (Shell.Recycle(p)) { c.Keys.Forget(k.Id); c.Choices.Forget(k.Id); Notice("\"" + k.Name + "\" is in the Recycle Bin."); return; }
            if (isDefault) { c.Settings.DefaultFace = k.Id; c.Settings.Save(); }
            if (background) c.SetBackground(k.Id, true);
            if (on) c.ShowNow(k.Id);
            Notice("\"" + k.Name + "\" could not be removed. It may be open in another program.");
        }

        void PickFiles()
        {
            var d = new Microsoft.Win32.OpenFileDialog { Title = "Add faces", Multiselect = true, Filter = "Pictures and GIFs|*.png;*.jpg;*.jpeg;*.bmp;*.gif" };
            if (d.ShowDialog(W) == true) AddFaces(d.FileNames);
        }

        void AddFaces(string[] paths)
        {
            string root = c.Settings.Folder; int added = 0; string wrong = null;
            foreach (var p in paths)
                try
                {
                    string name = Path.GetFileName(p.TrimEnd('\\'));
                    if (Same(Path.GetDirectoryName(p.TrimEnd('\\')), root.TrimEnd('\\'))) { wrong = name + " is already in the Faces folder."; continue; }
                    if (Directory.Exists(p))
                    {
                        if (!File.Exists(Path.Combine(p, "face.json"))) { wrong = name + " isn't a face folder. To add pictures, drop the pictures themselves."; continue; }
                        if (FaceStore.IsInside(p, Path.Combine(root, "x"))) { wrong = name + " contains the Faces folder itself."; continue; }
                        string to = Free(root, name); Directory.CreateDirectory(root); c.StartClean(Path.GetFileName(to)); CopyFolder(p, to); added++;      // never another face's keys or permissions
                    }
                    else if (new[] { ".png", ".jpg", ".jpeg", ".bmp", ".gif" }.Contains(Path.GetExtension(p).ToLowerInvariant())) { Directory.CreateDirectory(root); File.Copy(p, Free(root, name)); added++; }
                    else wrong = name + " is not a picture or GIF.";
                }
                catch (IOException e) { wrong = e.Message; }
                catch (UnauthorizedAccessException e) { wrong = e.Message; }
            string say = added == 0 ? "" : added == 1 ? "Added 1 face. Choose Show now on it to put it on the Pixoo. " : "Added " + added + " faces. ";
            Notice(say + (wrong ?? ""));
            if (added > 0) search.Text = "";
        }

        static string Free(string root, string name)
        {
            string p = Path.Combine(root, name);
            for (int i = 2; File.Exists(p) || Directory.Exists(p); i++) p = Path.Combine(root, Path.GetFileNameWithoutExtension(name) + " " + i + Path.GetExtension(name));
            return p;
        }

        static void CopyFolder(string from, string to)
        {
            Directory.CreateDirectory(to);
            foreach (var f in Directory.GetFiles(from)) File.Copy(f, Path.Combine(to, Path.GetFileName(f)));
            foreach (var d in Directory.GetDirectories(from)) if ((File.GetAttributes(d) & FileAttributes.ReparsePoint) == 0) CopyFolder(d, Path.Combine(to, Path.GetFileName(d)));
        }

        void OpenFolder(string p) { if (Directory.Exists(p)) OpenPath(p); else Notice("The Faces folder is missing: " + p); }
        void OpenPath(string p) { try { Process.Start(p); } catch (Exception e) { Notice("Could not open " + p + ". " + e.Message); } }

        void ShowSettings(bool on)
        {
            if (on)
            {
                refreshing = true;
                bool auto = c.Settings.PixooAddress == ""; autoAddress.IsChecked = auto; typedAddress.IsChecked = !auto; addressBox.IsEnabled = !auto;
                addressBox.Text = auto ? c.Settings.LastFound : c.Settings.PixooAddress; addressError.Visibility = Visibility.Collapsed;
                settingsUseOwn = c.Settings.FacesFolder == ""; folderBox.Text = c.Settings.Folder; startup.IsChecked = Shell.StartsWithWindows;
                night.IsChecked = nightTimes.IsEnabled = c.Settings.NightOff; nightFrom.Text = Time(c.Settings.NightFrom); nightTo.Text = Time(c.Settings.NightTo); Get<TextBlock>("NightError").Visibility = Visibility.Collapsed;
                Get<CheckBox>("AutoUpdates").IsChecked = c.Settings.CheckForUpdates; ShowVersion("");
                ShowColorNote(); refreshing = false;
            }
            tutorial.Visibility = Visibility.Collapsed; settingsPage.Visibility = on ? Visibility.Visible : Visibility.Collapsed; right.Visibility = on ? Visibility.Collapsed : Visibility.Visible;
            if (on) (autoAddress.IsChecked == true ? autoAddress : typedAddress).Focus(); else Get<Button>("OpenSettings").Focus();
        }

        void ShowColorNote()
        {
            var n = c.Settings.Color;
            Get<TextBlock>("ColorNote").Text = n.IsOff ? "Off" : "On: red " + n.Red + "%, green " + n.Green + "%, blue " + n.Blue + "%" + (n.Dark == 0 ? "" : ", dark parts " + (n.Dark > 0 ? "+" : "") + n.Dark);
        }

        static string Time(int minutes) { return DateTime.Today.AddMinutes(minutes).ToShortTimeString(); }
        static int Minutes(string text)
        {
            DateTime t; int h; text = text.Trim();
            if (int.TryParse(text, out h)) return h >= 0 && h < 24 ? h * 60 : -1;        // "23" alone
            return DateTime.TryParse(text, System.Globalization.CultureInfo.CurrentCulture, System.Globalization.DateTimeStyles.NoCurrentDateDefault, out t) && t.Date == DateTime.MinValue ? t.Hour * 60 + t.Minute : -1;
        }

        void SaveSettings()
        {
            string addr = autoAddress.IsChecked == true ? "" : PixooLink.Clean(addressBox.Text);
            if (autoAddress.IsChecked != true && !PixooLink.LooksLikeAddress(addr))
            { addressError.Text = "That doesn't look like an address. It should be four numbers with dots, like 192.168.1.50."; addressError.Visibility = Visibility.Visible; addressBox.Focus(); return; }
            int from = Minutes(nightFrom.Text), to = Minutes(nightTo.Text); bool wantNight = night.IsChecked == true;
            if (wantNight && (from < 0 || to < 0 || from == to)) { Get<TextBlock>("NightError").Visibility = Visibility.Visible; nightFrom.Focus(); return; }
            if (!wantNight && (from < 0 || to < 0)) { from = c.Settings.NightFrom; to = c.Settings.NightTo; }
            string own = Path.Combine(Program.AppFolder, "Faces");
            string folder = settingsUseOwn || Same(folderBox.Text.TrimEnd('\\'), own) ? "" : folderBox.Text;      // so the app folder can be moved
            if (addr != c.Settings.PixooAddress) c.SetAddress(addr);
            if (folder != c.Settings.FacesFolder) c.SetFolder(folder);
            if ((startup.IsChecked == true) != Shell.StartsWithWindows) Shell.StartsWithWindows = startup.IsChecked == true;
            if (wantNight != c.Settings.NightOff || from != c.Settings.NightFrom || to != c.Settings.NightTo) c.SetNight(wantNight, from, to);
            c.Settings.CheckForUpdates = Get<CheckBox>("AutoUpdates").IsChecked == true;
            bool saved = c.Settings.Save();
            ShowSettings(false); Notice(saved ? "Settings saved." : "Settings could not be saved. Windows did not allow writing to the app's Data folder.");
        }

        public void Open()
        {
            W.Show(); if (W.WindowState == WindowState.Minimized) W.WindowState = WindowState.Normal;
            W.Activate(); Shell.Focus(W);
        }
    }
}
