using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace PixooFaces
{
    /// <summary>
    /// For the owners of the gallery: look at what was sent, approve or decline it, remove faces and ban people.
    /// Nothing that was sent is ever run or written to the Faces folder here. The server refuses all of this for others.
    /// </summary>
    sealed class ReviewWindow
    {
        static readonly string[] Lists = { "Waiting", "Reported", "In the gallery", "Banned" };
        readonly Window owner, w; readonly Community com; readonly Action changed;
        readonly ListBox list; readonly StackPanel page; readonly WrapPanel foot; readonly TextBlock note;
        readonly Dictionary<string, RadioButton> tabs = new Dictionary<string, RadioButton>(); readonly Player player = new Player(); readonly DispatcherTimer frames;
        WriteableBitmap picture; string which = "Waiting"; int turn;
        readonly System.Diagnostics.Stopwatch clock = System.Diagnostics.Stopwatch.StartNew();

        public static void Open(Window owner, Community com, Action changed) { new ReviewWindow(owner, com, changed).w.ShowDialog(); }

        ReviewWindow(Window owner, Community com, Action changed)
        {
            this.owner = owner; this.com = com; this.changed = changed;
            w = new Window { Title = "Review faces", Owner = owner, Width = 1000, Height = 720, MinWidth = 760, MinHeight = 480, WindowStartupLocation = WindowStartupLocation.CenterOwner, ShowInTaskbar = false, FontFamily = owner.FontFamily, FontSize = 14, UseLayoutRounding = true };
            w.Resources = owner.Resources; w.Background = B("Ground"); w.Foreground = B("Ink"); w.SourceInitialized += delegate { Shell.DarkTitleBar(w); };
            var all = new DockPanel { Margin = new Thickness(20, 16, 20, 16) }; w.Content = all;
            var top = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) }; DockPanel.SetDock(top, Dock.Top); all.Children.Add(top);
            foreach (var x in Lists) { string n = x; var b = new RadioButton { Content = n, GroupName = "review", Style = (Style)owner.FindResource("Chip"), IsChecked = n == which }; tabs[n] = b; top.Children.Add(b); b.Checked += delegate { which = n; Load(); }; }
            list = new ListBox { Width = 280, Margin = new Thickness(0, 0, 18, 0) }; AutomationProperties.SetName(list, "Faces"); DockPanel.SetDock(list, Dock.Left); all.Children.Add(list);
            foot = new WrapPanel { Margin = new Thickness(0, 14, 0, 0) }; DockPanel.SetDock(foot, Dock.Bottom);
            note = new TextBlock { Foreground = B("Bad"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 10, 0, 0), Visibility = Visibility.Collapsed }; AutomationProperties.SetLiveSetting(note, AutomationLiveSetting.Assertive); DockPanel.SetDock(note, Dock.Bottom);
            var right = new DockPanel(); all.Children.Add(right); right.Children.Add(foot); right.Children.Add(note);
            page = new StackPanel { Margin = new Thickness(0, 0, 12, 0) }; right.Children.Add(new ScrollViewer { Content = page, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false });
            list.SelectionChanged += delegate { var i = list.SelectedItem as ListBoxItem; if (i == null) return; var f = i.Tag as SentFace; if (f != null) Show(f); else ShowBan((Ban)i.Tag); };
            frames = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(30) }; frames.Tick += delegate { var f = player.Next(clock.ElapsedMilliseconds, !SystemParameters.ClientAreaAnimation); if (f != null && picture != null) FaceCard.Blow(f, picture); };
            w.Loaded += delegate { frames.Start(); Load(); }; w.Closed += delegate { frames.Stop(); changed(); };
        }

        Brush B(string key) { return (Brush)owner.FindResource(key); }
        void Note(string s) { note.Text = s; note.Visibility = s == "" ? Visibility.Collapsed : Visibility.Visible; }
        void Clear() { page.Children.Clear(); foot.Children.Clear(); Note(""); player.Set(null); picture = null; }
        TextBlock Text(string s, string color, double top) { var t = new TextBlock { Text = s, TextWrapping = TextWrapping.Wrap, LineHeight = 20, Foreground = B(color), Margin = new Thickness(0, top, 0, 0) }; page.Children.Add(t); return t; }
        void Button(string text, string style, Action click) { var b = new Button { Content = text, Margin = new Thickness(0, 0, 8, 6) }; if (style != null) b.Style = (Style)owner.FindResource(style); b.Click += delegate { click(); }; foot.Children.Add(b); }

        void Load()
        {
            int me = ++turn; string n = which; list.Items.Clear(); Clear(); Text("Loading", "Muted", 0);
            Action<string> bad = delegate(string s) { if (me == turn) { Clear(); Note(s); } };
            if (n == "Banned") AccountWindows.Work(w, com.Bans, delegate(List<Ban> l) { if (me == turn) Fill(l.Select(b => Item(b.Nickname == "" ? "No nickname" : b.Nickname, b.Reason, b)), "Nobody is banned."); }, bad);
            else AccountWindows.Work(w, delegate { return com.ForOwner(n == "Waiting" ? "waiting" : n == "Reported" ? "reported" : "approved"); }, delegate(List<SentFace> l)
            {
                if (me == turn) Fill(l.Select(f => Item(f.Name, (f.Kind == "script" ? "Live" : f.Kind == "animation" ? "Animated" : "Picture") + (f.Sender == "" ? "" : ", from " + f.Sender) + (f.Reports.Count > 0 ? ", " + f.Reports.Count + (f.Reports.Count == 1 ? " report" : " reports") : ""), f)), n == "Waiting" ? "Nothing is waiting. Well done." : n == "Reported" ? "No reports." : "Nobody shared a face yet.");
            }, bad);
        }

        ListBoxItem Item(string name, string more, object it)
        {
            name = GalleryRules.Plain(name); var p = new StackPanel(); p.Children.Add(new TextBlock { Text = name, FontWeight = FontWeights.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis });
            p.Children.Add(new TextBlock { Text = GalleryRules.Plain(more), FontSize = 12.5, Opacity = 0.75, TextTrimming = TextTrimming.CharacterEllipsis });
            var i = new ListBoxItem { Content = p, Tag = it }; AutomationProperties.SetName(i, name); return i;
        }

        void Fill(IEnumerable<ListBoxItem> items, string none)
        {
            Clear(); foreach (var i in items) list.Items.Add(i);
            if (list.Items.Count == 0) Text(none, "Muted", 0); else list.SelectedIndex = 0;
        }

        void ShowBan(Ban b)
        {
            Clear(); Text(b.Nickname == "" ? "No nickname" : GalleryRules.Plain(b.Nickname), "Ink", 0).FontSize = 22; Text(b.Reason == "" ? "No reason was noted." : GalleryRules.Plain(b.Reason), "Muted", 6);
            Button("Lift the ban", null, delegate { Do(delegate { com.Unban(b.UserId); }); });
        }

        /// <summary>Does something on the server, then shows the list again.</summary>
        void Do(Action job)
        {
            foot.IsEnabled = list.IsEnabled = false; Note("");
            AccountWindows.Work(w, delegate { job(); return true; }, delegate { foot.IsEnabled = list.IsEnabled = true; Load(); }, delegate(string s) { foot.IsEnabled = list.IsEnabled = true; Note(s); });
        }

        sealed class Look { public byte[] Zip; public Dictionary<string, byte[]> Files; public string Problem; public FaceImage Picture; public List<KeyValuePair<string, FaceImage>> Others = new List<KeyValuePair<string, FaceImage>>(); public List<KeyValuePair<string, string>> Points = new List<KeyValuePair<string, string>>(); }

        void Show(SentFace f)
        {
            int me = ++turn; Clear(); Text(GalleryRules.Plain(f.Name), "Ink", 0).FontSize = 22;
            Text(f.Category + ", by " + (f.Author == "" ? "nobody named" : GalleryRules.Plain(f.Author)) + ". Sent " + f.Sent.ToString("d") + (f.Sender == "" ? "" : " by " + GalleryRules.Plain(f.Sender)) + ".", "Muted", 2);
            Text(new string(f.Description.Select(c => char.IsControl(c) ? ' ' : c).ToArray()), "Ink", 8);
            foreach (var r in f.Reports) Text("Reported: " + r, "Bad", 8);
            var busy = Text("Getting the file", "Muted", 14);
            string who = f.Sender != "" ? f.Sender : "this person";
            Action no = delegate { string why = AccountWindows.AskText(w, f.Status == "approved" ? "Remove " + f.Name : "Decline " + f.Name, f.Status == "approved" ? "It leaves the gallery. People who already added it keep it." : "It won't be added.", "A message for the sender (optional)", f.Status == "approved" ? "Remove" : "Decline", 300, false); if (why != null) Do(delegate { com.Decline(f, why); }); };
            Action ban = delegate { string why = AccountWindows.AskText(w, "Ban " + who, "They can't share or report anymore, and everything they shared is taken away. You can lift a ban later.", "Why? (only you see this)", "Ban", 300, false); if (why != null) Do(delegate { com.BanSender(f.UserId, why); }); };
            Action buttons = delegate { Button(f.Status == "approved" ? "Remove from gallery" : "Decline", null, no); if (f.Reports.Count > 0) Button("Keep it, clear the reports", null, delegate { Do(delegate { com.ClearReports(f); }); }); Button("Ban sender", "Quiet", ban); };

            AccountWindows.Work(w, delegate
            {
                var l = new Look { Zip = com.Zip(f) }; l.Files = GalleryRules.ReadZip(new MemoryStream(l.Zip)); l.Problem = Community.Problem(f, l.Files);
                if (GalleryRules.Problems(l.Files).Count > 0) return l;         // too broken to show
                string shown = GalleryRules.Describe("face", l.Files).PreviewPath; l.Picture = FaceImage.Decode(l.Files[shown]);
                foreach (var x in l.Files.Where(x => GalleryRules.IsPicture(x.Key) && x.Key != shown)) l.Others.Add(new KeyValuePair<string, FaceImage>(x.Key, FaceImage.Decode(x.Value)));
                l.Points = GalleryRules.Review(l.Files); return l;
            }, delegate(Look l)
            {
                if (me != turn) return;
                page.Children.Remove(busy);
                if (l.Picture != null)
                {
                    var row = new WrapPanel { Margin = new Thickness(0, 14, 0, 0) }; page.Children.Add(row);
                    picture = new WriteableBitmap(256, 256, 96, 96, PixelFormats.Bgr32, null); player.Set(l.Picture); row.Children.Add(Tile(picture, 220, "The face"));
                    foreach (var x in l.Others) { var b = new WriteableBitmap(256, 256, 96, 96, PixelFormats.Bgr32, null); FaceCard.Blow(x.Value.Frames[0], b); row.Children.Add(Tile(b, 104, x.Key)); }
                }
                if (l.Problem != null) Text(l.Problem, "Bad", 14);
                if (f.Kind == "script") Script(l);
                if (f.Status == "waiting" && l.Problem == null) Button("Approve", "Primary", delegate
                {
                    if (f.Kind == "script" && !FaceWindows.Ask(w, "Approve " + f.Name, "This face runs a script on other people's PCs. Approve it only if you know what every part of it does. If you are not sure, decline it.", "Approve", "Go back")) return;
                    Do(delegate { com.Approve(f, l.Zip); });
                });
                buttons();
            }, delegate(string s) { if (me != turn) return; page.Children.Remove(busy); Note(s); buttons(); });
        }

        static UIElement Tile(ImageSource s, double size, string tip) { return new Border { Background = Brushes.Black, CornerRadius = new CornerRadius(7), Padding = new Thickness(4), Margin = new Thickness(0, 0, 10, 10), VerticalAlignment = VerticalAlignment.Top, ToolTip = tip, Child = new Image { Source = s, Width = size, Height = size } }; }

        void Script(Look l)
        {
            Text("This face runs a script. Read all of it.", "Lit", 10).FontWeight = FontWeights.SemiBold;
            if (l.Points.Count == 0) Text("The app found nothing that stands out. That does not prove it is safe.", "Muted", 4);
            else
            {
                Text("These parts deserve a close look. Normal scripts have some of them too.", "Muted", 4);
                foreach (var g in l.Points.GroupBy(p => p.Key))
                {
                    Text(g.Key + " (" + g.Count() + ")", "Ink", 10).FontWeight = FontWeights.SemiBold;
                    var t = Text(string.Join("\n", g.Take(12).Select(p => p.Value)) + (g.Count() > 12 ? "\nand " + (g.Count() - 12) + " more" : ""), "Muted", 2); t.FontFamily = new FontFamily("Consolas"); t.FontSize = 12.5; t.LineHeight = 18;
                }
            }
            var names = l.Files.Keys.Where(k => !GalleryRules.IsPicture(k)).OrderBy(k => GalleryRules.IsScript(k) ? 0 : 1).ThenBy(k => k).ToList();
            var row = new DockPanel { Margin = new Thickness(0, 16, 0, 6) }; page.Children.Add(row);
            var copy = new Button { Content = "Copy the code", Margin = new Thickness(8, 0, 0, 0), ToolTip = "Copies all scripts, so you can show them to someone who knows scripts" }; DockPanel.SetDock(copy, Dock.Right); row.Children.Add(copy);
            var pick = new ComboBox { ItemsSource = names }; AutomationProperties.SetName(pick, "File"); row.Children.Add(pick);
            var code = new TextBox { IsReadOnly = true, Height = 320, FontFamily = new FontFamily("Consolas"), FontSize = 12.5, VerticalContentAlignment = VerticalAlignment.Top, AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, VerticalScrollBarVisibility = ScrollBarVisibility.Auto }; AutomationProperties.SetName(code, "Code"); page.Children.Add(code);
            pick.SelectionChanged += delegate { code.Text = GalleryRules.TextOf(l.Files[(string)pick.SelectedItem]); code.ScrollToHome(); }; pick.SelectedIndex = 0;
            copy.Click += delegate { try { Clipboard.SetText(string.Join("\n\n", names.Where(GalleryRules.IsScript).Select(n => "=== " + n + " ===\n" + GalleryRules.TextOf(l.Files[n])))); copy.Content = "Copied"; } catch (System.Runtime.InteropServices.COMException) { copy.Content = "Try again"; } };
        }
    }
}
