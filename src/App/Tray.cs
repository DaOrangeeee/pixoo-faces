using System;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using Forms = System.Windows.Forms;

namespace PixooFaces
{
    /// <summary>The icon by the clock and its menu.</summary>
    sealed class Tray : IDisposable
    {
        readonly Forms.NotifyIcon icon = new Forms.NotifyIcon();
        readonly Controller c; readonly MainWindow main; readonly Action quit; ContextMenu menu;

        public Tray(Controller controller, MainWindow window, Action quitApp)
        {
            c = controller; main = window; quit = quitApp;
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("icon.ico")) icon.Icon = new System.Drawing.Icon(s, Forms.SystemInformation.SmallIconSize);
            icon.Text = "Pixoo Faces"; icon.Visible = true;
            icon.MouseUp += delegate(object o, Forms.MouseEventArgs e) { if (e.Button == Forms.MouseButtons.Left) main.Open(); else if (e.Button == Forms.MouseButtons.Right) Menu(); };
            watch.Tick += delegate { Watch(); }; watch.Start();
            main.UpdateFound += delegate(UpdateInfo u) { Log.Write("Offered version " + u.Version + " by the clock"); Hint("Version " + u.Version + " is ready. Click here to choose whether to update."); };
            icon.BalloonTipClicked += delegate { main.Open(); };
            c.Changed += delegate { main.W.Dispatcher.BeginInvoke(new Action(Describe)); };
        }

        // a face that stays broken overnight should not go unnoticed
        readonly System.Windows.Threading.DispatcherTimer watch = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(30) };
        readonly System.Collections.Generic.Dictionary<string, DateTime> badSince = new System.Collections.Generic.Dictionary<string, DateTime>(); readonly System.Collections.Generic.HashSet<string> told = new System.Collections.Generic.HashSet<string>();
        void Watch()
        {
            var bad = c.Problems();
            foreach (var id in new System.Collections.Generic.List<string>(badSince.Keys)) if (!bad.ContainsKey(id)) { badSince.Remove(id); told.Remove(id); }
            foreach (var b in bad)
            {
                if (!badSince.ContainsKey(b.Key)) badSince[b.Key] = DateTime.UtcNow;
                if ((DateTime.UtcNow - badSince[b.Key]).TotalMinutes < 10 || !told.Add(b.Key)) continue;
                var f = c.Store.Get(b.Key);
                Hint((f != null ? f.Name : b.Key) + " has had a problem for 10 minutes. " + b.Value);
            }
        }

        void Describe()
        {
            var f = c.CurrentId == null ? null : c.Store.Get(c.CurrentId);
            string t = c.Link.State == LinkState.Missing ? "Pixoo not found" : c.FaceProblem != null ? "Problem with " + (f != null ? f.Name : c.CurrentId) : f != null ? f.Name : "No face on";
            t = "Pixoo Faces: " + t;
            icon.Text = t.Length > 63 ? t.Substring(0, 60) + "..." : t;
        }

        public void Hint(string text) { icon.ShowBalloonTip(6000, "Pixoo Faces", text, Forms.ToolTipIcon.None); }

        void Menu()
        {
            menu = new ContextMenu(); menu.Resources = main.W.Resources;
            Add(menu, "Open Pixoo Faces", main.Open, false);
            if (main.Update != null) Add(menu, "Update to " + main.Update.Version, delegate { main.Open(); main.Install(); }, false);
            menu.Items.Add(new Separator());
            var show = new MenuItem { Header = "Show a face" };
            foreach (var f in c.Store.Faces)
            {
                if (f.Problem != null) continue;
                string id = f.Id; Add(show, f.Name, delegate { c.ShowNow(id); }, string.Equals(id, c.CurrentId, StringComparison.OrdinalIgnoreCase));
            }
            show.IsEnabled = show.Items.Count > 0; menu.Items.Add(show);
            bool there = c.Link.State == LinkState.Connected;
            var bright = new MenuItem { Header = "Brightness", IsEnabled = there };
            foreach (var n in new[] { 10, 25, 50, 75, 100 }) { int v = n; Add(bright, v + "%", delegate { c.Link.SetBrightness(v); }, c.Link.Brightness == v); }
            menu.Items.Add(bright);
            bool off = c.Link.ScreenOn == false;
            Add(menu, off ? "Turn screen on" : "Turn screen off", delegate { c.SetScreen(off); }, false).IsEnabled = there;
            menu.Items.Add(new Separator());
            Add(menu, "Quit", quit, false);
            menu.Placement = System.Windows.Controls.Primitives.PlacementMode.MousePoint;
            Shell.Focus(main.W);        // so a click elsewhere closes the menu
            menu.IsOpen = true;
        }

        static MenuItem Add(ItemsControl m, string text, Action act, bool check)
        {
            var i = new MenuItem { Header = text, IsChecked = check }; i.Click += delegate { act(); }; m.Items.Add(i); return i;
        }

        public void Dispose() { watch.Stop(); icon.Visible = false; icon.Dispose(); }
    }
}
