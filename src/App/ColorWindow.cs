using System;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace PixooFaces
{
    /// <summary>Color calibration: three rounds of "which one is white?" on the Pixoo, each finer than the last, then sliders and a check picture.</summary>
    static class ColorWindow
    {
        static ScreenColor[] Nine(int round, double warm, double tint)
        {
            double w = round == 2 ? .7 : .3, t = round == 2 ? 5 : 2;
            return Enumerable.Range(0, 9).Select(n => round == 1 ? ScreenColor.From(n - 1, 0) : ScreenColor.From(warm + (n % 3 - 1) * w, tint + (1 - n / 3) * t)).ToArray();
        }

        /// <summary>Returns the correction to use, or null when nothing should change.</summary>
        public static ScreenColor Show(Window owner, Controller c)
        {
            StackPanel all; DockPanel foot; var d = FaceWindows.New(owner, "Color calibration", 480, out all, out foot);
            var muted = (Brush)owner.FindResource("Muted"); ScreenColor now = c.Link.Color, result = null; var was = c.Link.Color; int round = 0; double warm = 0, tint = 0; string view = "check"; var face = c.Image; if (face != null && face.AsIs) face = null;
            var step = new TextBlock { Foreground = muted, FontSize = 13 }; var head = new TextBlock { FontSize = 20, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 2, 0, 0) }; AutomationProperties.SetLiveSetting(head, AutomationLiveSetting.Polite);
            var say = new TextBlock { TextWrapping = TextWrapping.Wrap, LineHeight = 21, Margin = new Thickness(0, 8, 0, 0) }; all.Children.Add(step); all.Children.Add(head); all.Children.Add(say);
            var lost = new TextBlock { Text = "The Pixoo isn't connected right now. The test shows as soon as it is back.", Foreground = (Brush)owner.FindResource("Bad"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 10, 0, 0) }; all.Children.Add(lost);

            // rounds: nine buttons, placed like the boxes on the Pixoo
            var grid = new System.Windows.Controls.Primitives.UniformGrid { Columns = 3, Width = 246, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(-4, 14, 0, 0) }; all.Children.Add(grid);

            // the end: views, sliders
            var end = new StackPanel(); all.Children.Add(end); var views = new WrapPanel { Margin = new Thickness(0, 14, 0, 2) }; end.Children.Add(views);
            var send = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(350) };
            Action put = delegate { send.Stop(); c.TryOut(round < 4 ? ScreenColor.Boxes(Nine(round, warm, tint)) : view == "off" ? ScreenColor.Off.On(ScreenColor.CheckPicture()) : now.On(view == "face" && face != null ? face : ScreenColor.CheckPicture())); };
            send.Tick += delegate { put(); };
            foreach (var x in new[] { new[] { "check", "Test colors" }, new[] { "off", "Without correction" }, new[] { "face", "My face" } })
            {
                if (x[0] == "face" && face == null) continue; string v = x[0];
                var b = new RadioButton { Content = x[1], GroupName = "view", Style = FaceWindows.S(owner, "Chip"), IsChecked = v == view, Margin = new Thickness(0, 0, 8, 6) }; b.Checked += delegate { view = v; put(); }; views.Children.Add(b);
            }
            bool filling = false; var sliders = new Slider[4]; string[] names = { "Red", "Green", "Blue", "Dark parts" };
            for (int i = 0; i < 4; i++)
            {
                var row = new DockPanel { Margin = new Thickness(0, 9, 0, 0) }; var n = new TextBlock { Text = names[i], Width = 86, VerticalAlignment = VerticalAlignment.Center }; DockPanel.SetDock(n, Dock.Left); row.Children.Add(n);
                var value = new TextBlock { Width = 42, TextAlignment = TextAlignment.Right, VerticalAlignment = VerticalAlignment.Center, Foreground = muted }; DockPanel.SetDock(value, Dock.Right); row.Children.Add(value);
                var s = new Slider { Minimum = i == 3 ? -60 : 20, Maximum = i == 3 ? 60 : 100, SmallChange = 1, LargeChange = 5, IsSnapToTickEnabled = true, TickFrequency = 1, VerticalAlignment = VerticalAlignment.Center }; AutomationProperties.SetName(s, names[i]); bool dark = i == 3;
                s.ValueChanged += delegate { value.Text = dark ? (s.Value > 0 ? "+" : "") + (int)s.Value : (int)s.Value + "%"; if (filling) return; now = new ScreenColor((int)sliders[0].Value, (int)sliders[1].Value, (int)sliders[2].Value, (int)sliders[3].Value); send.Stop(); send.Start(); };
                sliders[i] = s; row.Children.Add(s); end.Children.Add(row);
            }
            FaceWindows.Small(owner, end, "White looks blue: less blue. Pink: more green. Green: less green. Yellow: more blue. If dark pictures vanish, move Dark parts to the right.");

            var save = FaceWindows.Foot(foot, "Save", FaceWindows.S(owner, "Primary"), Dock.Left); save.MinWidth = 90; save.Click += delegate { result = now; d.Close(); };
            var next = FaceWindows.Foot(foot, "Start", FaceWindows.S(owner, "Primary"), Dock.Left); next.MinWidth = 90;
            var back = FaceWindows.Foot(foot, "Back", FaceWindows.S(owner, "Quiet"), Dock.Left); FaceWindows.Foot(foot, "Cancel", FaceWindows.S(owner, "Quiet"), Dock.Left).IsCancel = true;
            var other = FaceWindows.Foot(foot, "", FaceWindows.S(owner, "Quiet"), Dock.Right); other.Margin = new Thickness(0);

            Action show = null;
            show = delegate
            {
                bool intro = round == 0, last = round == 4;
                step.Text = intro ? "About a minute" : last ? "Last step" : "Round " + round + " of 3"; head.Text = intro ? "Make white really white" : last ? "Check and fine-tune" : round == 1 ? "Which box looks white?" : "Which one is the purest white?";
                say.Text = intro ? "Put the Pixoo where it normally stands, at its normal brightness and in your normal light. Look at the Pixoo itself, not at a photo of it: cameras change colors." :
                    last ? "The top stripe should be white and the row below it plain gray. Compare with and without the correction." : round == 1 ? "Nine numbered boxes are on your Pixoo now. Pick the one without a blue or yellow tint." : round == 2 ? "Now they are closer together. Avoid boxes that look pink, green, blue or yellow. Number 5 is the one you picked." : "Once more, finer. If two look the same, take either. Number 5 is the one you picked.";
                grid.Visibility = intro || last ? Visibility.Collapsed : Visibility.Visible; end.Visibility = last ? Visibility.Visible : Visibility.Collapsed;
                save.Visibility = last ? Visibility.Visible : Visibility.Collapsed; next.Visibility = intro ? Visibility.Visible : Visibility.Collapsed; back.Visibility = intro ? Visibility.Collapsed : Visibility.Visible; save.IsDefault = last; next.IsDefault = intro;
                other.Content = intro ? "Only fine-tune" : last ? "Turn off" : ""; other.Visibility = intro && !was.IsOff || last ? Visibility.Visible : Visibility.Collapsed;
                if (last) { filling = true; sliders[0].Value = now.Red; sliders[1].Value = now.Green; sliders[2].Value = now.Blue; sliders[3].Value = now.Dark; filling = false; }
                if (intro) c.TryOut(null); else put();
            };
            for (int i = 0; i < 9; i++)
            {
                int n = i; var b = new Button { Content = (i + 1).ToString(), FontSize = 20, FontWeight = FontWeights.SemiBold, Height = 66, Margin = new Thickness(4) }; AutomationProperties.SetName(b, "Box " + (i + 1)); grid.Children.Add(b);
                b.Click += delegate
                {
                    if (round == 1) { warm = n - 1; tint = 0; } else { double w = round == 2 ? .7 : .3, t = round == 2 ? 5 : 2; warm += (n % 3 - 1) * w; tint += (1 - n / 3) * t; }
                    if (round == 3) now = Darker(ScreenColor.From(warm, tint), was.Dark); round++; show();
                };
            }
            next.Click += delegate { round = 1; show(); }; back.Click += delegate { if (round <= 1 || round == 4) round = 0; else round = 1; warm = tint = 0; now = was; show(); };
            other.Click += delegate { if (round == 0) { now = was; round = 4; show(); } else { result = ScreenColor.Off; d.Close(); } };
            var look = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) }; Action seen = delegate { lost.Visibility = c.Link.State == LinkState.Connected ? Visibility.Collapsed : Visibility.Visible; }; look.Tick += delegate { seen(); }; look.Start(); seen();
            show(); d.Loaded += delegate { next.Focus(); };
            try { d.ShowDialog(); } finally { look.Stop(); send.Stop(); if (result != null) c.Link.Color = result; c.TryOut(null); }
            return result;
        }

        static ScreenColor Darker(ScreenColor s, int dark) { return new ScreenColor(s.Red, s.Green, s.Blue, dark); }
    }
}
