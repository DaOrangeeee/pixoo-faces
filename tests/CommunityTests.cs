// Logging in, sharing, approving, reporting and banning against the stand-in server. Nothing here reaches the internet.
using System; using System.Collections.Generic; using System.Diagnostics; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Linq; using System.Net; using System.Net.Sockets; using System.Text; using System.Threading; using PixooFaces;
static class CommunityTests {
    static void Check(string what, bool ok) { if (!ok) throw new Exception("wrong: " + what); }
    static string Fails(string what, Action a) { try { a(); } catch (GalleryException e) { Check(what + " has a plain message: " + e.Message, e.Message.Length > 15 && !e.Message.Contains("Exception")); return e.Message; } throw new Exception("was accepted: " + what); }
    static string dir;
    static string Data(string who) { string d = dir + "\\" + who; Directory.CreateDirectory(d); return d; }
    static void Browser(string url) { ThreadPool.QueueUserWorkItem(delegate { try { using (WebRequest.Create(url).GetResponse()) { } } catch (WebException) { } }); }
    static Community In(FakeCommunity s, string with, string folder = null) { var c = new Community(Data(folder ?? with), s.Url); c.LogIn(with, Browser, () => false); return c; }
    static byte[] Png(Color c) { using (var b = new Bitmap(64, 64)) using (var m = new MemoryStream()) { using (var g = Graphics.FromImage(b)) g.Clear(c); b.Save(m, ImageFormat.Png); return m.ToArray(); } }
    static string Zip(string name, string script = null) {
        string f = dir + "\\src-" + Guid.NewGuid().ToString("N"); Directory.CreateDirectory(f + "\\it"); File.WriteAllBytes(f + "\\it\\p.png", Png(Color.Red));
        File.WriteAllText(f + "\\it\\face.json", script == null ? "{\"name\":\"x\",\"picture\":\"p.png\"}" : "{\"name\":\"x\",\"script\":\"run.ps1\",\"preview\":\"p.png\",\"keys\":[{\"name\":\"CITY_KEY\",\"label\":\"City key\"}]}"); if (script != null) File.WriteAllText(f + "\\it\\run.ps1", script);
        using (var st = new FaceStore()) { st.Start(f); var t = Stopwatch.StartNew(); while (st.Get("it") == null && t.ElapsedMilliseconds < 8000) Thread.Sleep(30); return ShareFace.MakeZip(st.Get("it"), name, "A test", "Art", "Ann", dir + "\\out"); } }

    static void Login() { using (var s = new FakeCommunity()) {
        var c = In(s, "google"); Check("logged in", c.LoggedIn && c.Provider == "google"); var me = c.Me(); Check("nobody special, no name", me.Nickname == "" && !me.Owner && !me.Banned); c.SetNickname("Ann \u2603"); Check("nickname", c.Me().Nickname == "Ann \u2603");
        string kept = File.ReadAllText(Data("google") + "\\account.json"); Check("the login is not readable in the file", s.Refresh.Keys.All(r => !kept.Contains("\"" + r + "\"")) && !kept.Contains(Convert.ToBase64String(Encoding.UTF8.GetBytes(s.Refresh.Keys.First()))));
        var again = new Community(Data("google"), s.Url); Check("still logged in after a restart", again.LoggedIn && again.Me().Nickname == "Ann \u2603");
        s.Tokens.Clear(); Check("a stale token is renewed once", again.Me().Nickname == "Ann \u2603");
        s.Tokens.Clear(); var all = Enumerable.Range(0, 8).Select(i => { string x = null; var t = new Thread(() => { try { again.Me(); } catch (Exception e) { x = e.Message; } }); t.Start(); return new { t, get = (Func<string>)(() => x) }; }).ToList(); foreach (var a in all) a.t.Join(); Check("many at once renew without tripping", all.All(a => a.get() == null));
        s.Odd = w => w.Contains("/token") ? 503 : 0; s.Tokens.Clear(); Fails("server trouble", () => again.Me()); Check("server trouble does not log out", again.LoggedIn); s.Odd = null; Check("and it recovers", again.Me() != null);
        foreach (int odd in new[] { 400, 401, 403, 429 }) { s.Odd = w => w.Contains("/token") ? odd : 0; s.Tokens.Clear(); Fails("odd " + odd, () => again.Me()); Check("stays logged in after " + odd, again.LoggedIn && File.Exists(Data("google") + "\\account.json")); s.Odd = null; Check("and works again", again.Me() != null); }
        using (var held = new FileStream(Data("google") + "\\account.json", FileMode.Open, FileAccess.Read, FileShare.None)) { new Thread(() => { Thread.Sleep(500); held.Close(); }).Start(); again = new Community(Data("google"), s.Url); Check("a login file that is busy at the start", again.LoggedIn && again.Me() != null); }
        for (int i = 0; i < 6; i++) { s.Tokens.Clear(); again = new Community(Data("google"), s.Url); Check("still logged in after start " + i, again.LoggedIn && again.Me() != null); }
        s.Tokens.Clear(); s.Refresh.Clear(); Check("an ended login says so", Fails("ended", () => again.Me()).Contains("Log in again") && !again.LoggedIn && !File.Exists(Data("google") + "\\account.json"));
        c = In(s, "google"); c.LogOut(); Check("logged out", !c.LoggedIn && !File.Exists(Data("google") + "\\account.json") && s.Refresh.Count == 0); Fails("not logged in", () => c.Me());
        s.SayNo = true; Check("said no", Fails("no", () => c.LogIn("google", Browser, () => false)).Contains("The person said no")); s.SayNo = false;
        bool stop = false; new Thread(() => { Thread.Sleep(400); stop = true; }).Start(); var w1 = Stopwatch.StartNew(); Fails("cancel", () => c.LogIn("google", u => { }, () => stop)); Check("cancel is quick", w1.ElapsedMilliseconds < 3000);
        File.WriteAllText(Data("google") + "\\account.json", "{\"login\":\"AAAA\",\"user\":\"x\"}"); Check("a damaged file is no login", !new Community(Data("google"), s.Url).LoggedIn); File.WriteAllText(Data("google") + "\\account.json", "nonsense"); Check("nor is nonsense", !new Community(Data("google"), s.Url).LoggedIn);
    } }

    // a page or program that guesses the address must not be able to log the person in as someone else
    static void Strangers() { using (var s = new FakeCommunity()) {
        var c = new Community(Data("x"), s.Url); string back = null;
        c.LogIn("google", url => { back = Uri.UnescapeDataString(url.Split(new[] { "redirect_to=" }, StringSplitOptions.None)[1].Split('&')[0]); var u = new Uri(back);
            ThreadPool.QueueUserWorkItem(delegate {
                foreach (var bad in new[] { "GET /?code=evil HTTP/1.1\r\n\r\n", "GET /favicon.ico HTTP/1.1\r\n\r\n", "rubbish\r\n", "", "GET " + u.AbsolutePath + "x?code=evil HTTP/1.1\r\n\r\n", "POST " + u.AbsolutePath + "?code=evil HTTP/1.1\r\n\r\n", new string('A', 20000) })
                    try { using (var t = new TcpClient("127.0.0.1", u.Port)) { var b = Encoding.ASCII.GetBytes(bad); t.GetStream().Write(b, 0, b.Length); if (bad == "") continue; t.ReceiveTimeout = 7000; var r = new byte[100]; t.GetStream().Read(r, 0, 100); } } catch (IOException) { } catch (SocketException) { }
                Browser(url); }); }, () => false);
        Check("only the real answer counted", c.LoggedIn && !s.Asked.Contains("evil")); bool open = true; try { using (new TcpClient("127.0.0.1", new Uri(back).Port)) { } } catch (SocketException) { open = false; } Check("the address is closed afterwards", !open);
        Check("a wrong code is refused", Fails("wrong code", () => c.LogIn("google", u => Browser(Uri.UnescapeDataString(u.Split(new[] { "redirect_to=" }, StringSplitOptions.None)[1].Split('&')[0]) + "?code=wrong"), () => false)).Length > 0);
        Check("another address than this PC is not a test server", !new Community(Data("y"), "http://example.com").Testing);
    } }

    static void Sharing() { using (var s = new FakeCommunity()) {
        var ann = In(s, "google"); var ben = In(s, "discord"); var own = In(s, "github"); Check("owner", own.Me().Owner);
        ann.SetNickname("Ann"); ann.Send(Zip("Red one")); ann.Send(Zip("Live one", "Write-Output 'hi' # https://example.com/x"));
        Check("waiting", ann.MyFaces().Count == 2 && ann.MyFaces().All(f => f.Status == "waiting") && ben.MyFaces().Count == 0 && ben.Approved().Count == 0 && own.WaitingCount() == 2);
        var q = own.ForOwner("waiting"); var live = q.Single(f => f.Kind == "script"); Check("who and what", live.Sender == "Ann" && live.Name == "Live one" && live.Sent > DateTime.Now.AddHours(-1));
        var zip = own.Zip(live); var files = GalleryRules.ReadZip(new MemoryStream(zip)); Check("nothing wrong with it", Community.Problem(live, files) == null); Check("the check points at the address", GalleryRules.Review(files).Any(r => r.Key.StartsWith("Web addresses") && r.Value.Contains("run.ps1, line 1")));
        Fails("a user can't approve", () => ben.Approve(live, zip)); own.Approve(live, zip); Fails("approved twice", () => own.Approve(live, zip)); Check("its waiting file is gone", s.Files.Keys.Count(k => k.StartsWith("waiting/")) == 1);
        var red = q.Single(f => f.Name == "Red one"); own.Decline(red, "Too plain"); Check("the sender reads why", ann.MyFaces().Single(f => f.Name == "Red one").Status == "declined" && ann.MyFaces().Single(f => f.Name == "Red one").Answer == "Too plain"); Check("no files left waiting", !s.Files.Keys.Any(k => k.StartsWith("waiting/")));

        // everyone gets it, without logging in
        var any = new Community(Data("anyone"), s.Url); var g = new Gallery(Data("anyone"), "http://localhost:1") { SharedFile = any.PublicFile }; string faces = Data("faces"); var list = any.Approved(); Check("in the gallery", list.Count == 1 && list[0].Name == "Live one" && list[0].Needs.SequenceEqual(new[] { "City key" }) && list[0].Author == "Ann");
        var f1 = list[0]; Check("picture", g.Preview(f1).Frames[0][0] == 255); Directory.CreateDirectory(faces + "\\live-one"); Check("goes beside a folder with that name", g.Install(f1, faces) == "live-one-2" && File.Exists(faces + "\\live-one-2\\run.ps1")); Check("installed", g.StateOf(f1, faces) == InstallState.Installed && g.StatesOf(list, faces)[f1.Id] == InstallState.Installed && Gallery.CameFromGallery(faces + "\\live-one-2")); Check("again does nothing", g.Install(f1, faces) == "live-one-2");
        string key = s.Files.Keys.Single(k => k.EndsWith(".zip")); var good = s.Files[key]; s.Files[key] = good.Take(good.Length - 1).Concat(new byte[] { 9 }).ToArray(); Directory.Delete(faces + "\\live-one-2", true); Fails("a changed file", () => g.Install(f1, faces)); Check("nothing left behind", Directory.GetDirectories(faces).Length == 1); s.Files[key] = good;
        s.Odd = w => 500; Check("list from last time", new Community(Data("anyone"), s.Url).Approved().Count == 1); s.Odd = null;

        // reports
        ben.Report(f1.Id, "Not nice"); Check("once each", Fails("again", () => ben.Report(f1.Id, "x")).Contains("already")); Check("reported", own.ForOwner("reported").Single().Reports.Single() == "Not nice"); own.ClearReports(own.ForOwner("reported")[0]); Check("cleared", own.ForOwner("reported").Count == 0 && any.Approved().Count == 1); Fails("a GitHub face", () => ben.Report("clock", "x"));

        // removing, taking back
        own.Decline(own.ForOwnerById(f1.Id), "Someone else's work"); Check("removed with its files", any.Approved().Count == 0 && s.Files.Count == 0); Fails("gone", () => g.Install(f1, Data("faces2")));
        ann.Send(Zip("Back")); var b = own.ForOwner("waiting").Single(); own.Approve(b, own.Zip(b)); Check("two public files", s.Files.Count == 2); ann.TakeBack(ann.MyFaces().Single(f => f.Name == "Back")); Check("taken back with its files", s.Files.Count == 0 && any.Approved().Count == 0);
    } }

    static void Bad() { using (var s = new FakeCommunity()) {
        var ben = In(s, "discord"); var own = In(s, "github"); ben.SetNickname("Ben");
        for (int i = 0; i < 5; i++) ben.Send(Zip("Spam " + i)); Check("the queue has a limit, in plain words", Fails("sixth", () => ben.Send(Zip("Spam 6"))) == "You already have 5 faces waiting for an answer.");
        var q = own.ForOwner("waiting"); s.Files["waiting/" + q[0].UserId + "/" + q[0].Id + ".zip"] = File.ReadAllBytes(Zip("Other")); Fails("swapped after sending", () => own.Zip(q[0]));
        q[1].Name = "Nicer name"; Check("describes itself differently", Community.Problem(q[1], GalleryRules.ReadZip(new MemoryStream(own.Zip(q[1])))) != null);
        own.Approve(q[2], own.Zip(q[2])); Fails("ban the owner", () => own.BanSender(FakeCommunity.People["github"], "x")); own.BanSender(q[2].UserId, "Spam"); Check("everything of theirs is gone", s.Files.Count == 0 && own.WaitingCount() == 0 && new Community(Data("z"), s.Url).Approved().Count == 0);
        Check("banned people hear it", ben.Me().Banned && Fails("banned", () => ben.Send(Zip("More"))).Contains("banned")); var ban = own.Bans().Single(); Check("listed", ban.Nickname == "Ben" && ban.Reason == "Spam"); own.Unban(ban.UserId); Check("back", !ben.Me().Banned && own.Bans().Count == 0); ben.Send(Zip("Sorry")); 
        s.Odd = w => w.StartsWith("POST /storage") ? 500 : 0; int n = ben.MyFaces().Count; Fails("upload fails", () => ben.Send(Zip("Half"))); Check("leaves nothing half", ben.MyFaces().Count == n); s.Odd = null;
        s.Odd = w => w.StartsWith("DELETE /storage") ? 500 : 0; Fails("files stay", () => ben.DeleteAccount()); Check("so the account does too", ben.LoggedIn); s.Odd = null;
        ben.DeleteAccount(); Check("account gone with everything", !ben.LoggedIn && s.Files.Count == 0 && !s.Faces.Any());
        var rnd = new Random(1); var big = new byte[6 << 20]; rnd.NextBytes(big); string bz = dir + "\\big.zip"; File.WriteAllBytes(bz, big); ben.LogIn("discord", Browser, () => false); Check("too large", Fails("large", () => ben.Send(bz)).Contains("5 MB"));
        s.Dispose(); Check("away", Fails("away", () => ben.Me()).Contains("could not be reached")); ben.LogOut(); Check("logging out works offline", !ben.LoggedIn);
        var none = new Community(Data("off"), "off"); Check("off", none.Approved().Count == 0 && !none.LoggedIn);
    } }

    static int Main() { dir = Path.Combine(Path.GetTempPath(), "pixoo community test " + Guid.NewGuid().ToString("N").Substring(0, 8)); Directory.CreateDirectory(dir); int bad = 0;
        foreach (var t in new Dictionary<string, Action> { { "logging in and out", Login }, { "strangers at the login address", Strangers }, { "share, approve, install, report, remove", Sharing }, { "spam, swaps, bans and failures", Bad } }) try { var w = Stopwatch.StartNew(); t.Value(); Console.WriteLine("PASS " + t.Key + " (" + w.ElapsedMilliseconds + " ms)"); } catch (Exception e) { bad++; Console.WriteLine("FAIL " + t.Key + ": " + e); }
        try { Directory.Delete(dir, true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        Console.WriteLine(bad == 0 ? "ALL PASSED" : "FAILED"); return bad; }
}
