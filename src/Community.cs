using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    /// <summary>Who is logged in. The server decides what someone may do; this is only for showing the right buttons.</summary>
    public sealed class Account { public string Nickname; public bool Owner, Banned; }

    /// <summary>A face someone sent, with what became of it.</summary>
    public sealed class SentFace
    {
        public string Id, UserId, Name, Description, Category, Author, Kind, Status, Answer, Sha256, Sender;
        public long Size; public DateTime Sent; public List<string> Reports = new List<string>();
    }

    public sealed class Ban { public string UserId, Nickname, Reason; }

    /// <summary>
    /// Logging in and sharing faces. The server is a Supabase project whose rules are in the server folder.
    /// The key below is meant to be public: it only says which project this is. Every call can take a while and
    /// throws GalleryException with a plain message, so call it away from the window's thread.
    /// </summary>
    public sealed class Community
    {
        const string Home = "https://wtdduikvekerokkhkwaj.supabase.co", PublicKey = "sb_publishable_gxAHuGG5ssblmxUctlmWaQ_4zG-EgvO";
        const string Seen = "id,name,description,category,author,kind,zip_sha256,zip_size,needs,preview,preview_sha256,preview_size,decided_at";
        static readonly byte[] Salt = Encoding.UTF8.GetBytes("Pixoo Faces|login");

        readonly string root, file, listFile; readonly bool off;
        readonly object gate = new object();        // one refresh at a time, because each login code works only once
        string user, refresh, token, provider; DateTime until;

        /// <summary>Set when a test server is used, so tests never open the real browser.</summary>
        public readonly bool Testing;

        static Community() { ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12; }

        /// <summary>The other address is for the automated tests and only works on this PC. "off" means no server at all.</summary>
        public Community(string dataFolder, string testServer)
        {
            Uri u; off = testServer == "off";
            Testing = !off && testServer != null && Uri.TryCreate(testServer, UriKind.Absolute, out u) && u.IsLoopback && u.Scheme == "http";
            root = Testing ? testServer.TrimEnd('/') : Home;
            file = Path.Combine(dataFolder, "account.json"); listFile = Path.Combine(dataFolder, "Gallery", "shared.json");
            try
            {
                if (off || !File.Exists(file)) return;
                byte[] b = null; SafeFile.Patiently(delegate { b = File.ReadAllBytes(file); });      // a virus scanner may hold it right after an update
                var j = GalleryRules.Json(b) as Dictionary<string, object>;
                string kept = Str(j, "login");
                if (kept == "") return;
                refresh = Encoding.UTF8.GetString(ProtectedData.Unprotect(Convert.FromBase64String(kept), Salt, DataProtectionScope.CurrentUser));
                user = Str(j, "user"); provider = Str(j, "with");
            }
            catch (Exception e) { Log.Write("The saved login could not be read: " + e.GetType().Name); refresh = user = null; }     // from another PC or user, or damaged
        }

        public bool LoggedIn { get { lock (gate) return refresh != null; } }
        /// <summary>"google", "discord" or "github".</summary>
        public string Provider { get { lock (gate) return provider ?? ""; } }

        // ---------------- logging in ----------------

        /// <summary>
        /// Opens the login page in the person's own browser and waits until they are done there. The page comes back to
        /// a one-time address on this PC with a code, and only this app holds the other half that makes the code work.
        /// </summary>
        public void LogIn(string with, Action<string> openBrowser, Func<bool> cancelled)
        {
            if (off) throw new GalleryException("Logging in is off.");
            string half = Random(32), path = "/" + Random(16), challenge;
            using (var s = SHA256.Create()) challenge = Url64(s.ComputeHash(Encoding.ASCII.GetBytes(half)));
            var l = new TcpListener(IPAddress.Loopback, 0);
            try { l.Start(); } catch (SocketException e) { throw new GalleryException("Windows did not let the app wait for the login page.", e); }
            string code = null;
            try
            {
                string back = "http://127.0.0.1:" + ((IPEndPoint)l.LocalEndpoint).Port + path;
                openBrowser(root + "/auth/v1/authorize?provider=" + with + "&redirect_to=" + Uri.EscapeDataString(back) + "&code_challenge=" + challenge + "&code_challenge_method=s256");
                for (var t = Stopwatch.StartNew(); code == null; )
                {
                    if (cancelled()) throw new GalleryException("Logging in was cancelled.");
                    if (t.Elapsed.TotalMinutes > 10) throw new GalleryException("Nobody finished the login page, so the app stopped waiting. Try again.");
                    if (!l.Pending()) { Thread.Sleep(100); continue; }
                    using (var c = l.AcceptTcpClient()) code = Answer(c, path);
                }
            }
            finally { l.Stop(); }
            var j = Obj(Call("POST", "/auth/v1/token?grant_type=pkce", new Dictionary<string, object> { { "auth_code", code }, { "code_verifier", half } }, false));
            lock (gate) { provider = with; Keep(j); }
        }

        /// <summary>Reads one request from the browser. Returns the code, or null when it was something else, like a bookmark picture.</summary>
        static string Answer(TcpClient c, string path)
        {
            try
            {
                c.ReceiveTimeout = c.SendTimeout = 5000;
                var s = c.GetStream(); var sb = new StringBuilder(); int b;
                while (sb.Length < 8192 && (b = s.ReadByte()) >= 0 && b != '\n') sb.Append((char)b);
                var m = Regex.Match(sb.ToString(), @"^GET (/[^ ?]*)(?:\?([^ ]*))? HTTP/1\.[01]\r?$");
                bool mine = m.Success && m.Groups[1].Value == path;
                var q = new Dictionary<string, string>();
                foreach (var x in m.Groups[2].Value.Split('&')) { int e = x.IndexOf('='); if (e > 0) q[x.Substring(0, e)] = Uri.UnescapeDataString(x.Substring(e + 1).Replace('+', ' ')); }
                string code = null, wrong = null; if (mine) { q.TryGetValue("code", out code); if (!q.TryGetValue("error_description", out wrong)) q.TryGetValue("error", out wrong); }
                bool ok = !string.IsNullOrEmpty(code);
                string say = ok ? "You're logged in" : "That didn't work", more = ok ? "You can close this page and go back to Pixoo Faces." : "Go back to Pixoo Faces and try again.";
                var page = Encoding.UTF8.GetBytes(!mine ? "" : "<!doctype html><meta charset=utf-8><title>Pixoo Faces</title><body style='background:#101115;color:#f4f2ec;font:18px Segoe UI,sans-serif;display:grid;place-content:center;height:90vh;text-align:center'><h1 style='color:#ffc03a;margin:0'>" + say + "</h1><p>" + more + "</p>");
                var head = Encoding.ASCII.GetBytes("HTTP/1.1 " + (mine ? "200 OK" : "404 Not Found") + "\r\nContent-Type: text/html; charset=utf-8\r\nReferrer-Policy: no-referrer\r\nCache-Control: no-store\r\nContent-Length: " + page.Length + "\r\nConnection: close\r\n\r\n");
                s.Write(head, 0, head.Length); s.Write(page, 0, page.Length); s.Flush();
                // the browser may still be sending the rest of its request; closing on it would show an error page
                c.Client.Shutdown(SocketShutdown.Send); c.ReceiveTimeout = 500; try { var rest = new byte[4096]; while (s.Read(rest, 0, rest.Length) > 0) { } } catch (IOException) { }
                if (mine && !ok) throw new GalleryException("The login page said no" + (string.IsNullOrEmpty(wrong) ? "." : ": " + GalleryRules.Plain(wrong)));
                return ok ? code : null;
            }
            catch (IOException) { return null; }
            catch (SocketException) { return null; }
            catch (UriFormatException) { return null; }
        }

        void Keep(Dictionary<string, object> j)
        {
            string t = Str(j, "access_token"), r = Str(j, "refresh_token"); object u, sec; j.TryGetValue("user", out u); j.TryGetValue("expires_in", out sec);
            string id = Str(u as Dictionary<string, object>, "id");
            if (t == "" || r == "" || !GoodGuid(id)) throw new GalleryException("The login server gave an unexpected answer. Try again later.");
            token = t; refresh = r; user = id; until = DateTime.UtcNow.AddSeconds(sec is int ? (int)sec : 3600);
            Save(new Dictionary<string, object> { { "about", "Your Pixoo Faces login. Windows encrypted it for your account on this PC." }, { "with", provider }, { "user", user },
                { "login", Convert.ToBase64String(ProtectedData.Protect(Encoding.UTF8.GetBytes(r), Salt, DataProtectionScope.CurrentUser)) } });
        }

        void Save(Dictionary<string, object> j)
        {
            try { SafeFile.Write(file, GalleryRules.Write(j)); }
            catch (IOException e) { Log.Write("The login was not saved: " + e.Message); }       // it still works until the app quits
            catch (UnauthorizedAccessException e) { Log.Write("The login was not saved: " + e.Message); }
        }

        void Forget()
        {
            lock (gate)
            {
                user = refresh = token = provider = null;
                try { File.Delete(file); } catch (IOException e) { Log.Write("Login file: " + e.Message); } catch (UnauthorizedAccessException e) { Log.Write("Login file: " + e.Message); }
            }
        }

        /// <summary>Logs out on this PC even when the server can't be reached.</summary>
        public void LogOut()
        {
            try { Call("POST", "/auth/v1/logout?scope=local", null, true); } catch (GalleryException e) { Log.Write("Log out: " + e.Message); }
            Forget();
        }

        /// <summary>True only when the server says that this very login is over. Any other trouble passes, and the person stays logged in.</summary>
        static bool Ended(Refused e) { return (e.Status == 400 || e.Status == 401 || e.Status == 403) && Regex.IsMatch(e.Code + " " + e.Text, @"refresh.?token|session.?(not.?found|expired)|user.?(not.?found|banned)|user from sub claim", RegexOptions.IgnoreCase); }

        string Token(string notThis)
        {
            lock (gate)
            {
                if (refresh == null) throw new GalleryException("You are not logged in.");
                if (token != null && token != notThis && until > DateTime.UtcNow.AddMinutes(1)) return token;
                try { Keep(Obj(Call("POST", "/auth/v1/token?grant_type=refresh_token", new Dictionary<string, object> { { "refresh_token", refresh } }, false))); }
                catch (Refused e) { if (!Ended(e)) throw Plainly(e); Log.Write("Login ended: " + GalleryRules.Plain(e.Message)); Forget(); throw new GalleryException("Your login has ended. Log in again.", e); }
                return token;
            }
        }

        // ---------------- the person's own things ----------------

        public Account Me()
        {
            var j = Obj(Call("POST", "/rest/v1/rpc/my_account", new Dictionary<string, object>(), true));
            return new Account { Nickname = Str(j, "nickname"), Owner = Yes(j, "owner"), Banned = Yes(j, "banned") };
        }

        public void SetNickname(string name) { Call("PATCH", "/rest/v1/profiles?id=eq." + Mine, new Dictionary<string, object> { { "nickname", name } }, true); }

        string Mine { get { lock (gate) { if (user == null) throw new GalleryException("You are not logged in."); return user; } } }

        /// <summary>Sends a zip that ShareFace made. It waits there until an owner has looked at it.</summary>
        public void Send(string zip)
        {
            byte[] bytes;
            try { bytes = File.ReadAllBytes(zip); } catch (IOException e) { throw new GalleryException("The file could not be read: " + e.Message, e); }
            if (bytes.Length > GalleryRules.MostZip) throw new GalleryException("This face is too large to share. Zipped, it can be 5 MB at most, and it is " + (bytes.Length / 1048576.0).ToString("0.0", CultureInfo.CurrentCulture) + " MB.");
            var f = GalleryRules.Describe("face", GalleryRules.ReadZip(new MemoryStream(bytes)));
            string id = Guid.NewGuid().ToString(), me = Mine;
            Call("POST", "/rest/v1/shared_faces", new Dictionary<string, object> { { "id", id }, { "user_id", me }, { "name", f.Name }, { "description", f.Description }, { "category", f.Category }, { "author", f.Author }, { "kind", f.Kind }, { "zip_sha256", GalleryRules.Sha(bytes) }, { "zip_size", bytes.Length } }, true);
            try { Upload("waiting/" + me + "/" + id + ".zip", bytes, "application/zip", false); }
            catch (GalleryException) { try { Call("DELETE", "/rest/v1/shared_faces?id=eq." + id, null, true); } catch (GalleryException e) { Log.Write("Share: " + e.Message); } throw; }
        }

        public List<SentFace> MyFaces() { return Faces("user_id=eq." + Mine + "&order=created_at.desc&limit=100", false); }

        /// <summary>Takes a face out of the queue or the gallery, with its files. Those go first, because afterwards it is nobody's.</summary>
        public void TakeBack(SentFace f) { Clean(f, true); Call("DELETE", "/rest/v1/shared_faces?id=eq." + Good(f.Id), null, true); }

        public void DeleteAccount()
        {
            for (List<SentFace> l; (l = MyFaces()).Count > 0; ) foreach (var f in l) TakeBack(f);
            Call("POST", "/rest/v1/rpc/delete_my_account", new Dictionary<string, object>(), true);
            Forget();
        }

        public void Report(string galleryId, string why)
        {
            string id = FaceId(galleryId);
            try { Call("POST", "/rest/v1/reports", new Dictionary<string, object> { { "face_id", id }, { "user_id", Mine }, { "reason", why } }, true); }
            catch (GalleryException e) { var r = e.InnerException as Refused; if (r != null && r.Status == 409) throw new GalleryException("You already reported this face. Thank you.", e); throw; }
        }

        // ---------------- the gallery ----------------

        /// <summary>The faces that were approved, for the Get faces page. When the server is away, the list from last time.</summary>
        public List<GalleryFace> Approved()
        {
            if (off) return new List<GalleryFace>();
            byte[] b; bool fresh = false;
            try { b = Call("GET", "/rest/v1/shared_faces?status=eq.approved&order=decided_at.desc&limit=1000&select=" + Seen, null, false); fresh = true; }
            catch (GalleryException e)
            {
                Log.Write("Shared faces: " + e.Message);
                try { b = File.ReadAllBytes(listFile); } catch (IOException) { return new List<GalleryFace>(); } catch (UnauthorizedAccessException) { return new List<GalleryFace>(); }
            }
            var r = new List<GalleryFace>(); object[] rows;
            try { rows = GalleryRules.Json(b) as object[]; } catch (GalleryException e) { Log.Write("Shared faces: " + e.Message); return r; }
            foreach (var j in (rows ?? new object[0]).OfType<Dictionary<string, object>>())
                try { r.Add(Entry(j)); } catch (GalleryException e) { Log.Write("Shared face left out: " + e.Message); }
            if (fresh) try { Directory.CreateDirectory(Path.GetDirectoryName(listFile)); File.WriteAllBytes(listFile, b); } catch (IOException) { } catch (UnauthorizedAccessException) { }
            return r;
        }

        static GalleryFace Entry(Dictionary<string, object> j)
        {
            string id = Good(Str(j, "id")), kind = Str(j, "preview"), day = Str(j, "decided_at"); object needs; j.TryGetValue("needs", out needs);
            if (kind != "png" && kind != "gif") throw new GalleryException("It has no picture.");
            var f = new GalleryFace { Id = "c-" + id.Replace("-", ""), Name = Str(j, "name"), Description = Str(j, "description"), Category = Str(j, "category"), Author = Str(j, "author"), Kind = Str(j, "kind"), Revision = 1,
                Added = day.Length >= 10 ? day.Substring(0, 10) : "", Needs = (needs as object[] ?? new object[0]).Select(n => n as string).ToList(), Files = new List<GalleryFile>(), Bytes = Num(j, "zip_size"),
                Zip = new GalleryFile { Path = id + ".zip", Sha256 = Str(j, "zip_sha256"), Size = Num(j, "zip_size") }, Picture = new GalleryFile { Path = id + "." + kind, Sha256 = Str(j, "preview_sha256"), Size = Num(j, "preview_size") } };
            GalleryRules.Validate(f);
            return f;
        }

        /// <summary>A public file of an approved face, for Gallery.</summary>
        public byte[] PublicFile(string path, long most, int seconds) { return Web("GET", "/storage/v1/object/public/gallery/" + path, null, null, null, most, seconds); }

        /// <summary>From the id the gallery uses, which is also a folder-safe name, back to the server's.</summary>
        static string FaceId(string galleryId)
        {
            Guid g; if (galleryId == null || !galleryId.StartsWith("c-") || !Guid.TryParseExact(galleryId.Substring(2), "N", out g)) throw new GalleryException("This face was not shared through the app.");
            return g.ToString();
        }

        // ---------------- for owners ----------------

        public int WaitingCount() { return Rows(Call("GET", "/rest/v1/shared_faces?status=eq.waiting&select=id&limit=1000", null, true)).Count(); }

        /// <summary>which: waiting, approved or reported.</summary>
        public List<SentFace> ForOwner(string which)
        {
            var l = Faces("status=eq." + (which == "waiting" ? "waiting&order=created_at.asc" : "approved&order=decided_at.desc") + "&limit=1000", true);
            return which == "reported" ? l.Where(f => f.Reports.Count > 0).ToList() : l;
        }

        /// <summary>One face from the gallery, for its owner's buttons.</summary>
        public SentFace ForOwnerById(string galleryId)
        {
            var f = Faces("id=eq." + FaceId(galleryId), true).FirstOrDefault();
            if (f == null) throw new GalleryException("This face is gone.");
            return f;
        }

        /// <summary>The exact file that was sent. Anything else is refused.</summary>
        public byte[] Zip(SentFace f)
        {
            string id = Good(f.Id);
            var b = f.Status == "approved" ? PublicFile(id + ".zip", GalleryRules.MostZip, 120) : Send("GET", "/storage/v1/object/authenticated/waiting/" + Good(f.UserId) + "/" + id + ".zip", null, null, GalleryRules.MostZip, 120, null);
            if (GalleryRules.Sha(b) != f.Sha256) throw new GalleryException("The file is not the one that was announced. Decline it.");
            return b;
        }

        /// <summary>What keeps a sent face from being approved, or null.</summary>
        public static string Problem(SentFace f, Dictionary<string, byte[]> files)
        {
            var bad = GalleryRules.Problems(files).Concat(GalleryRules.Secrets(files)).ToList();
            if (bad.Count > 0) return string.Join("\n", bad.Take(5));
            var d = GalleryRules.Describe("face", files);
            return d.Name != f.Name || d.Description != f.Description || d.Category != f.Category || d.Author != f.Author || d.Kind != f.Kind ? "The file says something else about the face than its sender did. Decline it." : null;
        }

        /// <summary>Puts exactly the bytes that were looked at in the gallery.</summary>
        public void Approve(SentFace f, byte[] zip)
        {
            string id = Good(f.Id);
            if (GalleryRules.Sha(zip) != f.Sha256) throw new GalleryException("The file is not the one that was announced. Decline it.");
            var files = GalleryRules.ReadZip(new MemoryStream(zip)); string bad = Problem(f, files);
            if (bad != null) throw new GalleryException(bad);
            var d = GalleryRules.Describe("face", files); var shown = files[d.PreviewPath]; bool gif = d.PreviewPath.EndsWith(".gif", StringComparison.OrdinalIgnoreCase);
            if (!gif) shown = AsPng(shown);
            if (shown.Length > GalleryRules.MostPreview) throw new GalleryException("Its preview picture is larger than 1 MB.");
            Upload("gallery/" + id + ".zip", zip, "application/zip", true); Upload("gallery/" + id + (gif ? ".gif" : ".png"), shown, gif ? "image/gif" : "image/png", true);
            Call("POST", "/rest/v1/rpc/approve_face", new Dictionary<string, object> { { "face", id }, { "sha256", f.Sha256 }, { "needs", d.Needs }, { "preview", gif ? "gif" : "png" }, { "preview_sha256", GalleryRules.Sha(shown) }, { "preview_size", shown.Length } }, true);
            Remove("waiting/" + Good(f.UserId) + "/" + id + ".zip", false);
        }

        static byte[] AsPng(byte[] b)
        {
            try { using (var i = Image.FromStream(new MemoryStream(b))) using (var to = new Bitmap(i, Math.Min(256, i.Width), Math.Min(256, i.Height))) using (var m = new MemoryStream()) { if (i.RawFormat.Guid == ImageFormat.Png.Guid && i.Width <= 256 && i.Height <= 256) return b; to.Save(m, ImageFormat.Png); return m.ToArray(); } }
            catch (Exception e) { throw new GalleryException("Its preview picture could not be read.", e); }
        }

        /// <summary>Says no to a waiting face, or takes an approved one out of the gallery.</summary>
        public void Decline(SentFace f, string why)
        {
            Call("POST", "/rest/v1/rpc/decide_face", new Dictionary<string, object> { { "face", Good(f.Id) }, { "decision", f.Status == "approved" ? "removed" : "declined" }, { "message", why } }, true);
            Clean(f, false);
        }

        public void ClearReports(SentFace f) { Call("DELETE", "/rest/v1/reports?face_id=eq." + Good(f.Id), null, true); }

        /// <summary>Bans the sender and takes away everything they shared.</summary>
        public void BanSender(string userId, string why)
        {
            var theirs = Faces("user_id=eq." + Good(userId) + "&status=in.(waiting,approved)&limit=1000", false);
            Call("POST", "/rest/v1/rpc/ban_user", new Dictionary<string, object> { { "who", userId }, { "why", why } }, true);
            foreach (var f in theirs) Clean(f, false);
        }

        public void Unban(string userId) { Call("POST", "/rest/v1/rpc/unban_user", new Dictionary<string, object> { { "who", Good(userId) } }, true); }

        public List<Ban> Bans() { return Rows(Call("POST", "/rest/v1/rpc/list_bans", new Dictionary<string, object>(), true)).Select(j => new Ban { UserId = Str(j, "user_id"), Nickname = Str(j, "nickname"), Reason = Str(j, "reason") }).ToList(); }

        // ---------------- helpers ----------------

        List<SentFace> Faces(string where, bool forOwner)
        {
            // the link between the tables is named, because reports connect the same two
            var b = Call("GET", "/rest/v1/shared_faces?" + where + "&select=id,user_id,name,description,category,author,kind,status,answer,zip_sha256,zip_size,created_at" + (forOwner ? ",sender:profiles!shared_faces_user_id_fkey(nickname),reports(reason)" : ""), null, true);
            var r = new List<SentFace>();
            foreach (var j in Rows(b))
            {
                object s, rep; j.TryGetValue("sender", out s); j.TryGetValue("reports", out rep); DateTime at;
                DateTime.TryParse(Str(j, "created_at"), CultureInfo.InvariantCulture, DateTimeStyles.None, out at);
                var f = new SentFace { Id = Str(j, "id"), UserId = Str(j, "user_id"), Name = Str(j, "name"), Description = Str(j, "description"), Category = Str(j, "category"), Author = Str(j, "author"), Kind = Str(j, "kind"), Status = Str(j, "status"), Answer = Str(j, "answer"), Sha256 = Str(j, "zip_sha256"), Size = Num(j, "zip_size"), Sent = at, Sender = Str(s as Dictionary<string, object>, "nickname") };
                foreach (var x in (rep as object[] ?? new object[0]).OfType<Dictionary<string, object>>()) f.Reports.Add(GalleryRules.Plain(Str(x, "reason")));
                r.Add(f);
            }
            return r;
        }

        /// <summary>Deletes a face's files. When it must succeed, a file that is already gone is fine but no answer is not.</summary>
        void Clean(SentFace f, bool must)
        {
            string id = Good(f.Id); Remove("waiting/" + Good(f.UserId) + "/" + id + ".zip", must);
            if (f.Status == "approved") foreach (var x in new[] { ".zip", ".png", ".gif" }) Remove("gallery/" + id + x, must);
        }

        void Remove(string path, bool must)
        {
            try { Send("DELETE", "/storage/v1/object/" + path, null, null, 1 << 20, 30, null); }
            catch (GalleryException e) { Log.Write("Shared file: " + e.Message); var r = e.InnerException as Refused; if (must && (r == null || r.Status >= 500 || r.Status == 401)) throw; }      // the server says 400 or 404 for a file that isn't there
        }

        void Upload(string path, byte[] b, string type, bool over) { Send("POST", "/storage/v1/object/" + path, b, type, 1 << 20, 180, over ? "x-upsert" : null); }

        static string Good(string guid) { if (!GoodGuid(guid)) throw new GalleryException("The server gave an unexpected answer. Try again later."); return guid; }
        static bool GoodGuid(string s) { Guid g; return Guid.TryParseExact(s, "D", out g); }
        static string Str(Dictionary<string, object> j, string key) { object v; return j != null && j.TryGetValue(key, out v) ? v as string ?? "" : ""; }
        static bool Yes(Dictionary<string, object> j, string key) { object v; return j.TryGetValue(key, out v) && v is bool && (bool)v; }
        static long Num(Dictionary<string, object> j, string key) { object v; return j.TryGetValue(key, out v) && v is int ? (int)v : 0; }
        static Dictionary<string, object> Obj(byte[] b) { var j = GalleryRules.Json(b) as Dictionary<string, object>; if (j == null) throw new GalleryException("The server gave an unexpected answer. Try again later."); return j; }
        static IEnumerable<Dictionary<string, object>> Rows(byte[] b) { var j = GalleryRules.Json(b) as object[]; if (j == null) throw new GalleryException("The server gave an unexpected answer. Try again later."); return j.OfType<Dictionary<string, object>>().ToList(); }
        static string Url64(byte[] b) { return Convert.ToBase64String(b).TrimEnd('=').Replace('+', '-').Replace('/', '_'); }
        static string Random(int n) { var b = new byte[n]; using (var r = RandomNumberGenerator.Create()) r.GetBytes(b); return Url64(b); }

        // ---------------- talking to the server ----------------

        /// <summary>The server's own answer when it says no.</summary>
        sealed class Refused : Exception { public int Status; public string Code, Text; public Refused(int status, string code, string text) : base(status + " " + code + " " + text) { Status = status; Code = code; Text = text; } }

        static GalleryException Plainly(Refused e)
        {
            Log.Write("Server: " + GalleryRules.Plain(e.Message));
            return new GalleryException(e.Code == "P0001" ? GalleryRules.Plain(e.Text) : e.Status == 401 || e.Status == 403 ? "The server did not allow this. If you were banned, you can't share or report faces." : e.Status == 429 ? "That was a lot at once. Wait a minute and try again." : "The server has a problem right now (" + e.Status + "). Try again later.", e);
        }

        byte[] Call(string method, string path, object body, bool loggedIn)
        {
            var b = body == null ? null : Encoding.UTF8.GetBytes(new JavaScriptSerializer().Serialize(body));
            if (loggedIn) return Send(method, path, b, "application/json", 4 << 20, 45, null);
            try { return Web(method, path, b, "application/json", null, 4 << 20, 45); }
            catch (Refused e) { if (path.StartsWith("/auth/v1/token?grant_type=refresh")) throw; throw Plainly(e); }        // Token wants to know
        }

        byte[] Send(string method, string path, byte[] body, string type, long most, int seconds, string flag)
        {
            string t = Token(null);
            try
            {
                try { return Web(method, path, body, type, t, most, seconds, flag); }
                catch (Refused e) { if (e.Status != 401) throw; }
                return Web(method, path, body, type, Token(t), most, seconds, flag);        // the PC's clock can be off, so ask for a new one once
            }
            catch (Refused e) { throw Plainly(e); }
        }

        byte[] Web(string method, string path, byte[] body, string type, string bearer, long most, int seconds, string flag = null)
        {
            var clock = Stopwatch.StartNew();
            try
            {
                var q = (HttpWebRequest)WebRequest.Create(root + path);
                q.Method = method; q.UserAgent = "PixooFaces"; q.Timeout = q.ReadWriteTimeout = 30000; q.AllowAutoRedirect = false; q.ServicePoint.Expect100Continue = false; q.ServicePoint.ConnectionLimit = Math.Max(6, q.ServicePoint.ConnectionLimit);
                q.Headers["apikey"] = PublicKey; if (bearer != null) q.Headers["Authorization"] = "Bearer " + bearer; if (flag != null) q.Headers[flag] = "true";
                if (body != null) { q.ContentType = type; q.ContentLength = body.Length; using (var s = q.GetRequestStream()) s.Write(body, 0, body.Length); }
                else if (method == "POST") q.ContentLength = 0;
                using (var r = (HttpWebResponse)q.GetResponse()) { if ((int)r.StatusCode >= 300) throw new GalleryException("The server gave an unexpected answer. Try again later."); return All(r, most, seconds, clock); }
            }
            catch (WebException e)
            {
                var a = e.Response as HttpWebResponse;
                if (a == null) throw new GalleryException("The sharing server could not be reached. Check your internet connection.", e);
                using (a)
                {
                    Dictionary<string, object> j = null; try { j = GalleryRules.Json(All(a, 1 << 16, 20, clock)) as Dictionary<string, object>; } catch (GalleryException) { } catch (IOException) { }
                    var said = new Refused((int)a.StatusCode, Str(j, "code"), new[] { "message", "msg", "error_description", "error" }.Select(k => Str(j, k)).FirstOrDefault(x => x != "") ?? "");
                    if (path.StartsWith("/storage/v1/object/public/")) throw new GalleryException("This face isn't in the gallery anymore, or can't be downloaded right now.", said);
                    throw said;
                }
            }
            catch (IOException e) { throw new GalleryException("The connection was cut off. Try again.", e); }
        }

        static byte[] All(HttpWebResponse r, long most, int seconds, Stopwatch clock)
        {
            using (var s = r.GetResponseStream()) using (var m = new MemoryStream())
            {
                var b = new byte[65536]; int n;
                while ((n = s.Read(b, 0, b.Length)) > 0)
                {
                    m.Write(b, 0, n);
                    if (m.Length > most) throw new GalleryException("The answer from the server is larger than it should be.");
                    if (clock.Elapsed.TotalSeconds > seconds) throw new GalleryException("The server is answering too slowly. Try again later.");
                }
                if (r.ContentLength >= 0 && m.Length < r.ContentLength) throw new GalleryException("The download was cut off. Try again.");
                return m.ToArray();
            }
        }
    }
}
