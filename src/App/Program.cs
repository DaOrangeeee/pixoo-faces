using System;
using System.ComponentModel;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.Versioning;
using System.Threading;
using System.Windows;
using Microsoft.Win32;

[assembly: TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]
[assembly: AssemblyTitle("Pixoo Faces")]
[assembly: AssemblyProduct("Pixoo Faces")]
[assembly: AssemblyDescription("Shows faces on a Divoom Pixoo 64")]

namespace PixooFaces
{
    static class Program
    {
        public static string AppFolder { get { return Path.GetDirectoryName(Shell.Exe); } }
        public static string LogFile;

        static bool restart;
        /// <summary>Quits and starts the program again, used after an update.</summary>
        public static bool Restart(Action quit) { restart = true; quit(); restart = Quitting; return Quitting; }      // false when the person keeps unsaved work open
        static bool Quitting;
        public static Version Version { get { return Updater.Short(Assembly.GetExecutingAssembly().GetName().Version); } }
        public static string UpdateServer, GalleryServer, CommunityServer, PicturesFolder;      // tests only

        /// <summary>--tray starts without the window. --data "folder" keeps settings elsewhere (used by the tests).</summary>
        [STAThread]
        static void Main(string[] args)
        {
            int at = Array.IndexOf(args, "--data");
            string data = at >= 0 && at + 1 < args.Length ? Path.GetFullPath(args[at + 1]) : null;
            string id = "PixooFaces" + (data == null ? "" : "-" + (uint)data.ToLowerInvariant().GetHashCode());
            int from = Array.IndexOf(args, "--update-from");
            int shop = Array.IndexOf(args, "--gallery-from"), pics = Array.IndexOf(args, "--pictures-to");
            int club = Array.IndexOf(args, "--community-from"); CommunityServer = club >= 0 && club + 1 < args.Length ? args[club + 1] : at >= 0 ? "off" : null;      // a test never reaches the real one
            GalleryServer = shop >= 0 && shop + 1 < args.Length ? args[shop + 1] : null; PicturesFolder = pics >= 0 && pics + 1 < args.Length ? args[pics + 1] : null;
            UpdateServer = from >= 0 && from + 1 < args.Length ? args[from + 1] : null;
            if (AppFolder.StartsWith(Path.GetTempPath().TrimEnd('\\'), StringComparison.OrdinalIgnoreCase) && AppFolder.IndexOf(".zip", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                MessageBox.Show("Pixoo Faces is still inside the zip file. Right-click the zip, choose Extract All, then start Pixoo Faces from the new folder.", "Pixoo Faces", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            bool first;
            using (var one = new Mutex(true, @"Local\" + id, out first))
            using (var show = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\" + id + "-show"))
            {
                if (!first) { show.Set(); return; }         // the copy that is running opens its window
                data = data ?? DataFolder();
                LogFile = Path.Combine(data, "log.txt"); Log.Open(LogFile); Log.Write("Pixoo Faces started");
                AppDomain.CurrentDomain.UnhandledException += delegate(object s, UnhandledExceptionEventArgs e) { Log.Write("CRASH " + e.ExceptionObject); };
                Go(data, args.Contains("--tray"), show);
                Log.Write("Pixoo Faces quit");
                GC.KeepAlive(one);
            }
            if (restart) System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(Shell.Exe, string.Join(" ", args.Where(a => a != "--tray").Select(a => "\"" + a + "\""))) { UseShellExecute = false });
        }

        /// <summary>Beside the app, so the whole folder can be moved; in the user's own folder if that is not writable.</summary>
        static string DataFolder()
        {
            string beside = Path.Combine(AppFolder, "Data");
            try
            {
                Directory.CreateDirectory(beside);
                string t = Path.Combine(beside, "write-test"); File.WriteAllText(t, ""); File.Delete(t);
                return beside;
            }
            catch (UnauthorizedAccessException) { }
            catch (IOException) { }
            string own = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Pixoo Faces");
            Directory.CreateDirectory(own);
            return own;
        }

        static void Go(string data, bool quiet, EventWaitHandle show)
        {
            Directory.CreateDirectory(data);
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            var settings = Settings.Load(data, AppFolder);
            if (settings.FacesFolder == "") try { Directory.CreateDirectory(settings.Folder); } catch (IOException) { } catch (UnauthorizedAccessException) { }
            using (var c = new Controller(data, settings))
            {
                bool quitting = false; Tray tray = null;
                MainWindow window = null;
                Action end = delegate { quitting = Quitting = true; if (tray != null) tray.Dispose(); c.Dispose(); app.Shutdown(); };
                Action quit = delegate { if (window == null || window.CloseMaker()) end(); };       // unsaved drawings first
                var main = new MainWindow(c, quit, data); window = main;
                tray = new Tray(c, main, quit);
                app.DispatcherUnhandledException += delegate(object s, System.Windows.Threading.DispatcherUnhandledExceptionEventArgs e)
                {
                    Log.Write("Unexpected: " + e.Exception); e.Handled = true;
                    main.Notice("Something went wrong in the app: " + e.Exception.Message);
                };
                main.W.Closing += delegate(object s, CancelEventArgs e)
                {
                    if (quitting) return;
                    e.Cancel = true; main.W.Hide();
                    if (!settings.TrayHintShown) { settings.TrayHintShown = true; settings.Save(); tray.Hint("Still running here by the clock. Right-click the icon to quit."); }
                };
                app.SessionEnding += delegate { end(); };
                PowerModeChangedEventHandler power = delegate(object s, PowerModeChangedEventArgs e) { if (e.Mode == PowerModes.Resume) c.WakeUp(); };
                SystemEvents.PowerModeChanged += power;
                var wait = ThreadPool.RegisterWaitForSingleObject(show, delegate { app.Dispatcher.BeginInvoke(new Action(main.Open)); }, null, -1, false);
                ThreadPool.QueueUserWorkItem(delegate { Updater.CleanUp(Shell.Exe, data); });
                try { Shell.RefreshStartup(); } catch (UnauthorizedAccessException) { }
                try { Gallery.Recover(settings.Folder); } catch (Exception e) { Log.Write("Recover: " + e.Message); }      // an update the PC stopped in the middle of
                if (!quiet) main.Open();        // first, so the window is there at once
                c.Start();
                app.Run();
                wait.Unregister(null); SystemEvents.PowerModeChanged -= power;
            }
        }
    }
}
