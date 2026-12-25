// Runs the face maker by itself, with the main window's looks. Arguments: folder to save in, [picture to open], [--remote file]
// With --remote it obeys lines written to that file, so tests can draw without touching the real mouse and keyboard.
using System; using System.IO; using System.Reflection; using System.Windows; using System.Windows.Input; using System.Windows.Markup; using System.Windows.Threading; using PixooFaces;
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]
static class MakerHost
{
    static object Field(object o, string n) { return o.GetType().GetField(n, BindingFlags.NonPublic | BindingFlags.Instance).GetValue(o); }
    [STAThread]
    static void Main(string[] a)
    {
        int at = Array.IndexOf(a, "--remote"); string remote = at >= 0 ? a[at + 1] : null, open = a.Length > 1 && at != 1 ? a[1] : null;
        string xaml; using (var r = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("MainWindow.xaml"))) xaml = r.ReadToEnd();
        // only its resources: the rest needs the whole app
        int from = xaml.IndexOf("<Window.Resources>") + 18, to = xaml.IndexOf("</Window.Resources>"); string head = xaml.Substring(xaml.IndexOf("xmlns="), xaml.IndexOf("Title=") - xaml.IndexOf("xmlns="));
        var res = (ResourceDictionary)XamlReader.Parse("<ResourceDictionary " + head + ">" + xaml.Substring(from, to - from) + "</ResourceDictionary>");
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown }; var owner = new Window { Resources = res };
        string log = Path.Combine(a[0], "..", "maker-log.txt"); int shows = 0;
        Action<string> say = delegate(string s)
        {
            for (int i = 0; ; i++) try { File.AppendAllText(log, s + "\r\n"); return; } catch (IOException) { if (i == 50) throw; System.Threading.Thread.Sleep(10); }     // the test may be reading it
        };
        app.DispatcherUnhandledException += delegate(object s, DispatcherUnhandledExceptionEventArgs e) { say("CRASH " + e.Exception); };
        MakerWindow m = null;
        m = new MakerWindow(owner, a[0], open, delegate(FaceImage i) { say(DateTime.Now.ToString("HH:mm:ss.fff") + (i == null ? " stop" : " show " + ++shows + " frames=" + i.Frames.Length + " speed=" + i.SpeedMs)); }, delegate(string p) { say("saved " + p); });
        var w = (Window)Field(m, "w"); if (remote != null) { w.ShowActivated = false; w.WindowStartupLocation = WindowStartupLocation.Manual; w.Left = 40; w.Top = 40; }
        w.Closed += delegate { say("closed"); app.Shutdown(); }; m.Show();
        if (remote != null)
        {
            int done = 0; var canvas = (MakerCanvas)Field(m, "canvas"); var t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(30) };
            t.Tick += delegate
            {
                string[] lines; try { lines = File.Exists(remote) ? File.ReadAllLines(remote) : new string[0]; } catch (IOException) { return; }
                while (done < lines.Length)
                {
                    var c = lines[done++].Split(' '); if (c[0] == "") continue;
                    if (c[0] == "drag")     // drag x0 y0 x1 y1 ...: what the canvas reports for a mouse
                    {
                        canvas.Pressed(int.Parse(c[1]), int.Parse(c[2]), false); for (int i = 3; i + 1 < c.Length; i += 2) if (canvas.Busy) canvas.Dragged(int.Parse(c[i]), int.Parse(c[i + 1])); canvas.Released();
                    }
                    else if (c[0] == "hold") { canvas.Pressed(int.Parse(c[1]), int.Parse(c[2]), false); for (int i = 3; i + 1 < c.Length; i += 2) canvas.Dragged(int.Parse(c[i]), int.Parse(c[i + 1])); }
                    else if (c[0] == "drop") canvas.Released();
                    else if (c[0] == "hover") { canvas.AtX = int.Parse(c[1]); canvas.AtY = int.Parse(c[2]); canvas.Hovered(); }
                    else if (c[0] == "key") { var mods = c.Length > 2 ? (ModifierKeys)Enum.Parse(typeof(ModifierKeys), c[2]) : ModifierKeys.None; app.Dispatcher.BeginInvoke(new Action(delegate { m.KeyPressed((Key)Enum.Parse(typeof(Key), c[1]), mods); })); }     // later, as a key may open a question
                    else if (c[0] == "focus") canvas.Focus();
                    else if (c[0] == "size") { w.Width = double.Parse(c[1]); w.Height = double.Parse(c[2]); }
                    else if (c[0] == "open") { string f = string.Join(" ", c, 1, c.Length - 1); app.Dispatcher.BeginInvoke(new Action(delegate { m.OpenFile(f, false); })); }
                    else if (c[0] == "tryclose") { app.Dispatcher.BeginInvoke(new Action(delegate { say("tryclose " + m.TryClose()); })); }
                    say("did " + done);
                }
            };
            t.Start();
        }
        app.Run();
    }
}
