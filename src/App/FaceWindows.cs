using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace PixooFaces
{
    /// <summary>The small windows that belong to one face: setting it up and sharing it.</summary>
    static class FaceWindows
    {
        static Window New(Window owner, string title, double width, out StackPanel all, out DockPanel foot)
        {
            var d = new Window { Title = title, Owner = owner, Width = width, SizeToContent = SizeToContent.Height, MaxHeight = Math.Max(480, SystemParameters.WorkArea.Height - 60), ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, ShowInTaskbar = false, FontFamily = owner.FontFamily, FontSize = 14, UseLayoutRounding = true };
            d.Resources = owner.Resources; d.Background = (Brush)owner.FindResource("Ground"); d.Foreground = (Brush)owner.FindResource("Ink"); d.SourceInitialized += delegate { Shell.DarkTitleBar(d); };
            var page = new DockPanel(); d.Content = page;
            foot = new DockPanel { Margin = new Thickness(24, 14, 24, 20), LastChildFill = false }; DockPanel.SetDock(foot, Dock.Bottom); page.Children.Add(foot);
            all = new StackPanel { Margin = new Thickness(24, 18, 24, 4) }; page.Children.Add(new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = all, Focusable = false });
            return d;
        }

        static Style S(Window w, string key) { return (Style)w.FindResource(key); }
        static void Head(StackPanel p, string text) { p.Children.Add(new TextBlock { Text = text, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 14, 0, 6) }); }
        static void Small(Window w, StackPanel p, string text) { if (text != "") p.Children.Add(new TextBlock { Text = text, Foreground = (Brush)w.FindResource("Muted"), FontSize = 13, LineHeight = 18, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 5, 0, 0) }); }
        static Button Foot(DockPanel p, object content, Style style, Dock side) { var b = new Button { Content = content, Margin = new Thickness(0, 0, 6, 0) }; if (style != null) b.Style = style; DockPanel.SetDock(b, side); p.Children.Add(b); return b; }

        /// <summary>A question in the app's own style. With no = null it only tells something.</summary>
        public static bool Ask(Window owner, string title, string text, string yes, string no)
        {
            StackPanel all; DockPanel foot; var d = New(owner, title, 430, out all, out foot); bool ok = false;
            all.Children.Add(new TextBlock { Text = text, TextWrapping = TextWrapping.Wrap, LineHeight = 21 });
            var y = Foot(foot, yes, S(owner, "Primary"), Dock.Left); y.IsDefault = true; y.MinWidth = 90; y.Click += delegate { ok = true; d.Close(); };
            if (no != null) Foot(foot, no, S(owner, "Quiet"), Dock.Left).IsCancel = true; else y.IsCancel = true;
            d.Loaded += delegate { y.Focus(); };
            d.ShowDialog(); return ok;
        }

        /// <summary>A search box over a list, for long lists such as teams.</summary>
        static Func<string> Picker(Window w, StackPanel p, FaceSetting s, string now)
        {
            var find = new TextBox { Tag = "Search " + s.Options.Count + " choices" }; AutomationProperties.SetName(find, "Search " + s.Label); p.Children.Add(find);
            var list = new ListBox { Height = 168, Margin = new Thickness(0, 6, 0, 0) }; AutomationProperties.SetName(list, s.Label); p.Children.Add(list);
            string picked = now; bool filling = false;
            Action fill = delegate
            {
                filling = true; string t = find.Text.Trim(); list.Items.Clear();
                foreach (var o in s.Options) if (t == "" || CultureInfo.CurrentCulture.CompareInfo.IndexOf(o.Label, t, CompareOptions.IgnoreCase | CompareOptions.IgnoreNonSpace) >= 0) list.Items.Add(o);
                list.SelectedItem = list.Items.Cast<FaceOption>().FirstOrDefault(o => o.Value == picked);
                if (list.SelectedItem != null) list.ScrollIntoView(list.SelectedItem);
                filling = false;
            };
            find.TextChanged += delegate { fill(); };
            find.PreviewKeyDown += delegate(object o, KeyEventArgs e) { if (e.Key == Key.Down && list.Items.Count > 0) { if (list.SelectedIndex < 0) list.SelectedIndex = 0; list.UpdateLayout(); var i = list.ItemContainerGenerator.ContainerFromItem(list.SelectedItem) as UIElement; if (i != null) i.Focus(); e.Handled = true; } };
            list.SelectionChanged += delegate { if (!filling && list.SelectedItem != null) picked = ((FaceOption)list.SelectedItem).Value; };
            fill();
            return delegate { return picked; };
        }

        public static void SetUp(Window owner, Controller c, Face f, Action<string> openGuide, Action<string> notice, Action after)
        {
            StackPanel all; DockPanel foot; var d = New(owner, "Set up " + f.Name, 480, out all, out foot);
            var now = c.Choices.For(f.Id, f.Settings); var read = new Dictionary<string, Func<string>>(); var saved = c.Keys.For(f.Id, f.Keys); var boxes = new Dictionary<string, PasswordBox>();
            if (f.Description != "") all.Children.Add(new TextBlock { Text = f.Description, TextWrapping = TextWrapping.Wrap, Foreground = (Brush)owner.FindResource("Muted"), LineHeight = 20 });
            Control first = null;
            foreach (var x in f.Settings)
            {
                var s = x;
                if (s.Type == "switch")
                {
                    var b = new CheckBox { Style = S(owner, "Switch"), Content = s.Label, IsChecked = now[s.Name] == "1", Margin = new Thickness(0, 16, 0, 0) }; AutomationProperties.SetName(b, s.Label);
                    all.Children.Add(b); read[s.Name] = delegate { return b.IsChecked == true ? "1" : "0"; }; first = first ?? b;
                }
                else
                {
                    Head(all, s.Label + (s.Required ? "" : ""));
                    if (s.Type == "choice" && s.Options.Count > 12) read[s.Name] = Picker(owner, all, s, now[s.Name]);
                    else if (s.Type == "choice")
                    {
                        var b = new ComboBox { ItemsSource = s.Options, SelectedItem = s.Options.FirstOrDefault(o => o.Value == now[s.Name]) }; AutomationProperties.SetName(b, s.Label);
                        all.Children.Add(b); read[s.Name] = delegate { return b.SelectedItem == null ? "" : ((FaceOption)b.SelectedItem).Value; }; first = first ?? b;
                    }
                    else
                    {
                        var b = new TextBox { Text = now[s.Name], MaxLength = 300 }; AutomationProperties.SetName(b, s.Label);
                        all.Children.Add(b); read[s.Name] = delegate { return b.Text; }; first = first ?? b;
                    }
                }
                Small(owner, all, s.Help);
            }
            foreach (var name in f.Keys)
            {
                string label = f.KeyLabels.ContainsKey(name) ? f.KeyLabels[name] : name;
                Head(all, label + (saved.ContainsKey(name) ? "  (saved, type to replace)" : ""));
                var b = new PasswordBox(); AutomationProperties.SetName(b, label); boxes[name] = b; all.Children.Add(b); first = first ?? b;
                Small(owner, all, f.KeyHelp.ContainsKey(name) ? f.KeyHelp[name] : "");
            }
            if (f.Keys.Count > 0) Small(owner, all, "Windows encrypts this for your account on this PC. Only this face's script gets it.");
            var wrong = new TextBlock { Foreground = (Brush)owner.FindResource("Bad"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 12, 0, 0), Visibility = Visibility.Collapsed }; AutomationProperties.SetLiveSetting(wrong, AutomationLiveSetting.Assertive); all.Children.Add(wrong);

            var save = Foot(foot, "Save", S(owner, "Primary"), Dock.Left); save.IsDefault = true; save.MinWidth = 90;
            Foot(foot, "Cancel", S(owner, "Quiet"), Dock.Left).IsCancel = true;
            if (f.Guide != null) { var g = Foot(foot, "Open the guide", null, Dock.Right); g.Margin = new Thickness(0); g.Click += delegate { openGuide(f.Guide); }; }
            if (saved.Count > 0) { var x = Foot(foot, "Delete saved keys", S(owner, "Quiet"), Dock.Right); x.Foreground = (Brush)owner.FindResource("Bad"); x.Click += delegate { d.Close(); c.SetKeys(f.Id, f.Keys.ToDictionary(n => n, n => "")); notice("The keys for " + f.Name + " are deleted."); }; }
            save.Click += delegate
            {
                var chosen = read.ToDictionary(r => r.Key, r => r.Value().Trim()); string say = null; double n;
                foreach (var s in f.Settings)
                {
                    if (s.Type == "number" && chosen[s.Name] != "" && !double.TryParse(chosen[s.Name], NumberStyles.Float, CultureInfo.InvariantCulture, out n)) say = "\"" + s.Label + "\" should be a number.";
                    if (s.Required && chosen[s.Name] == "") say = "Please fill in \"" + s.Label + "\".";
                }
                var typed = boxes.Where(b => b.Value.Password.Trim() != "").ToDictionary(b => b.Key, b => b.Value.Password.Trim());
                if (say == null) foreach (var k in f.Keys) if (!typed.ContainsKey(k) && !saved.ContainsKey(k)) say = "Please fill in \"" + (f.KeyLabels.ContainsKey(k) ? f.KeyLabels[k] : k) + "\"." + (f.Guide != null ? " The guide shows where to get it." : "");
                if (say != null) { wrong.Text = say; wrong.Visibility = Visibility.Visible; return; }
                d.Close(); c.SetUp(f.Id, typed, chosen); notice(f.Name + " is set up."); if (after != null) after();
            };
            d.Loaded += delegate { if (first != null) first.Focus(); };
            d.ShowDialog();
        }

        public static void Share(Window owner, Face f, string outFolder, Action<string> open, Action<string> show, Action<string> notice)
        {
            string no = ShareFace.Check(f);
            if (no != null) { Ask(owner, "Can't share this yet", no, "OK", null); return; }
            StackPanel all; DockPanel foot; var d = New(owner, "Share " + f.Name, 480, out all, out foot);
            all.Children.Add(new TextBlock { Text = "Share this face with everyone who uses Pixoo Faces. A person looks at it before it appears under Get faces.", TextWrapping = TextWrapping.Wrap, Foreground = (Brush)owner.FindResource("Muted"), LineHeight = 20 });
            Func<string, string, int, TextBox> box = delegate(string label, string text, int most) { Head(all, label); var b = new TextBox { Text = text, MaxLength = most }; AutomationProperties.SetName(b, label); all.Children.Add(b); return b; };
            var name = box("Name", f.Name, 40); var about = box("What does it show?", f.Description, 160);
            Head(all, "Category"); var cat = new ComboBox { ItemsSource = Categories.All, SelectedItem = f.Category }; AutomationProperties.SetName(cat, "Category"); all.Children.Add(cat);
            var by = box("Your name or nickname", f.Author, 40); Small(owner, all, "Shown to everyone. Leave it empty to stay anonymous in the app.");
            Small(owner, all, "You need a free GitHub account. The app makes a zip file and opens the page; you drag the file in and send it. Your keys and settings are never included. Only share pictures you made or may share.");
            var wrong = new TextBlock { Foreground = (Brush)owner.FindResource("Bad"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 12, 0, 0), Visibility = Visibility.Collapsed }; all.Children.Add(wrong);
            var go = Foot(foot, "Make the file and open the page", S(owner, "Primary"), Dock.Left); go.IsDefault = true; Foot(foot, "Cancel", S(owner, "Quiet"), Dock.Left).IsCancel = true;
            go.Click += delegate
            {
                if (name.Text.Trim() == "" || about.Text.Trim() == "") { wrong.Text = "Please give it a name and say what it shows."; wrong.Visibility = Visibility.Visible; return; }
                try
                {
                    string zip = ShareFace.MakeZip(f, name.Text.Trim(), about.Text.Trim(), (string)cat.SelectedItem, by.Text.Trim(), outFolder);
                    d.Close(); show(zip); open(ShareFace.IssueUrl(name.Text.Trim(), (string)cat.SelectedItem)); notice("Drag the selected zip file into the page that just opened, then send it.");
                }
                catch (Exception e) { Log.Write("Share: " + e); wrong.Text = "That didn't work. " + e.Message; wrong.Visibility = Visibility.Visible; }
            };
            d.Loaded += delegate { name.Focus(); };
            d.ShowDialog();
        }
    }
}
