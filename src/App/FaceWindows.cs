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
    /// <summary>The small windows that belong to one face: setting it up, and questions.</summary>
    static class FaceWindows
    {
        internal static Window New(Window owner, string title, double width, out StackPanel all, out DockPanel foot)
        {
            var d = new Window { Title = title, Owner = owner, Width = width, SizeToContent = SizeToContent.Height, MaxHeight = Math.Max(480, SystemParameters.WorkArea.Height - 60), ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, ShowInTaskbar = false, FontFamily = owner.FontFamily, FontSize = 14, UseLayoutRounding = true };
            d.Resources = owner.Resources; d.Background = (Brush)owner.FindResource("Ground"); d.Foreground = (Brush)owner.FindResource("Ink"); d.SourceInitialized += delegate { Shell.DarkTitleBar(d); };
            var page = new DockPanel(); d.Content = page;
            foot = new DockPanel { Margin = new Thickness(24, 14, 24, 20), LastChildFill = false }; DockPanel.SetDock(foot, Dock.Bottom); page.Children.Add(foot);
            all = new StackPanel { Margin = new Thickness(24, 18, 24, 4) }; page.Children.Add(new ScrollViewer { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Content = all, Focusable = false });
            return d;
        }

        internal static Style S(Window w, string key) { return (Style)w.FindResource(key); }
        internal static void Head(StackPanel p, string text) { p.Children.Add(new TextBlock { Text = text, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 14, 0, 6) }); }
        internal static void Small(Window w, StackPanel p, string text) { if (text != "") p.Children.Add(new TextBlock { Text = text, Foreground = (Brush)w.FindResource("Muted"), FontSize = 13, LineHeight = 18, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 5, 0, 0) }); }
        internal static Button Foot(DockPanel p, object content, Style style, Dock side) { var b = new Button { Content = content, Margin = new Thickness(0, 0, 6, 0) }; if (style != null) b.Style = style; DockPanel.SetDock(b, side); p.Children.Add(b); return b; }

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

        /// <summary>Choices shown as pictures, such as the styles of a face.</summary>
        static Func<string> Gallery(Window w, StackPanel p, FaceSetting s, string now, ref Control first)
        {
            var room = new WrapPanel { Margin = new Thickness(-4, 0, -4, 0) }; AutomationProperties.SetName(room, s.Label); KeyboardNavigation.SetDirectionalNavigation(room, KeyboardNavigationMode.Contained); p.Children.Add(room);
            string picked = now;
            foreach (var x in s.Options)
            {
                var o = x; var all = new StackPanel(); ImageSource shown = null;
                if (o.Picture != null)
                    try { var to = new System.Windows.Media.Imaging.WriteableBitmap(256, 256, 96, 96, PixelFormats.Bgr32, null); FaceCard.Blow(FaceImage.Decode(FaceImage.ReadShared(o.Picture)).Frames[0], to); shown = to; }
                    catch (System.IO.InvalidDataException e) { Log.Write("Style picture: " + e.Message); } catch (System.IO.IOException e) { Log.Write("Style picture: " + e.Message); } catch (UnauthorizedAccessException e) { Log.Write("Style picture: " + e.Message); }
                var i = new Image { Source = shown, Width = 92, Height = 92 }; RenderOptions.SetBitmapScalingMode(i, BitmapScalingMode.HighQuality);
                all.Children.Add(new Border { Background = Brushes.Black, CornerRadius = new CornerRadius(5), Padding = new Thickness(2), Child = i });
                all.Children.Add(new TextBlock { Text = o.Label, FontSize = 12.5, Width = 96, MaxHeight = 34, TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap, TextTrimming = TextTrimming.CharacterEllipsis, Margin = new Thickness(0, 4, 0, 6) });
                var b = new RadioButton { Style = S(w, "Tile"), Content = all, GroupName = "tiles-" + s.Name, IsChecked = o.Value == now, Margin = new Thickness(0, 0, 0, 4) }; AutomationProperties.SetName(b, o.Label);
                b.Checked += delegate { picked = o.Value; }; room.Children.Add(b); if (o.Value == now) first = first ?? b;
            }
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
                    if (s.Type == "choice" && s.Options.Count <= 24 && s.Options.Any(o => o.Picture != null)) read[s.Name] = Gallery(owner, all, s, now[s.Name], ref first);
                    else if (s.Type == "choice" && s.Options.Count > 12) read[s.Name] = Picker(owner, all, s, now[s.Name]);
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
                d.Close(); bool stays = c.SetUp(f.Id, typed, chosen); notice(f.Name + (stays ? " is set up." : " is set up, but only until the app quits. Another program is blocking the app's Data folder. Try again in a moment.")); if (after != null) after();
            };
            d.Loaded += delegate { if (first != null) first.Focus(); };
            d.ShowDialog();
        }
    }
}
