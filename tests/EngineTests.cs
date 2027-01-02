using System; using System.Collections.Generic; using System.Diagnostics; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Linq; using System.Threading; using PixooFaces;
static class EngineTests {
    sealed class Rig : IDisposable {
        public string Dir, Faces, Data; public FakePixoo P; public Controller C; public Settings S;
        public Rig(FakePixoo p = null) { Dir = Path.Combine(Path.GetTempPath(), "pixoo test " + Guid.NewGuid().ToString("N").Substring(0, 8)); Faces = Path.Combine(Dir, "Faces"); Data = Path.Combine(Dir, "data"); Directory.CreateDirectory(Faces); Directory.CreateDirectory(Data); P = p ?? new FakePixoo(); S = Settings.Load(Data, Dir); S.PixooAddress = P.Address; }
        public Rig Go() { C = new Controller(Data, S); Quick(C.Link); C.Start(); return this; }
        public static void Quick(PixooLink l) { l.CheckEveryMs = 300; l.RetryMs = 300; l.BlipMs = 100; l.LookupEveryMs = 1000; }
        public string F(string n) { return Path.Combine(Faces, n); }
        public void Script(string face, string json, string ps) { Directory.CreateDirectory(F(face)); File.WriteAllText(F(face) + "\\run.ps1", ps); File.WriteAllText(F(face) + "\\face.json", json); }
        public Face Ready(string id) { Until("face " + id + " listed", delegate { return C.Store.Get(id) != null; }); return C.Store.Get(id); }
        public bool Shows(Color c) { var s = P.Showing; return s != null && s[0][0] == c.R && s[0][1] == c.G && s[0][2] == c.B; }
        public void Dispose() { if (C != null) C.Dispose(); P.Dispose(); Check("Pixoo commands were all valid: " + string.Join("; ", P.Errors), P.Errors.Count == 0); try { Directory.Delete(Dir, true); } catch (IOException) { } }
    }
    static void Until(string what, Func<bool> ok, int ms = 20000) { var t = Stopwatch.StartNew(); while (!ok()) { if (t.ElapsedMilliseconds > ms) throw new Exception("never happened: " + what); Thread.Sleep(20); } }
    /// <summary>The text of a file a script may be writing right now; empty while it is blocked.</summary>
    static string Calm(string path) { for (int i = 0; ; i++) try { using (var f = new StreamReader(new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))) return f.ReadToEnd(); } catch (IOException) { if (i == 40) return ""; Thread.Sleep(50); } }
    static void Check(string what, bool ok) { if (!ok) throw new Exception("wrong: " + what); }
    static void Png(string path, Color c, int size = 64) { using (var b = new Bitmap(size, size)) { using (var g = Graphics.FromImage(b)) g.Clear(c); b.Save(path, ImageFormat.Png); } }
    static bool Alive(int pid) { try { return !Process.GetProcessById(pid).HasExited; } catch (ArgumentException) { return false; } }
    const string Paint = "Add-Type -AssemblyName System.Drawing\nfunction Paint($c){$b=New-Object Drawing.Bitmap 64,64;$g=[Drawing.Graphics]::FromImage($b);$g.Clear([Drawing.Color]::FromName($c));$g.Dispose();$b.Save($env:FACE_OUTPUT);$b.Dispose()}\n";

    static void FolderChanges() { using (var r = new Rig()) {
        Png(r.F("red-one.png"), Color.Red); r.Go(); Check("name", r.Ready("red-one.png").Name == "Red one");
        r.C.ShowNow("red-one.png"); Until("red on Pixoo", () => r.Shows(Color.Red));
        Png(r.F("new.bmp"), Color.Blue); r.Ready("new.bmp");
        Png(r.F("red-one.png"), Color.Lime); Until("changed face re-sent", () => r.Shows(Color.Lime));
        File.Delete(r.F("red-one.png")); Until("removed face gone", () => r.C.Store.Get("red-one.png") == null); Until("says so", () => (r.C.FaceProblem ?? "").Contains("no longer"));
        Png(r.F("red-one.png"), Color.Red); Until("comes back by itself", () => r.Shows(Color.Red) && r.C.FaceProblem == null);
        Directory.CreateDirectory(r.F("plain folder")); File.WriteAllText(r.F("notes.txt"), "x"); Thread.Sleep(800);
        Check("only faces listed", r.C.Store.Faces.Count == 2);
        Directory.Move(r.Faces, r.Faces + "2"); Until("missing folder reported", () => (r.C.Store.Problem ?? "").Contains("missing"));
        Directory.Move(r.Faces + "2", r.Faces); Until("folder back", () => r.C.Store.Problem == null && r.C.Store.Faces.Count == 2);
    } }
    static void BrokenFaces() { using (var r = new Rig()) {
        Action<string, string> J = (n, t) => { Directory.CreateDirectory(r.F(n)); File.WriteAllText(r.F(n) + "\\face.json", t); };
        J("typo", "{\n \"name\": \"Typo\"\n \"picture\": \"a.png\"\n}"); J("none", "{\"name\":\"N\"}"); J("both", "{\"picture\":\"a\",\"script\":\"b\"}"); J("gone", "{\"name\":\"G\",\"picture\":\"nope.png\"}"); J("goneps", "{\"script\":\"nope.ps1\"}");
        J("up", "{\"script\":\"..\\\\..\\\\outside.ps1\"}"); J("abs", "{\"script\":\"C:\\\\Windows\\\\System32\\\\cmd.exe\"}"); J("every", "{\"script\":\"run.ps1\",\"every\":\"soon\"}"); File.WriteAllText(r.F("every") + "\\run.ps1", "");
        J("array", "[1]"); J("kind", "{\"script\":\"x.vbs\"}"); File.WriteAllText(r.F("kind") + "\\x.vbs", ""); J("num", "{\"name\":5,\"picture\":\"a.png\"}");
        File.WriteAllText(r.F("fake.png"), "not a picture"); File.WriteAllText(Path.Combine(r.Dir, "outside.ps1"), "");
        var outside = Path.Combine(r.Dir, "elsewhere"); Directory.CreateDirectory(outside); File.WriteAllText(outside + "\\run.ps1", ""); J("link", "{\"script\":\"sub\\\\run.ps1\"}");
        Process.Start(new ProcessStartInfo("cmd.exe", "/c mklink /J \"" + r.F("link") + "\\sub\" \"" + outside + "\"") { CreateNoWindow = true, UseShellExecute = false }).WaitForExit();
        r.Go(); Action<string, string> P = (id, has) => { var p = r.Ready(id).Problem; Check(id + " -> " + p, p != null && p.Contains(has)); };
        P("typo", "line"); P("none", "needs"); P("both", "both"); P("gone", "nope.png is missing"); P("goneps", "nope.ps1 is missing"); P("up", "inside"); P("abs", "inside"); P("every", "number of seconds"); P("array", "broken"); P("kind", ".vbs"); P("num", "text in quotes"); P("fake.png", "could not be read"); P("link", "inside");
        r.C.ShowNow("up"); Check("broken face is not shown", r.C.CurrentId == null);
        J("typo", "{\"name\":\"Fixed\",\"picture\":\"a.png\"}"); Png(r.F("typo") + "\\a.png", Color.Red); Until("fixed", () => r.C.Store.Get("typo").Problem == null && r.C.Store.Get("typo").Name == "Fixed");
        using (File.Open(r.F("typo") + "\\a.png", FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { File.WriteAllText(r.F("typo") + "\\face.json", "{\"name\":\"Fixed2\",\"picture\":\"a.png\"}"); Until("busy file", () => (r.C.Store.Get("typo").Problem ?? "").Contains("still being copied")); }
        Until("recovers", () => r.C.Store.Get("typo").Problem == null);
        r.C.Dispose(); Process.Start(new ProcessStartInfo("cmd.exe", "/c rmdir \"" + r.F("link") + "\\sub\"") { CreateNoWindow = true, UseShellExecute = false }).WaitForExit();   // only the link
    } }
    static void Switching() { using (var r = new Rig()) {
        Png(r.F("red.png"), Color.Red); string pids = Path.Combine(r.Dir, "pids.txt");
        r.Script("tick", "{\"name\":\"Tick\",\"script\":\"run.ps1\"}", Paint + "$c=Start-Process ping.exe '-t','127.0.0.1' -WindowStyle Hidden -PassThru\n\"$PID $($c.Id)\"|Out-File -Encoding ascii '" + pids + "'\nPaint Blue\nStart-Sleep 1\nPaint Lime\nwhile($true){Start-Sleep 1}");
        r.Go(); r.Ready("tick"); Thread.Sleep(700); Check("nothing ran before being picked", !File.Exists(pids));
        r.C.ShowNow("tick"); Until("first picture", () => r.Shows(Color.Blue)); Until("second picture", () => r.Shows(Color.Lime));
        var ids = Calm(pids).Trim().Split(' ').Select(int.Parse).ToArray(); Check("both running", ids.All(Alive)); Check("no window", Process.GetProcessById(ids[0]).MainWindowHandle == IntPtr.Zero);
        r.C.ShowNow("red.png"); Check("script and child ended", !ids.Any(Alive)); Until("red", () => r.Shows(Color.Red)); Thread.Sleep(700); Check("old script cannot draw", r.Shows(Color.Red));
        File.Delete(pids); r.C.ShowNow("tick"); Until("again", () => r.Shows(Color.Lime) && File.Exists(pids) && Calm(pids).Trim().Contains(" ")); ids = Calm(pids).Trim().Split(' ').Select(int.Parse).ToArray();
        r.C.Dispose(); Check("quit ends them", !ids.Any(Alive));
    } }
    static void Crashes() { using (var r = new Rig()) {
        string log = Path.Combine(r.Dir, "runs.txt");
        r.Script("bad", "{\"script\":\"run.ps1\"}", Paint + "[DateTime]::UtcNow.Ticks|Out-File -Append -Encoding ascii '" + log + "'\nif(@(Get-Content '" + log + "').Count -lt 5){throw 'the feed broke'}\nWrite-Output 'problem: no scores yet'\nPaint Red\nStart-Sleep 2\nWrite-Output 'ok'\nwhile($true){Start-Sleep 1}");
        r.Go(); r.Ready("bad"); var said = new List<string>(); r.C.Changed += () => { var m = System.Text.RegularExpressions.Regex.Match(r.C.FaceProblem ?? "", @"again in (\d+) s"); if (m.Success) lock (said) if (!said.Contains(m.Groups[1].Value)) said.Add(m.Groups[1].Value); };
        r.C.ShowNow("bad"); Until("crash reported", () => (r.C.FaceProblem ?? "").StartsWith("The script crashed: the feed broke. Trying again in "));
        Until("recovered", () => r.Shows(Color.Red), 40000); Until("problem line", () => r.C.FaceProblem == "no scores yet"); Until("ok clears it", () => r.C.FaceProblem == null);
        var t = System.Text.Encoding.ASCII.GetString(FaceImage.ReadShared(log)).Split(new[]{'\r','\n'}, StringSplitOptions.RemoveEmptyEntries).Select(long.Parse).ToArray(); var gaps = Enumerable.Range(1, 4).Select(i => (t[i] - t[i - 1]) / 10000).ToArray(); Console.WriteLine("   waits between runs (ms): " + string.Join(", ", gaps));
        // how long PowerShell takes to start varies, so check the waits themselves and that none was cut short
        Check("waits grow: " + string.Join(",", said), said.SequenceEqual(new[] { "2", "5", "15", "30" })); for (int i = 0; i < 4; i++) Check("not restarted early", gaps[i] >= int.Parse(said[i]) * ScriptRunner.UnitMs - 50);
    } }
    static void Every() { using (var r = new Rig()) {
        string n = Path.Combine(r.Dir, "n.txt");
        r.Script("ev", "{\"script\":\"run.ps1\",\"every\":5}", Paint + "'x'|Out-File -Append -Encoding ascii '" + n + "'\nif(@(Get-Content '" + n + "').Count -gt 1){Paint Blue}else{Paint Red}");
        r.Script("empty", "{\"script\":\"run.ps1\",\"every\":5}", "exit 0");
        r.S.DefaultFace = "ev"; r.Go(); Until("default starts by itself", () => r.Shows(Color.Red)); Until("runs again", () => r.Shows(Color.Blue)); int sent = r.P.Pictures; Until("more runs", () => new FileInfo(n).Length > 9); Check("same picture is not re-sent", r.P.Pictures == sent && r.C.FaceProblem == null);
        r.C.MakeDefault("empty"); Until("nothing saved", () => (r.C.FaceProblem ?? "").Contains("without saving")); Check("saved", File.ReadAllText(r.Data + "\\settings.json").Contains("\"empty\""));
    } }
    static void OffAndOn() { using (var r = new Rig()) {
        Png(r.F("red.png"), Color.Red); r.Go(); r.Ready("red.png"); r.C.ShowNow("red.png"); Until("shown", () => r.Shows(Color.Red)); Until("two checks", () => r.P.Count("Channel/GetIndex") > 2);
        int sent = r.P.Pictures; Check("not re-sent while fine", sent == 1); r.P.GoOffline(); Until("reported", () => r.C.Link.State == LinkState.Missing); Check("plain", r.C.Link.Message.Contains(r.P.Address));
        r.P.GoOnline(); Until("sent again", () => r.Shows(Color.Red)); Check("connected", r.C.Link.State == LinkState.Connected);
        r.P.RefuseNext = 3; r.C.ShowNow("red.png"); Until("refusal", () => r.C.Link.Refused.Contains("accept")); Until("recovers", () => r.C.Link.UpToDate && r.C.Link.Refused == "");
        r.C.Link.SetBrightness(35); r.C.Link.SetScreen(false); Until("controls", () => r.P.Brightness == 35 && r.P.Screen == 0);
    } }
    static void Gifs() { using (var r = new Rig()) {
        var gif = Directory.GetFiles(Environment.GetEnvironmentVariable("GIFS"), "fireplace.gif").OrderBy(x => x).First(); File.Copy(gif, r.F("g.gif")); Png(r.F("red.png"), Color.Red); r.P.FrameDelayMs = 60;
        r.Go(); var f = r.Ready("g.gif"); r.Ready("red.png"); r.C.ShowNow("g.gif"); Until("gif", () => r.P.Showing != null); Check("frames", r.P.Showing.Length == 24 && r.P.ShowingSpeed == f.Picture.SpeedMs);
        Check("pixels", r.P.Showing.Zip(f.Picture.Frames, (a, b) => a.SequenceEqual(b)).All(x => x)); Check("it moves", !r.P.Showing[0].SequenceEqual(r.P.Showing[8]));
        r.C.ShowNow("g.gif"); Thread.Sleep(300); r.C.ShowNow("red.png"); Until("switch interrupts a GIF", () => r.Shows(Color.Red)); int n = r.P.Count("Draw/SendHttpGif"); Check("not all frames were sent", n < 48);
        r.C.ShowNow("g.gif"); Thread.Sleep(300); r.P.GoOffline(); Until("off", () => r.C.Link.State == LinkState.Missing); r.P.GoOnline(); Until("whole GIF after a cut in the middle", () => r.P.Showing != null && r.P.Showing.Length == 24);
    } }
    static void Finding() {
        using (var p = new FakePixoo()) { var l = new PixooLink(); Rig.Quick(l); l.LookupUrl = p.LookupUrl; string seen = ""; l.Found += a => seen = a; l.Start("", p.Address); Until("last known address", () => seen == p.Address); Check("no lookup needed", p.Lookups == 0); Until("reads brightness", () => l.Brightness == 80); l.Dispose(); }
        using (var p = new FakePixoo("/post")) { var l = new PixooLink(); Rig.Quick(l); l.LookupUrl = p.LookupUrl; l.Start("", ""); Until("asks Divoom", () => p.Lookups > 0); l.SetAddress("http://" + p.Address + "/"); Until("typed address, older Pixoo", () => l.State == LinkState.Connected); l.Dispose(); }
    }
    static void Blocked() { using (var r = new Rig()) {
        r.Script("s", "{\"script\":\"run.ps1\",\"settings\":[{\"name\":\"TINT\",\"label\":\"Tint\",\"type\":\"choice\",\"default\":\"Red\",\"options\":[{\"value\":\"Red\",\"label\":\"R\"},{\"value\":\"Blue\",\"label\":\"B\"},{\"value\":\"Lime\",\"label\":\"L\"}]}]}", Paint + "Paint $env:FACE_SET_TINT\nwhile($true){Start-Sleep 1}"); r.Go(); var f = r.Ready("s"); Check("fine: " + f.Problem, f.Problem == null);
        Func<string, Dictionary<string, string>> T = v => new Dictionary<string, string> { { "TINT", v } }; string file = Path.Combine(r.Data, "face-settings.json"); Func<string> kept = () => new SettingStore(file).For("s", f.Settings)["TINT"];
        Check("saved", r.C.SetUp("s", null, T("Red"))); r.C.ShowNow("s"); Until("red", () => r.Shows(Color.Red));
        // another program holds the file for a moment, like a virus scanner does
        var held = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.Read); var let = new Thread(() => { Thread.Sleep(600); held.Close(); }); let.Start(); var t = Stopwatch.StartNew();
        Check("saved after waiting", r.C.SetUp("s", null, T("Blue"))); Check("it did wait", t.ElapsedMilliseconds > 400); let.Join(); Check("on disk", kept() == "Blue"); Until("blue", () => r.Shows(Color.Blue));
        // and here it never lets go
        using (new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.Read)) { Check("says it is not saved", !r.C.SetUp("s", null, T("Lime"))); Until("used all the same", () => r.Shows(Color.Lime)); }
        Check("old file is whole", kept() == "Blue"); Check("saved next time", r.C.SetUp("s", null, T("Lime")) && kept() == "Lime"); Check("nothing left behind", Directory.GetFiles(r.Data, "*.new").Length == 0);
        string s = Path.Combine(r.Data, "settings.json"); r.S.ColorDark = 3; r.S.Save(); held = new FileStream(s, FileMode.Open, FileAccess.Read, FileShare.Read); let = new Thread(() => { Thread.Sleep(500); held.Close(); }); let.Start(); r.S.ColorDark = 4; Check("settings wait too", r.S.Save()); let.Join(); Check("settings kept", Settings.Load(r.Data, r.Dir).ColorDark == 4);
    } }
    static void Quick2() { using (var r = new Rig()) {
        // a slow script: its last picture is there at once when the owner comes back to it, unless that is old
        r.Script("slow", "{\"script\":\"run.ps1\"}", Paint + "if(Test-Path '" + Path.Combine(r.Dir, "wait") + "'){Start-Sleep 5}\nPaint Blue\nwhile($true){Start-Sleep 1}"); Png(r.F("red.png"), Color.Red); r.Go(); r.Ready("slow"); r.Ready("red.png"); r.C.ShowNow("slow"); Until("blue", () => r.Shows(Color.Blue)); Until("kept", () => File.Exists(r.C.LastPicture("slow"))); File.WriteAllText(Path.Combine(r.Dir, "wait"), "");
        r.C.ShowNow("red.png"); Until("red", () => r.Shows(Color.Red)); var t = Stopwatch.StartNew(); r.C.ShowNow("slow"); Until("blue again", () => r.Shows(Color.Blue)); Check("at once, not " + t.ElapsedMilliseconds, t.ElapsedMilliseconds < 2500);
        r.C.ShowNow("red.png"); Until("red again", () => r.Shows(Color.Red)); File.SetLastWriteTimeUtc(r.C.LastPicture("slow"), DateTime.UtcNow.AddHours(-1)); r.C.ShowNow("slow"); Thread.Sleep(1500); Check("an old picture is not shown", r.Shows(Color.Red)); Until("then the new one", () => r.Shows(Color.Blue));
    } }
    static void Busy() { using (var r = new Rig()) {
        // a script that draws all the time, like a very busy chat: 300 pictures in about 15 seconds
        string paint = "Add-Type -AssemblyName System.Drawing\n$n=0\nwhile($true){$n++;$b=New-Object Drawing.Bitmap 64,64;$g=[Drawing.Graphics]::FromImage($b);$g.Clear([Drawing.Color]::FromArgb(($n%250+1),0,9));$g.Dispose();$b.Save($env:FACE_OUTPUT);$b.Dispose();Set-Content '" + Path.Combine(r.Dir, "n.txt") + "' $n;Start-Sleep -Milliseconds 40}";
        r.Script("busy", "{\"script\":\"run.ps1\"}", paint); Png(r.F("red.png"), Color.Red); r.C = new Controller(r.Data, r.S); Rig.Quick(r.C.Link); r.C.Link.MostAtOnce = 5; r.C.Link.OneMoreEveryMs = 1000; r.C.Start(); r.Ready("busy"); r.Ready("red.png");
        r.C.ShowNow("busy"); Until("first picture", () => r.P.Pictures > 0); Until("the store is used up", () => r.P.Pictures >= 5); int a = r.P.Pictures; var t = Stopwatch.StartNew(); Thread.Sleep(6000); double each = t.Elapsed.TotalSeconds / Math.Max(1, r.P.Pictures - a); Check("about one a second, not " + each.ToString("0.00"), each > 0.8 && each < 1.7);
        Check("the newest one", r.P.Showing != null && r.P.Showing[0][2] == 9); int slow = r.P.Pictures; t.Restart(); r.C.ShowNow("red.png"); Until("what the owner picks does not wait", () => r.Shows(Color.Red)); Check("at once: " + t.ElapsedMilliseconds, t.ElapsedMilliseconds < 700);
        Thread.Sleep(3500); int b = r.P.Pictures; r.C.ShowNow("busy"); Until("it filled up again", () => r.P.Pictures >= b + 3); r.C.TryOut(ScreenColor.CheckPicture()); Until("the maker and tests go first", () => r.P.Showing != null && r.P.Showing[0][2] == 255); r.C.TryOut(null);
        r.P.GoOffline(); Until("off", () => r.C.Link.State == LinkState.Missing); r.P.GoOnline(); Until("on again", () => r.P.Showing != null);
    } }
    static void ScreenColors() { using (var r = new Rig()) {
        Png(r.F("white.png"), Color.White); r.Script("s", "{\"script\":\"run.ps1\"}", Paint + "Paint White\nwhile($true){Start-Sleep 1}"); r.Go(); Check("off at first", r.S.Color.IsOff); r.Ready("white.png"); r.Ready("s"); r.C.ShowNow("white.png"); Until("plain white", () => r.Shows(Color.White));
        var four = Color.FromArgb(255, 209, 150); r.C.Link.Color = ScreenColor.FromNumber(4); Until("corrected at once", () => r.Shows(four)); Check("the app's own picture stays white", r.C.Image.Frames[0][2] == 255);
        var nine = Enumerable.Range(0, 9).Select(n => ScreenColor.From(n - 1, 0)).ToArray(); Check("the second box is plain white", nine[1].IsOff && nine[0].Red < 95 && nine[0].Blue == 100 && nine[8].Blue < 45 && nine[8].Red == 100); Check("tint", ScreenColor.From(3, -5).Green < ScreenColor.From(3, 0).Green && ScreenColor.From(0, 8).Green == 100 && ScreenColor.From(0, 8).Red < 100);
        r.C.TryOut(ScreenColor.Boxes(nine)); Until("the boxes are sent as they are", () => { var s = r.P.Showing; int i = (1 * 64 + 22) * 3, k = (43 * 64 + 43) * 3; return s != null && s[0][0] == 0 && s[0][i] == 255 && s[0][i + 2] == 255 && s[0][k] == 255 && s[0][k + 2] < 115; });
        r.C.TryOut(null); Until("the face is back, corrected", () => r.Shows(four)); r.C.ShowNow("s"); Thread.Sleep(300); Until("live faces too", () => r.C.ScriptProcessId > 0 && r.C.Image != null && r.Shows(four));
        r.C.Link.Color = ScreenColor.Off; Until("off again", () => r.Shows(Color.White)); r.S.Color = new ScreenColor(100, 84, 61, 12); r.S.Save(); var again = Settings.Load(r.Data, r.Dir).Color; Check("remembered", again.Same(new ScreenColor(100, 84, 61, 12)));
        Func<string, ScreenColor> From = json => { File.WriteAllText(r.Data + "\\settings.json", json); return Settings.Load(r.Data, r.Dir).Color; };
        Check("the number from 1.5 still counts", From("{\"ScreenColor\":4}").Same(ScreenColor.FromNumber(4)) && ScreenColor.FromNumber(4).Blue == 59); Check("nonsense is ignored", From("{\"ScreenColor\":99}").IsOff && From("{}").IsOff && From("{\"ColorRed\":900,\"ColorGreen\":-4,\"ColorBlue\":50}").IsOff); Check("turned off stays off", From("{\"ScreenColor\":4,\"ColorRed\":100,\"ColorGreen\":100,\"ColorBlue\":100}").IsOff);
        var c = new ScreenColor(100, 60, 30, -60).Correct(new byte[] { 1, 1, 1, 0, 0, 0, 255, 255, 255 }); Check("dark dots stay on, black stays black", c[2] == 1 && c[5] == 0 && c[6] == 255 && c[8] == 76); Check("dark parts get lighter", new ScreenColor(100, 100, 100, 40).Correct(new byte[] { 40, 40, 40 })[0] > 60);
    } }
    static void FolderSwitchAndLetGo() { using (var r = new Rig()) {
        Png(r.F("red.png"), Color.Red); r.Script("s", "{\"script\":\"run.ps1\"}", Paint + "Paint Blue\nwhile($true){Start-Sleep 1}"); r.Go(); r.Ready("s"); r.C.ShowNow("s"); Until("script", () => r.Shows(Color.Blue)); int pid = r.C.ScriptProcessId; Check("runs", Alive(pid));
        string other = Path.Combine(r.Dir, "Empty"); Directory.CreateDirectory(other); r.C.SetFolder(other); Check("old script ended with its folder", !Alive(pid)); r.C.SetFolder(r.Faces); Until("back", () => r.C.Store.Get("red.png") != null);
        r.C.MakeDefault("red.png"); Until("red", () => r.Shows(Color.Red)); r.C.LetGo("red.png"); Check("default cleared", r.S.DefaultFace == "" && r.C.CurrentId == null);
        r.P.GoOffline(); Until("off", () => r.C.Link.State == LinkState.Missing); r.P.GoOnline(); r.C.Link.CheckNow(); Until("on", () => r.C.Link.State == LinkState.Connected); Thread.Sleep(700); Check("a removed face is not sent again", r.P.Showing == null);
    } }
    static void Night() {
        Check("range", Controller.InNight(0, 1380, 420) && Controller.InNight(1380, 1380, 420) && !Controller.InNight(420, 1380, 420) && Controller.InNight(780, 720, 840) && !Controller.InNight(600, 720, 840));
        using (var r = new Rig()) { var now = new DateTime(2026, 1, 1, 22, 0, 0); r.S.NightOff = true; r.C = new Controller(r.Data, r.S) { Clock = () => now }; Rig.Quick(r.C.Link); r.C.Start();
            Until("connected", () => r.C.Link.State == LinkState.Connected); Thread.Sleep(900); Check("still on", r.P.Screen == 1); now = now.AddHours(2); Until("off at night", () => r.P.Screen == 0);
            r.C.SetScreen(true); Until("by hand", () => r.P.Screen == 1); Thread.Sleep(700); r.P.GoOffline(); Until("gone", () => r.C.Link.State == LinkState.Missing); r.P.GoOnline(); Until("again", () => r.C.Link.State == LinkState.Connected); Thread.Sleep(600); Check("by hand holds", r.P.Screen == 1);
            now = now.AddHours(8); Thread.Sleep(500); now = now.AddHours(15); Until("off the next night", () => r.P.Screen == 0); r.C.Dispose();
            now = now.AddHours(9); r.C = new Controller(r.Data, Settings.Load(r.Data, r.Dir)) { Clock = () => now }; Rig.Quick(r.C.Link); r.C.Start(); Until("on again after a restart in the morning", () => r.P.Screen == 1); }
    }
    const string Say = "function Alert($c){$k=$env:FACE_OUTPUT;$env:FACE_OUTPUT=$env:FACE_ALERTS+'\\'+[guid]::NewGuid()+'.png';Paint $c;$env:FACE_OUTPUT=$k}\n";
    static void Background() { using (var r = new Rig()) {
        string go = Path.Combine(r.Dir, "go.txt"); Png(r.F("red.png"), Color.Red);
        r.Script("chat", "{\"name\":\"Chat\",\"script\":\"run.ps1\",\"alertSeconds\":2}", Paint + Say + "Paint Blue\n$n=0\nwhile($true){Start-Sleep -Milliseconds 50; if(Test-Path '" + go + "'){Remove-Item '" + go + "'; Alert Lime; Start-Sleep -Milliseconds 30; Alert Yellow}}");
        r.Go(); r.Ready("chat"); r.C.ShowNow("red.png"); Until("red", () => r.Shows(Color.Red)); Thread.Sleep(500); Check("not running before it is allowed", r.C.ProcessOf("chat") == 0);
        r.C.SetBackground("chat", true); Until("runs in the background", () => r.C.ProcessOf("chat") != 0 && r.C.PreviewOf(r.C.Store.Get("chat")) != null); int pid = r.C.ProcessOf("chat"); Thread.Sleep(500); Check("its own picture stays off", r.Shows(Color.Red));
        var t = Stopwatch.StartNew(); File.WriteAllText(go, ""); Until("alert", () => r.Shows(Color.Lime)); Console.WriteLine("   alert on the stand-in after " + t.ElapsedMilliseconds + " ms"); Check("says from whom", r.C.AlertFrom == "Chat"); Until("second alert waits its turn", () => r.Shows(Color.Yellow)); long both = t.ElapsedMilliseconds; Check("first one stayed 2 seconds: " + both, both > 1900);
        Until("face comes back", () => r.Shows(Color.Red) && r.C.AlertFrom == null); Check("same script all along", r.C.ProcessOf("chat") == pid);
        File.WriteAllText(go, ""); Until("alert again", () => r.Shows(Color.Lime)); Thread.Sleep(700); Check("both alerts have come in", r.C.AlertFrom == "Chat"); r.C.ShowNow("chat"); Until("picking a face beats alerts", () => r.Shows(Color.Blue)); Check("not restarted when picked", r.C.ProcessOf("chat") == pid); Thread.Sleep(600); Check("stays", r.Shows(Color.Blue));
        r.C.ShowNow("red.png"); Until("red again", () => r.Shows(Color.Red)); Check("keeps running after a switch", Alive(pid));
        r.C.SetScreen(false); Until("screen off", () => r.P.Screen == 0); int sent = r.P.Pictures; File.WriteAllText(go, ""); Thread.Sleep(1200); Check("no alerts while the screen is off", r.P.Pictures == sent && r.P.Screen == 0); r.C.SetScreen(true); Thread.Sleep(600); Check("and not later either", r.P.Pictures == sent);
        File.WriteAllText(go, ""); Until("alert", () => r.Shows(Color.Lime)); r.P.GoOffline(); Until("off", () => r.C.Link.State == LinkState.Missing); r.P.GoOnline(); Until("the face, not the old alert, comes back", () => r.Shows(Color.Red)); Thread.Sleep(600); Check("stays red", r.Shows(Color.Red));
        var again = Settings.Load(r.Data, r.Dir); Check("remembered", again.Background.Count == 1); r.C.SetBackground("chat", false); Check("switching it off ends it", !Alive(pid));
        r.C.SetBackground("chat", true); Until("on", () => r.C.ProcessOf("chat") != 0); pid = r.C.ProcessOf("chat"); string other = Path.Combine(r.Dir, "Other"); Directory.CreateDirectory(other); r.C.SetFolder(other); Check("another folder: ended and no longer allowed", !Alive(pid) && !r.C.InBackground("chat"));
    } }
    static void PrivateKeys() { using (var r = new Rig()) {
        r.Script("k", "{\"name\":\"K\",\"script\":\"run.ps1\",\"keys\":[\"TEST_TOKEN\"]}", Paint + "if($env:TEST_TOKEN -eq 'made-up-123'){Paint Lime}else{Paint Red}\nWrite-Output \"problem: bad login $env:TEST_TOKEN\"\nwhile($true){Start-Sleep 1}");
        r.Script("n", "{\"name\":\"N\",\"script\":\"run.ps1\"}", Paint + "if($env:TEST_TOKEN){Paint Red}else{Paint Blue}\nwhile($true){Start-Sleep 1}"); r.Script("bad", "{\"script\":\"run.ps1\",\"keys\":\"x\"}", ""); r.Script("path", "{\"script\":\"run.ps1\",\"keys\":[\"FACE_OUTPUT\"]}", "");
        r.Go(); r.Ready("k"); Check("bad list", r.Ready("bad").Problem.Contains("capitals") && r.Ready("path").Problem != null); r.C.ShowNow("k"); Until("asks for the key", () => (r.C.FaceProblem ?? "").Contains("needs TEST_TOKEN")); Check("does not run without it", r.C.ScriptProcessId == 0);
        r.C.SetKeys("k", new Dictionary<string, string> { { "TEST_TOKEN", "made-up-123" } }); Until("script gets it", () => r.Shows(Color.Lime)); Until("problem shown without the key", () => r.C.FaceProblem == "bad login (key)");
        Check("not readable on disk", !Directory.GetFiles(r.Data, "*", SearchOption.AllDirectories).Any(f => System.Text.Encoding.UTF8.GetString(FaceImage.ReadShared(f)).Contains("made-up-123"))); Check("kept", new KeyStore(r.Data + "\\keys.json").For("K", new[] { "TEST_TOKEN" })["TEST_TOKEN"] == "made-up-123");
        r.C.ShowNow("n"); Until("another face does not get it", () => r.Shows(Color.Blue)); r.C.SetKeys("k", new Dictionary<string, string> { { "TEST_TOKEN", "" } }); Check("deleted", r.C.Keys.For("k", new[] { "TEST_TOKEN" }).Count == 0);
    } }
    static void FaceSettings() { using (var r = new Rig()) {
        r.Script("s", "{\"name\":\"S\",\"script\":\"run.ps1\",\"category\":\"sports\",\"guide\":\"help.txt\",\"settings\":[{\"name\":\"COLOR\",\"label\":\"Color\",\"type\":\"choice\",\"options\":\"colors.json\",\"required\":true},{\"name\":\"BIG\",\"type\":\"switch\",\"default\":true},{\"name\":\"CITY\",\"type\":\"text\",\"default\":\"Rome\"}]}", Paint + "if($env:FACE_SET_COLOR){Paint $env:FACE_SET_COLOR}else{Paint Red}\nWrite-Output \"problem: $env:FACE_SET_BIG $env:FACE_SET_CITY\"\nwhile($true){Start-Sleep 1}");
        File.WriteAllText(r.F("s") + "\\help.txt", "x"); File.WriteAllText(r.F("s") + "\\colors.json", "[{\"value\":\"Blue\",\"label\":\"The blue one\"},{\"value\":\"Lime\",\"label\":\"Lime\"}]");
        Action<string, string> J = (n, t) => { r.Script(n, "{\"script\":\"run.ps1\",\"settings\":" + t + "}", ""); }; J("b1", "5"); J("b2", "[{\"name\":\"low\"}]"); J("b3", "[{\"name\":\"A\",\"type\":\"magic\"}]"); J("b4", "[{\"name\":\"A\",\"type\":\"choice\",\"options\":\"none.json\"}]"); J("b5", "[{\"name\":\"A\",\"type\":\"choice\",\"options\":\"..\\\\..\\\\x.json\"}]"); J("b6", "[{\"name\":\"A\"},{\"name\":\"A\"}]");
        r.Go(); var f = r.Ready("s"); foreach (var b in new[] { "b1", "b2", "b3", "b4", "b5", "b6" }) Check(b, r.Ready(b).Problem != null);
        Check("read", f.Problem == null && f.Category == "Sports" && f.Guide != null && f.Settings.Count == 3 && f.Settings[0].Options[0].Label == "The blue one"); Check("needs set-up", r.C.NeedsSetUp(f));
        r.C.ShowNow("s"); Until("defaults", () => r.Shows(Color.Red) && r.C.FaceProblem == "1 Rome"); r.C.SetUp("s", null, new Dictionary<string, string> { { "COLOR", "Blue" }, { "BIG", "0" }, { "CITY", "Oslo\r\nX" } });
        Until("chosen values arrive", () => r.Shows(Color.Blue) && r.C.FaceProblem == "0 Oslo  X"); Check("set up", !r.C.NeedsSetUp(f)); r.C.SetUp("s", null, new Dictionary<string, string> { { "COLOR", "Purple; evil" } }); Until("an unknown choice is not passed on", () => r.Shows(Color.Red));
        r.C.SetUp("s", null, new Dictionary<string, string> { { "COLOR", "Lime" } }); File.WriteAllText(r.F("s") + "\\colors.json", "[{\"value\":\"Lime\",\"label\":\"New name\"}]"); Until("option file changes show up", () => r.C.Store.Get("s").Settings.Count == 3 && r.C.Store.Get("s").Settings[0].Options[0].Label == "New name"); Check("kept", new SettingStore(r.Data + "\\face-settings.json").For("S", f.Settings)["COLOR"] == "Lime");
        // a choice can have a picture, but only one from the face's own folder
        Png(r.F("s") + "\\look.png", Color.Red); File.WriteAllText(r.F("s") + "\\colors.json", "[{\"value\":\"Lime\",\"label\":\"L\",\"picture\":\"look.png\"},{\"value\":\"a\",\"picture\":\"none.png\"},{\"value\":\"b\",\"picture\":\"../loose2.png\"},{\"value\":\"c\",\"picture\":\"run.ps1\"},{\"value\":\"d\",\"picture\":\"C:\\\\Windows\\\\x|.png\"},{\"value\":\"e\",\"picture\":7}]"); Png(r.F("loose2.png"), Color.Red);
        Until("pictures of choices", () => r.C.Store.Get("s").Settings.Count == 3 && r.C.Store.Get("s").Settings[0].Options.Count == 6); var looks = r.C.Store.Get("s").Settings[0].Options; Check("own picture", looks[0].Picture == r.F("s") + "\\look.png"); Check("no others", looks.Skip(1).All(o => o.Picture == null));
        Png(r.F("loose.png"), Color.Red); Check("loose pictures are art", r.Ready("loose.png").Category == "Art");
        Until("lime", () => r.Shows(Color.Lime)); var made = new FaceImage { Frames = new[] { new byte[FaceImage.FrameBytes] } }; made.Frames[0][0] = 7; r.C.TryOut(made); Until("face maker preview", () => r.P.Showing != null && r.P.Showing[0][0] == 7); Thread.Sleep(500); r.C.TryOut(null); Until("face comes back after it", () => r.Shows(Color.Lime));
    } }
    static void Buttons() { using (var r = new Rig()) {
        string sets = "\"settings\":[{\"name\":\"COLOR\",\"type\":\"text\",\"default\":\"Red\"},{\"name\":\"N\",\"type\":\"number\",\"default\":\"0\"},{\"name\":\"ON\",\"type\":\"switch\"},{\"name\":\"WHO\",\"type\":\"text\"}]", four = "\"buttons\":[{\"label\":\"Points\",\"add\":\"N\",\"by\":2},{\"label\":\"{WHO}\",\"flip\":\"ON\"},{\"label\":\"Blue\",\"set\":{\"COLOR\":\"Blue\",\"N\":\"0\"}},{\"label\":\"Hey\",\"press\":\"HEY\"}]";
        string live = Paint + "$n=0;$s='';$e=$env:FACE_SET_COLOR;Paint $e\nwhile($true){Start-Sleep -Milliseconds 100;if(Test-Path $env:FACE_LIVE){$t=[IO.File]::ReadAllText($env:FACE_LIVE);if($t -ne $s){$s=$t;$j=ConvertFrom-Json $t;Paint $j.settings.COLOR;$p=@($j.presses|%{$_.name+$_.n})-join ',';Write-Output \"problem: $PID $($j.settings.N) $($j.settings.ON) $p\"}}}";
        r.Script("live", "{\"script\":\"run.ps1\",\"live\":true," + sets + "," + four + "}", live); r.Script("old", "{\"script\":\"run.ps1\"," + sets + "," + four + "}", Paint + "Paint $env:FACE_SET_COLOR\nWrite-Output \"problem: $env:FACE_SET_N\"\nwhile($true){Start-Sleep 1}"); r.Script("often", "{\"script\":\"run.ps1\",\"every\":600,\"live\":true," + sets + "," + four + "}", Paint + "Paint $env:FACE_SET_COLOR");
        int k = 0; foreach (var b in new[] { "5", "[{\"label\":\"x\"}]", "[{\"press\":\"A\"}]", "[{\"label\":\"x\",\"press\":\"a b\"}]", "[{\"label\":\"x\",\"add\":\"COLOR\"}]", "[{\"label\":\"x\",\"flip\":\"N\"}]", "[{\"label\":\"x\",\"set\":{\"NONE\":\"1\"}}]", "[{\"label\":\"x\",\"set\":{}}]", "[{\"label\":\"x\",\"add\":\"N\",\"press\":\"A\"}]", "[{\"label\":\"x\",\"add\":\"N\",\"by\":\"many\"}]" }) r.Script("bad" + k++, "{\"script\":\"run.ps1\"," + sets + ",\"buttons\":" + b + "}", "");
        r.Go(); var f = r.Ready("live"); Check("read", f.Problem == null && f.Live && f.Buttons.Count == 4 && f.Buttons[0].By == 2); for (int i = 0; i < k; i++) Check("bad" + i, r.Ready("bad" + i).Problem != null); Check("not live", !r.Ready("old").Live);
        var v = r.C.Choices.For("live", f.Settings); Check("hidden while its word is empty", f.Buttons[1].Text(v) == null && f.Buttons[0].Text(v) == "Points"); v["WHO"] = new string('x', 90); Check("long words are cut", f.Buttons[1].Text(v).Length == 40);
        r.C.ShowNow("live"); Until("starts", () => r.Shows(Color.Red)); int pid = r.C.ScriptProcessId; Func<string> says = () => r.C.FaceProblem ?? "";
        r.C.Press("live", f.Buttons[0], 1); r.C.Press("live", f.Buttons[0], 1); r.C.Press("live", f.Buttons[0], -1); r.C.Press("live", f.Buttons[1], 1); Until("counted and switched", () => says().StartsWith(pid + " 2 1")); var w = Stopwatch.StartNew(); r.C.Press("live", f.Buttons[2], 1); Until("blue", () => r.Shows(Color.Blue)); Console.WriteLine("   press to picture: " + w.ElapsedMilliseconds + " ms");
        r.C.Press("live", f.Buttons[3], 1); r.C.Press("live", f.Buttons[3], 1); Until("presses are told once each", () => says() == pid + " 0 1 HEY1,HEY2"); Check("same script all the time", r.C.ScriptProcessId == pid); Check("kept", new SettingStore(r.Data + "\\face-settings.json").For("live", f.Settings)["COLOR"] == "Blue");
        r.C.ShowNow("old"); Until("old starts", () => r.Shows(Color.Red) && says() == "0"); pid = r.C.ScriptProcessId; var o = r.C.Store.Get("old"); r.C.Press("old", o.Buttons[0], 1); Until("a script that can't listen starts again", () => says() == "2" && r.C.ScriptProcessId != pid);
        r.C.ShowNow("often"); Until("often starts", () => r.Shows(Color.Red)); r.C.Press("often", r.C.Store.Get("often").Buttons[2], 1); Until("runs again at once", () => r.Shows(Color.Blue));
        r.C.ShowNow("live"); Until("back with what was kept", () => r.Shows(Color.Blue)); Thread.Sleep(600); Check("old presses are not told again", !says().Contains("HEY"));
    } }
    static void CleanStart() { using (var r = new Rig()) {
        r.Script("chat", "{\"script\":\"run.ps1\",\"keys\":[\"TEST_TOKEN\"]}", Paint + "Paint Lime\nwhile($true){Start-Sleep 1}"); r.Go(); r.Ready("chat"); r.C.SetKeys("chat", new Dictionary<string, string> { { "TEST_TOKEN", "old-secret" } }); r.C.SetBackground("chat", true); Until("runs", () => r.C.ProcessOf("chat") != 0);
        for (int i = 0; ; i++) try { Directory.Delete(r.F("chat"), true); break; } catch (IOException) { if (i > 40 || !Directory.Exists(r.F("chat"))) throw; Thread.Sleep(100); }      // its script stands in that folder
        Until("gone", () => r.C.Store.Get("chat") == null && r.C.ProcessOf("chat") == 0); r.C.StartClean("chat"); r.Script("chat", "{\"script\":\"run.ps1\",\"keys\":[\"TEST_TOKEN\"]}", "'ran'|Out-File '" + r.Dir + "\\ran.txt'"); r.Ready("chat"); Thread.Sleep(1500);
        Check("another face with the same name starts with nothing", !File.Exists(r.Dir + "\\ran.txt") && r.C.ProcessOf("chat") == 0 && r.C.Keys.For("chat", new[] { "TEST_TOKEN" }).Count == 0 && !r.C.InBackground("chat"));
        Png(r.F("me.png"), Color.Red); r.Ready("me.png"); r.C.MakeDefault("me.png"); Until("red", () => r.Shows(Color.Red)); File.Delete(r.F("me.png")); Png(r.F("me.bmp"), Color.Blue); r.C.Renamed("me.png", "me.bmp"); Until("default follows a renamed face", () => r.Shows(Color.Blue) && r.S.DefaultFace == "me.bmp");
        r.Script("busy", "{\"script\":\"run.ps1\"}", Paint + "Paint Lime\nwhile($true){Start-Sleep 1}"); r.Ready("busy"); r.C.SetBackground("busy", true); Until("runs", () => r.C.ProcessOf("busy") != 0); int pid = r.C.ProcessOf("busy"); r.C.Hold("busy", true); Check("held", !Alive(pid)); r.C.Hold("busy", false); Until("goes on", () => r.C.ProcessOf("busy") != 0);
    } }
    static void Pictures() {
        string d = Path.Combine(Path.GetTempPath(), "pixoo pics " + Guid.NewGuid().ToString("N")); Directory.CreateDirectory(d);
        Png(d + "\\big.png", Color.FromArgb(10, 200, 30), 640); var b = FaceImage.Load(d + "\\big.png"); Check("addresses", PixooLink.LooksLikeAddress(" http://192.168.1.50/ ") && PixooLink.LooksLikeAddress("10.0.0.7:9000") && !PixooLink.LooksLikeAddress("hello") && !PixooLink.LooksLikeAddress("192.168.1") && !PixooLink.LooksLikeAddress("300.1.1.1")); Check("exact colour", b.Frames[0][0] == 10 && b.Frames[0][1] == 200 && b.Frames[0][12287] == 30);
        using (var w = new Bitmap(200, 100)) { using (var g = Graphics.FromImage(w)) g.Clear(Color.White); w.Save(d + "\\wide.jpg", ImageFormat.Jpeg); } var j = FaceImage.Load(d + "\\wide.jpg"); Check("wide picture has black bars", j.Frames[0][0] == 0 && j.Frames[0][(32 * 64 + 32) * 3] > 250);
        Png(d + "\\s.png", Color.Red, 16); Check("small grows", FaceImage.Load(d + "\\s.png").Frames[0][0] == 255);
        Directory.Delete(d, true);
    }
    static int Main(string[] a) {
        ScriptRunner.UnitMs = 200; FaceStore.RescanMs = 1000; Controller.NightTickMs = 200;
        var all = new Dictionary<string, Action> { { "buttons", Buttons }, { "folder changes", FolderChanges }, { "broken faces", BrokenFaces }, { "switching faces and quitting", Switching }, { "crash and restart", Crashes }, { "every and default", Every }, { "Pixoo offline and back", OffAndOn }, { "screen color", ScreenColors }, { "busy faces", Busy }, { "quick switching", Quick2 }, { "blocked files", Blocked }, { "GIFs", Gifs }, { "finding the Pixoo", Finding }, { "picture sizes", Pictures }, { "folder switch and removing", FolderSwitchAndLetGo }, { "screen off at night", Night }, { "background and alerts", Background }, { "private keys", PrivateKeys }, { "face settings", FaceSettings }, { "clean start", CleanStart } };
        int bad = 0; var ts = all.Where(x => a.Length == 0 || a.Contains(x.Key)).Select(x => { var t = new Thread(() => { var s = Stopwatch.StartNew(); try { x.Value(); Console.WriteLine("PASS " + x.Key + " (" + s.ElapsedMilliseconds + " ms)"); } catch (Exception e) { Interlocked.Increment(ref bad); Console.WriteLine("FAIL " + x.Key + ": " + e.Message + (e is NullReferenceException ? e.StackTrace : "")); } }); t.Start(); return t; }).ToList(); ts.ForEach(t => t.Join());
        Console.WriteLine(bad == 0 ? "ALL PASSED" : bad + " FAILED"); return bad;
    }
}
