using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading;

namespace PixooFaces
{
    /// <summary>Decides which face is on and connects the folder, the script and the Pixoo.</summary>
    public sealed class Controller : IDisposable
    {
        public readonly Settings Settings;
        public readonly FaceStore Store = new FaceStore();
        public readonly PixooLink Link = new PixooLink();
        public event Action Changed;

        readonly object gate = new object();
        readonly string data;
        string currentId;                   // the face the user wants on; may be missing right now
        Face running;                       // the version of it that is on
        FaceImage image;                    // the picture of the face that is on, also while an alert covers it

        /// <summary>A script that is running: the one of the face that is on, and those allowed in the background.</summary>
        sealed class Live { public Face Face; public ScriptRunner Runner; public FaceImage Image; public string Reported, Trouble; public string Problem { get { return Trouble ?? Reported; } } }
        readonly Dictionary<string, Live> live = new Dictionary<string, Live>(StringComparer.OrdinalIgnoreCase);
        public readonly KeyStore Keys;
        public readonly SettingStore Choices;
        bool disposed;

        public Controller(string dataFolder, Settings settings)
        {
            data = dataFolder; Settings = settings; Keys = new KeyStore(Path.Combine(dataFolder, "keys.json")); Choices = new SettingStore(Path.Combine(dataFolder, "face-settings.json"));
            alertTimer = new Timer(delegate { AlertTick(); });
        }

        public void Start()
        {
            Store.Changed += delegate { Sync(); Raise(); };
            Link.Changed += Raise;
            Link.Found += delegate(string a) { NightCheck(true); if (Settings.LastFound != a) { Settings.LastFound = a; Settings.Save(); } };
            if (Settings.DefaultFace != "") currentId = Settings.DefaultFace;
            Store.Start(Settings.Folder);
            Link.Color = Settings.Color;
            Link.Start(Settings.PixooAddress, Settings.LastFound);
            Sync();
            night = new Timer(delegate { NightCheck(false); }, null, 500, NightTickMs);
        }

        // ---- screen off at night ----
        public static int NightTickMs = 15000;
        public Func<DateTime> Clock = delegate { return DateTime.Now; };
        Timer night; bool? wasNight; bool byHand;

        public static bool InNight(int minute, int from, int to) { return from <= to ? minute >= from && minute < to : minute >= from || minute < to; }

        /// <summary>Acts when the night starts or ends, and when the Pixoo returns during it. What the owner sets by hand holds until then.</summary>
        void NightCheck(bool pixooReturned)
        {
            bool? set = null;
            lock (gate)
            {
                if (disposed) return;
                var t = Clock();
                bool now = Settings.NightOff && InNight(t.Hour * 60 + t.Minute, Settings.NightFrom, Settings.NightTo);
                bool changed = wasNight != now;
                if (changed) byHand = false;
                if (now && !byHand && (changed || pixooReturned)) set = false;
                else if (!now && Settings.NightTurnedItOff) set = true;
                wasNight = now;
                if (set == null) return;
                if (Settings.NightTurnedItOff != now) { Settings.NightTurnedItOff = now; Settings.Save(); }
            }
            Log.Write("Night: screen " + (set.Value ? "on" : "off"));
            Link.SetScreen(set.Value);
        }

        public void SetScreen(bool on)
        {
            lock (gate) { byHand = true; if (Settings.NightTurnedItOff && on) { Settings.NightTurnedItOff = false; Settings.Save(); } }
            Link.SetScreen(on);
        }

        public void SetNight(bool on, int from, int to)
        {
            lock (gate) { Settings.NightOff = on; Settings.NightFrom = from; Settings.NightTo = to; wasNight = null; }
            NightCheck(false);
        }

        void Raise() { var h = Changed; if (h != null) h(); }

        public string CurrentId { get { lock (gate) return currentId; } }
        /// <summary>The picture that is on, or null while waiting for a script's first one. An alert counts while it shows.</summary>
        public FaceImage Image { get { lock (gate) return tryOut ?? (alert != null ? alert.Image : image); } }
        public int ScriptProcessId { get { lock (gate) { var l = Current(); return l == null ? 0 : l.Runner.ProcessId; } } }
        public int ProcessOf(string id) { lock (gate) { Live l; return live.TryGetValue(id, out l) ? l.Runner.ProcessId : 0; } }
        Live Current() { Live l; return currentId != null && live.TryGetValue(currentId, out l) ? l : null; }

        // ---- background faces ----
        public bool InBackground(string id) { lock (gate) return Settings.Background.Contains(id, StringComparer.OrdinalIgnoreCase); }

        /// <summary>Only the owner calls this: the face's script then runs whenever the app does.</summary>
        public void SetBackground(string id, bool on)
        {
            lock (gate)
            {
                Settings.Background.RemoveAll(x => string.Equals(x, id, StringComparison.OrdinalIgnoreCase));
                if (on) Settings.Background.Add(id);
                Settings.Save();
            }
            Sync(); Raise();
        }

        /// <summary>What is wrong with a running script, or null.</summary>
        public string ScriptProblem(string id) { lock (gate) { Live l; return live.TryGetValue(id, out l) ? l.Problem : null; } }

        /// <summary>Everything that needs the owner's attention, by face.</summary>
        public Dictionary<string, string> Problems()
        {
            var all = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            string on = CurrentId, p = FaceProblem;
            if (on != null && p != null) all[on] = p;
            lock (gate)
            {
                if (!Store.Loaded || Store.Problem != null) return all;
                foreach (var id in Settings.Background)
                {
                    if (all.ContainsKey(id)) continue;
                    var f = Store.Get(id); Live l;
                    if (f == null) continue;
                    p = f.Problem ?? (live.TryGetValue(id, out l) ? l.Problem : null);
                    if (p != null) all[id] = p;
                }
            }
            return all;
        }

        /// <summary>True when the face still waits for a key or a setting it cannot do without.</summary>
        public bool NeedsSetUp(Face f)
        {
            if (!f.IsScript) return false;
            if (f.Keys.Count > 0 && Keys.For(f.Id, f.Keys).Count < f.Keys.Count) return true;
            if (!f.Settings.Any(s => s.Required)) return false;
            var v = Choices.For(f.Id, f.Settings); return f.Settings.Any(s => s.Required && v[s.Name] == "");
        }

        public void SetKeys(string id, Dictionary<string, string> typed) { SetUp(id, typed, null); }

        /// <summary>Saves what the owner chose and typed, and restarts the script with it. False when it could not be kept for the next start.</summary>
        public bool SetUp(string id, Dictionary<string, string> typed, Dictionary<string, string> chosen)
        {
            bool saved = true;
            if (typed != null) foreach (var k in typed) saved &= Keys.Set(id, k.Key, k.Value);
            if (chosen != null) saved &= Choices.Set(id, chosen);
            lock (gate) { Live l; if (live.TryGetValue(id, out l)) { live.Remove(id); l.Runner.Stop(); } }
            Sync(); Raise(); return saved;
        }

        /// <summary>One of the buttons under the preview. times is -1 for the minus of a counter. False when it could not be kept for the next start.</summary>
        public bool Press(string id, FaceButton b, int times)
        {
            var f = Store.Get(id); if (f == null || !f.Buttons.Contains(b)) return true;
            bool saved = true; var values = Choices.For(id, f.Settings);
            if (b.Press == null)
            {
                b.Do(values, times);
                if (!f.Live) return SetUp(id, null, values);
                saved = Choices.Set(id, values);
            }
            lock (gate)
            {
                Live l; if (live.TryGetValue(id, out l)) l.Runner.Press(b.Press, Choices.For(id, f.Settings));
                waiting.Clear(); if (alert != null) NextAlert();        // what the owner does is not hidden by a pop-up
            }
            Raise(); return saved;
        }

        // ---- alerts: a picture that covers the face for a few seconds ----
        sealed class Alert { public string From; public FaceImage Image; public double Seconds; public DateTime Came; }
        public static int AlertTooOldMs = 60000, AlertStuckMs = 30000;
        const int MostWaiting = 20;
        readonly Queue<Alert> waiting = new Queue<Alert>();
        readonly Timer alertTimer;
        Alert alert; DateTime alertBegan; DateTime? alertSeen;

        /// <summary>The name of the face whose alert is showing, or null.</summary>
        public string AlertFrom { get { lock (gate) return alert == null ? null : alert.From; } }

        // ---- faces that come from the gallery ----
        readonly HashSet<string> held = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        /// <summary>Stops a face's script while its files are replaced, and lets it go on afterwards.</summary>
        public void Hold(string id, bool on) { lock (gate) { if (on) held.Add(id); else held.Remove(id); } Sync(); Raise(); }

        /// <summary>The same face under a new file name, such as a still picture that was saved again as a GIF.</summary>
        public void Renamed(string old, string now)
        {
            lock (gate)
            {
                if (string.Equals(Settings.DefaultFace, old, StringComparison.OrdinalIgnoreCase)) { Settings.DefaultFace = now; Settings.Save(); }
                if (string.Equals(currentId, old, StringComparison.OrdinalIgnoreCase)) currentId = now;
            }
            Sync(); Raise();
        }

        /// <summary>A new face must not inherit the keys, choices or permissions of an earlier one with the same name.</summary>
        public void StartClean(string id)
        {
            Keys.Forget(id); Choices.Forget(id);
            bool changed;
            lock (gate)
            {
                changed = Settings.Background.RemoveAll(x => string.Equals(x, id, StringComparison.OrdinalIgnoreCase)) > 0;
                if (string.Equals(Settings.DefaultFace, id, StringComparison.OrdinalIgnoreCase)) { Settings.DefaultFace = ""; changed = true; }
                if (string.Equals(currentId, id, StringComparison.OrdinalIgnoreCase)) { currentId = null; running = null; image = null; }
                if (changed) Settings.Save();
            }
            Sync(); Raise();
        }

        // ---- the face maker shows its work ----
        FaceImage tryOut;
        /// <summary>Shows this instead of everything else until it is called with null.</summary>
        public void TryOut(FaceImage i)
        {
            lock (gate)
            {
                if (disposed || (i == null && tryOut == null)) return;
                tryOut = i; waiting.Clear(); if (alert != null) EndAlert();
                if (i != null) Link.Show(i); else if (image != null) Link.Show(image); else Link.Clear();
            }
            Raise();
        }

        bool CanAlert { get { return Link.State == LinkState.Connected && Link.ScreenOn != false; } }

        void Take(Live l, FaceImage img)
        {
            lock (gate)
            {
                Live now;
                if (disposed || !live.TryGetValue(l.Face.Id, out now) || now != l) return;
                if (tryOut != null) return;
                if (!CanAlert) { Log.Write("Alert from " + l.Face.Id + " skipped: the Pixoo is off or away"); return; }
                waiting.Enqueue(new Alert { From = l.Face.Name, Image = img, Seconds = l.Face.AlertSeconds, Came = DateTime.UtcNow });
                while (waiting.Count > MostWaiting) waiting.Dequeue();
                if (alert != null) return;
                NextAlert();
            }
            Raise();
        }

        void NextAlert()    // under gate
        {
            while (waiting.Count > 0)
            {
                var a = waiting.Dequeue();
                if (!CanAlert || (DateTime.UtcNow - a.Came).TotalMilliseconds > AlertTooOldMs) continue;     // old news
                alert = a; alertBegan = DateTime.UtcNow; alertSeen = null;
                Log.Write("Alert from " + a.From);
                Link.Show(a.Image); alertTimer.Change(100, 100);
                return;
            }
            EndAlert();
            if (image != null) Link.Show(image); else Link.Clear();
        }

        void EndAlert() { alert = null; alertTimer.Change(Timeout.Infinite, Timeout.Infinite); }

        void AlertTick()
        {
            lock (gate)
            {
                if (disposed || alert == null) return;
                var now = DateTime.UtcNow;
                if (alertSeen == null && Link.UpToDate) alertSeen = now;        // the time counts from when it is really there
                bool over = alertSeen != null ? (now - alertSeen.Value).TotalSeconds >= alert.Seconds : (now - alertBegan).TotalMilliseconds > AlertStuckMs;
                if (!over && CanAlert) return;
                NextAlert();
            }
            Raise();
        }

        /// <summary>Puts a face's own picture on, unless an alert covers it; then it follows right after.</summary>
        void Put(FaceImage i, bool mayWait) { image = i; if (alert == null && tryOut == null && i != null) Link.Show(i, mayWait); }

        /// <summary>What is wrong with the face that is on, in plain words, or null.</summary>
        public string FaceProblem
        {
            get
            {
                lock (gate)
                {
                    if (currentId == null || !Store.Loaded) return null;
                    var f = Store.Get(currentId);
                    if (f == null) return Store.Problem != null ? null : "\"" + currentId + "\" is no longer in the Faces folder. Put it back or pick another face.";
                    var l = Current(); return f.Problem ?? (l == null ? null : l.Problem);
                }
            }
        }

        public void ShowNow(string id)
        {
            lock (gate)
            {
                var f = Store.Get(id);
                if (f == null || f.Problem != null) return;
                waiting.Clear(); if (alert != null) EndAlert();        // what the owner picks comes first
                if (id == currentId && ReferenceEquals(f, running))
                {
                    var l = Current(); if (l != null) l.Runner.RunNow();        // do not make them wait for the next try
                    if (image != null && tryOut == null) Link.Show(image);        // something else may have been put on the Pixoo
                }
                else { currentId = id; Sync(); }
            }
            Raise();
        }

        public void MakeDefault(string id)
        {
            var f = Store.Get(id);
            if (f == null || f.Problem != null) return;
            Settings.DefaultFace = id; Settings.Save();
            if (id != CurrentId) ShowNow(id); else Raise();
        }

        public void ClearDefault() { Settings.DefaultFace = ""; Settings.Save(); Raise(); }

        /// <summary>Stops using a face that is about to be removed, so its files are free.</summary>
        public void LetGo(string id)
        {
            if (string.Equals(Settings.DefaultFace, id, StringComparison.OrdinalIgnoreCase)) { Settings.DefaultFace = ""; Settings.Save(); }
            lock (gate)
            {
                if (Settings.Background.RemoveAll(x => string.Equals(x, id, StringComparison.OrdinalIgnoreCase)) > 0) Settings.Save();
                if (string.Equals(currentId, id, StringComparison.OrdinalIgnoreCase)) { currentId = null; running = null; image = null; if (alert == null) Link.Clear(); }
            }
            Sync();
            Raise();
        }

        public void SetFolder(string folder)
        {
            lock (gate) Settings.Background.Clear();        // allowed for the old folder's faces, not for others with the same name
            Settings.FacesFolder = folder; Settings.Save();
            Store.SetRoot(Settings.Folder);
            Sync();             // a script from the old folder must not keep running
            Raise();
        }

        public void SetAddress(string address)
        {
            Settings.PixooAddress = PixooLink.Clean(address); Settings.Save();
            Link.SetAddress(Settings.PixooAddress);
        }

        /// <summary>After the PC wakes up.</summary>
        public void WakeUp()
        {
            NightCheck(false); Link.Poke();
            lock (gate) foreach (var l in live.Values) l.Runner.RunNow();
        }

        /// <summary>Makes what is running match what the owner chose and what is in the folder now.</summary>
        void Sync()
        {
            lock (gate)
            {
                if (disposed) return;
                var f = currentId == null ? null : Usable(currentId);

                // scripts that should run: the face that is on, and the background ones
                var want = new Dictionary<string, Face>(StringComparer.OrdinalIgnoreCase);
                if (f != null && f.IsScript) want[f.Id] = f;
                foreach (var id in Settings.Background) { var b = Usable(id); if (b != null && b.IsScript) want[b.Id] = b; }
                foreach (var l in live.Values.ToList())
                {
                    Face w;
                    if (want.TryGetValue(l.Face.Id, out w) && ReferenceEquals(w, l.Face)) continue;
                    live.Remove(l.Face.Id); l.Runner.Stop();
                }
                foreach (var w in want.Values) if (!live.ContainsKey(w.Id)) StartScript(w);

                if (ReferenceEquals(f, running)) return;
                running = f;
                if (f == null) return;                  // the last picture stays on; it comes back by itself
                Log.Write("Face: " + f.Id);
                Put(f.IsScript ? live[f.Id].Image ?? Recent(f.Id) : f.Picture, false);
            }
        }

        Face Usable(string id) { var f = held.Contains(id) ? null : Store.Get(id); return f == null || f.Problem != null ? null : f; }

        void StartScript(Face f)    // under gate
        {
            var l = new Live { Face = f };
            string folder = OutputFolder(f.Id);
            var r = l.Runner = new ScriptRunner(f.Script, f.Folder, Path.Combine(folder, "face.png"), f.Every);
            r.Alerts = Path.Combine(folder, "Alerts");
            r.Keys = Keys.For(f.Id, f.Keys);
            r.Settings = Choices.For(f.Id, f.Settings);
            Func<bool> mine = delegate { Live now; return live.TryGetValue(f.Id, out now) && now == l; };
            r.OnPicture = delegate(FaceImage i)
            {
                lock (gate)
                {
                    if (!mine() || i.SameAs(l.Image)) return;
                    bool first = l.Image == null; l.Image = i;
                    if (ReferenceEquals(running, f)) Put(i, !first);       // a face's first picture never waits
                }
                try { i.SavePng(LastPicture(f.Id)); } catch (Exception e) { Log.Write("Preview not kept: " + e.Message); }
                Raise();
            };
            r.OnAlert = delegate(FaceImage i) { Take(l, i); };
            r.OnReported = delegate(string t) { lock (gate) { if (!mine() || l.Reported == t) return; l.Reported = t; } Raise(); };
            r.OnTrouble = delegate(string t) { lock (gate) { if (!mine() || l.Trouble == t) return; l.Trouble = t; } Raise(); };
            live[f.Id] = l;
            var missing = f.Keys.Where(k => !r.Keys.ContainsKey(k)).ToList();
            if (!FaceStore.IsInside(Store.Root, f.Script)) l.Trouble = "The script must be inside the Faces folder.";
            else if (missing.Count > 0) l.Trouble = "This face needs " + string.Join(" and ", missing.Select(k => f.KeyLabels.ContainsKey(k) ? f.KeyLabels[k] : k)) + ". Choose Set up on its card.";
            else r.Start();
        }

        string OutputFolder(string id)
        {
            using (var sha = SHA1.Create())     // folder names can hold characters or lengths that a second path cannot
                return Path.Combine(data, "Output", BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(id.ToLowerInvariant())), 0, 8).Replace("-", ""));
        }

        public string LastPicture(string id) { return Path.Combine(OutputFolder(id), "last.png"); }

        /// <summary>What the face showed a moment ago, so switching to it is quick while its script starts. Null when that is too old.</summary>
        FaceImage Recent(string id)
        {
            try { var p = new FileInfo(LastPicture(id)); return p.Exists && DateTime.UtcNow - p.LastWriteTimeUtc < TimeSpan.FromMinutes(RecentMinutes) ? FaceImage.Load(p.FullName) : null; }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
            catch (InvalidDataException) { return null; }
        }
        public static double RecentMinutes = 10;

        /// <summary>For the grid: a script's most recent picture, else its preview.</summary>
        public FaceImage PreviewOf(Face f)
        {
            if (f.IsScript)
            {
                lock (gate) { Live l; if (live.TryGetValue(f.Id, out l) && l.Image != null) return l.Image; }
                try { if (File.Exists(LastPicture(f.Id))) return FaceImage.Load(LastPicture(f.Id)); }
                catch (IOException) { }
                catch (InvalidDataException) { }
            }
            return f.Preview;
        }

        public void Dispose()
        {
            lock (gate) { if (disposed) return; disposed = true; EndAlert(); alertTimer.Dispose(); foreach (var l in live.Values) l.Runner.Stop(); live.Clear(); if (night != null) night.Dispose(); }
            Store.Dispose(); Link.Dispose();
        }
    }
}
