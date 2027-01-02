using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    /// <summary>Keeps one face's script going: starts it hidden, picks up its pictures, restarts it after trouble.</summary>
    public sealed class ScriptRunner
    {
        public static int[] CrashWaits = { 2, 5, 15, 30, 60, 120, 300 };    // seconds
        public static int UnitMs = 1000;                                    // tests shrink a "second"
        public static int HealthyMs = 60000;                                // running this long forgets earlier crashes
        public static int MaxRunMs = 5 * 60 * 1000;                         // for scripts with "every"

        readonly string script, folder, output;
        readonly double? every;
        readonly ManualResetEvent stopped = new ManualResetEvent(false);
        readonly AutoResetEvent hurry = new AutoResetEvent(false);
        readonly object gate = new object();
        ScriptProcess current;
        string firstErr, lastErr;
        long outStamp; long outSize;
        DateTime badSince = DateTime.MinValue;
        bool gotPicture, crashShown, badShown;

        // called on background threads
        public Action<FaceImage> OnPicture;
        public Action<FaceImage> OnAlert;
        public string Alerts;                                       // folder for alert pictures
        public Dictionary<string, string> Settings = new Dictionary<string, string>();
        public Dictionary<string, string> Keys = new Dictionary<string, string>();
        readonly Dictionary<string, DateTime> badAlerts = new Dictionary<string, DateTime>();
        public Action<string> OnReported;       // "problem: ..." text, or null after "ok"
        public Action<string> OnTrouble;        // crash or start trouble, or null when it is over

        // what the buttons under the preview did since the script started, for scripts that read it
        readonly object pressGate = new object(); readonly List<object> presses = new List<object>(); int pressed; volatile bool again;
        string LiveFile { get { return Path.Combine(Path.GetDirectoryName(output), "live.json"); } }

        /// <summary>Tells the script about a button and the newest settings. name is null when only settings changed.</summary>
        public void Press(string name, Dictionary<string, string> settings)
        {
            Settings = settings;
            if (every.HasValue) { again = true; RunNow(); return; }
            ThreadPool.QueueUserWorkItem(delegate
            {
                lock (pressGate)
                {
                    if (Stopping) return;
                    if (name != null) { presses.Add(new Dictionary<string, object> { { "n", ++pressed }, { "name", name } }); if (presses.Count > 50) presses.RemoveAt(0); }
                    try { SafeFile.Write(LiveFile, new JavaScriptSerializer().Serialize(new Dictionary<string, object> { { "settings", Settings }, { "presses", presses } })); }
                    catch (IOException e) { Log.Write("Button not passed on: " + e.Message); }
                    catch (UnauthorizedAccessException e) { Log.Write("Button not passed on: " + e.Message); }
                }
            });
        }

        public ScriptRunner(string scriptPath, string faceFolder, string outputPath, double? everySeconds)
        {
            script = scriptPath; folder = faceFolder; output = outputPath; every = everySeconds;
        }

        public int ProcessId { get { lock (gate) return current == null ? 0 : current.Id; } }

        public void Start()
        {
            Directory.CreateDirectory(Path.GetDirectoryName(output));
            if (Alerts != null) Directory.CreateDirectory(Alerts);
            new Thread(Loop) { IsBackground = true, Name = "Script" }.Start();
        }

        /// <summary>When this returns, the script and everything it started are gone.</summary>
        public void Stop()
        {
            stopped.Set();
            ScriptProcess p;
            lock (gate) p = current;
            if (p != null) p.KillAll();
        }

        /// <summary>Skip the current wait between runs.</summary>
        public void RunNow() { hurry.Set(); }

        bool Stopping { get { return stopped.WaitOne(0); } }

        void Loop()
        {
            int failures = 0;
            try
            {
                File.Delete(output);
                if (Alerts != null) foreach (var old in Directory.GetFiles(Alerts)) File.Delete(old);      // left from last time
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            while (!Stopping)
            {
                var ran = Stopwatch.StartNew();
                string trouble = RunOnce();
                if (Stopping) return;
                double wait;
                if (trouble == null) { failures = 0; ClearTrouble(); wait = every.Value; }
                else
                {
                    if (ran.ElapsedMilliseconds >= HealthyMs) failures = 0;
                    wait = CrashWaits[Math.Min(failures, CrashWaits.Length - 1)];
                    failures++;
                    Log.Write("Script trouble: " + trouble);
                    crashShown = true;
                    Tell(OnTrouble, trouble + " Trying again in " + Words((int)wait) + ".");
                }
                hurry.Reset(); if (again) continue;        // pressed while it ran, so that run didn't know yet
                WaitHandle.WaitAny(new WaitHandle[] { stopped, hurry }, TimeSpan.FromMilliseconds(Math.Min(int.MaxValue, wait * UnitMs)));
            }
        }

        public static string Words(int s)
        {
            if (s < 60) return s + (s == 1 ? " second" : " seconds");
            return s / 60 + (s < 120 ? " minute" : " minutes");
        }

        void ClearTrouble() { if (crashShown) { crashShown = false; Tell(OnTrouble, null); } }

        void Tell<T>(Action<T> a, T v) where T : class { if (a != null && !Stopping) a(v); }

        /// <summary>Returns null after a good run of an "every" script, otherwise what went wrong.</summary>
        string RunOnce()
        {
            again = false; string program, args;       // this run knows all presses so far
            string cannot = Command(script, out program, out args);
            if (cannot != null) return cannot;
            firstErr = lastErr = null;
            lock (pressGate) { presses.Clear(); pressed = 0; try { File.Delete(LiveFile); } catch (IOException) { } catch (UnauthorizedAccessException) { } }
            var env = new Dictionary<string, string> { { "FACE_OUTPUT", output }, { "FACE_LIVE", LiveFile }, { "PYTHONUNBUFFERED", "1" } };
            if (Alerts != null) env["FACE_ALERTS"] = Alerts;
            foreach (var s in Settings) env["FACE_SET_" + s.Key] = s.Value;
            foreach (var k in Keys) env[k.Key] = k.Value;
            ScriptProcess p;
            try
            {
                lock (gate)
                {
                    if (Stopping) return null;
                    p = current = new ScriptProcess(program, args, folder, env, Printed, Complained);
                }
            }
            catch (Win32Exception e) { return "The script could not be started: " + e.Message + "."; }
            Log.Write("Script started: " + script + " (" + p.Id + ")");
            try
            {
                var clock = Stopwatch.StartNew();
                while (!p.WaitForExit(150))
                {
                    if (Stopping) return null;
                    PickUp(); PickUpAlerts();
                    if (crashShown && gotPicture) ClearTrouble();
                    if (crashShown && !every.HasValue && clock.ElapsedMilliseconds > 10 * UnitMs) ClearTrouble();
                    if (every.HasValue && clock.ElapsedMilliseconds > Math.Max(MaxRunMs, every.Value * UnitMs))
                        return "The script took too long and was ended.";
                }
                int code = p.ExitCode;
                p.KillAll();            // anything it left running
                p.FinishReading();
                if (Stopping) return null;
                for (int i = 0; i < 10 && !PickUp(); i++) Thread.Sleep(50);
                PickUpAlerts();
                if (code != 0)
                {
                    string why = Path.GetExtension(script).ToLowerInvariant() == ".py" ? lastErr : firstErr;
                    return "The script crashed" + (string.IsNullOrEmpty(why) ? " (code " + code + ")." : ": " + Trim(why));
                }
                if (!every.HasValue) return "The script stopped by itself.";
                if (!gotPicture) return "The script finished without saving a picture.";
                return null;
            }
            finally { lock (gate) current = null; p.Dispose(); gotPicture = gotPicture && every.HasValue; }
        }

        static string Trim(string s)
        {
            s = s.Trim();
            if (s.Length > 160) s = s.Substring(0, 157) + "...";
            return s.EndsWith(".") || s.EndsWith("!") ? s : s + ".";
        }

        /// <summary>Sends a new picture on. False means a file is there but not readable yet.</summary>
        bool PickUp()
        {
            FileInfo f = new FileInfo(output);
            if (!f.Exists || f.Length == 0) return true;
            long stamp = f.LastWriteTimeUtc.Ticks, size = f.Length;
            if (stamp == outStamp && size == outSize) return true;
            try
            {
                var img = FaceImage.Load(output);
                outStamp = stamp; outSize = size; badSince = DateTime.MinValue; gotPicture = true;
                if (badShown) { badShown = false; if (OnReported != null && !Stopping) OnReported(null); }
                Tell(OnPicture, img);
                return true;
            }
            catch (IOException) { return false; }                   // still being written
            catch (UnauthorizedAccessException) { return false; }
            catch (InvalidDataException e)
            {
                if (badSince == DateTime.MinValue) badSince = DateTime.UtcNow;
                if ((DateTime.UtcNow - badSince).TotalSeconds < 3) return false;    // maybe half written
                outStamp = stamp; outSize = size; badSince = DateTime.MinValue;
                badShown = true;
                Tell(OnReported, "The script saved a file that is not a picture. " + e.Message);
                return true;
            }
        }

        /// <summary>Takes finished pictures out of the alerts folder, oldest first.</summary>
        void PickUpAlerts()
        {
            if (Alerts == null) return;
            FileInfo[] files;
            try { files = new DirectoryInfo(Alerts).GetFiles(); } catch (IOException) { return; }
            if (files.Length == 0) return;
            Array.Sort(files, delegate(FileInfo a, FileInfo b) { int c = a.CreationTimeUtc.CompareTo(b.CreationTimeUtc); return c != 0 ? c : string.CompareOrdinal(a.Name, b.Name); });
            foreach (var f in files)
            {
                FaceImage img = null;
                try { img = FaceImage.Load(f.FullName); }
                catch (IOException) { continue; }                       // still being written
                catch (UnauthorizedAccessException) { continue; }
                catch (InvalidDataException)
                {
                    DateTime since;
                    if (!badAlerts.TryGetValue(f.Name, out since)) { badAlerts[f.Name] = DateTime.UtcNow; continue; }
                    if ((DateTime.UtcNow - since).TotalSeconds < 3) continue;       // maybe half written
                    Log.Write("Alert file is not a picture: " + f.Name);
                }
                badAlerts.Remove(f.Name);
                try { f.Delete(); } catch (IOException) { continue; } catch (UnauthorizedAccessException) { continue; }
                if (img != null) Tell(OnAlert, img);
            }
        }

        /// <summary>Keys must not end up in the log or on the screen.</summary>
        string Hide(string line)
        {
            foreach (var k in Keys.Values) if (k.Length > 3) line = line.Replace(k, "(key)");
            return line;
        }

        void Printed(string line)
        {
            line = Hide(line.Trim());
            if (line.StartsWith("problem:", StringComparison.OrdinalIgnoreCase))
            {
                string t = line.Substring(8).Trim();
                Log.Write("Script says: " + line);
                Tell(OnReported, t.Length == 0 ? "The script reported a problem." : t);
            }
            else if (line.Equals("ok", StringComparison.OrdinalIgnoreCase)) { if (!Stopping && OnReported != null) OnReported(null); }
        }

        void Complained(string line)
        {
            if (line.Trim().Length == 0) return;
            line = Hide(line);
            if (firstErr == null) firstErr = line;
            lastErr = line;
        }

        /// <summary>How to start each kind of script. Returns a plain message when it cannot be started.</summary>
        static string Command(string script, out string program, out string args)
        {
            string sys = Environment.SystemDirectory;
            program = null; args = "";
            if (!File.Exists(script)) return "The script file " + Path.GetFileName(script) + " is missing.";
            switch (Path.GetExtension(script).ToLowerInvariant())
            {
                case ".ps1":
                    program = Path.Combine(sys, @"WindowsPowerShell\v1.0\powershell.exe");
                    args = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + script + "\"";
                    return null;
                case ".bat":
                case ".cmd":
                    program = Path.Combine(sys, "cmd.exe");
                    args = "/d /s /c \"\"" + script + "\"\"";
                    return null;
                case ".exe": program = script; return null;
                case ".py":
                    program = OnPath("python.exe");
                    args = "\"" + script + "\"";
                    return program == null ? "This face needs Python, which is not installed on this PC." : null;
                default: return "The app cannot run " + Path.GetExtension(script) + " files. Use .ps1, .bat, .cmd, .exe or .py.";
            }
        }

        public static readonly string[] Kinds = { ".ps1", ".bat", ".cmd", ".exe", ".py" };

        static string OnPath(string exe)
        {
            foreach (var d in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';'))
            {
                if (d.Trim() == "" || d.IndexOf("WindowsApps", StringComparison.OrdinalIgnoreCase) >= 0) continue;   // Store stub
                try { string p = Path.Combine(d.Trim().Trim('"'), exe); if (File.Exists(p)) return p; } catch (ArgumentException) { }
            }
            return null;
        }
    }
}
