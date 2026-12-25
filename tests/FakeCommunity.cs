// A stand-in for the sharing server, with the same rules the real one has in server/*.sql. "github" logs in the owner, "google" Ann, "discord" Ben.
using System; using System.Collections.Generic; using System.IO; using System.Linq; using System.Net; using System.Security.Cryptography; using System.Text; using System.Text.RegularExpressions; using System.Threading; using System.Web.Script.Serialization;
public sealed class FakeCommunity : IDisposable {
    sealed class No : Exception { public int S; public string C; public No(int s, string m, string c = "") : base(m) { S = s; C = c; } }
    public string Url; readonly HttpListener l; readonly object gate = new object(); int count;
    public static readonly Dictionary<string, string> People = new Dictionary<string, string> { { "github", "00000000-0000-4000-8000-00000000000a" }, { "google", "00000000-0000-4000-8000-00000000000b" }, { "discord", "00000000-0000-4000-8000-00000000000c" } };
    public readonly Dictionary<string, string> Names = People.Values.ToDictionary(x => x, x => ""); public readonly Dictionary<string, string> Bans = new Dictionary<string, string>();
    public readonly List<Dictionary<string, object>> Faces = new List<Dictionary<string, object>>(), Reports = new List<Dictionary<string, object>>(); public readonly Dictionary<string, byte[]> Files = new Dictionary<string, byte[]>();
    readonly Dictionary<string, string[]> codes = new Dictionary<string, string[]>(); public readonly Dictionary<string, string> Tokens = new Dictionary<string, string>(), Refresh = new Dictionary<string, string>();
    public readonly List<string> Asked = new List<string>(); public Func<string, int> Odd; public bool SayNo;
    public FakeCommunity() { for (int port = 43000 + (int)((uint)Guid.NewGuid().GetHashCode() % 2000); ; port++) { l = new HttpListener(); l.Prefixes.Add("http://localhost:" + port + "/"); try { l.Start(); } catch (HttpListenerException) { continue; } Url = "http://localhost:" + port; break; }
        new Thread(() => { while (true) { HttpListenerContext c; try { c = l.GetContext(); } catch (Exception) { return; } ThreadPool.QueueUserWorkItem(delegate { try { Serve(c); } catch (Exception) { } }); } }) { IsBackground = true }.Start(); }
    public void Dispose() { try { l.Close(); } catch (ObjectDisposedException) { } }
    static string J(object o) { return new JavaScriptSerializer().Serialize(o); }
    static string S(Dictionary<string, object> d, string k) { object v; return d.TryGetValue(k, out v) ? v as string ?? "" : ""; }
    void Serve(HttpListenerContext c) {
        var m = new MemoryStream(); c.Request.InputStream.CopyTo(m); int status = 200; byte[] o; string p = c.Request.Url.AbsolutePath, what = c.Request.HttpMethod + " " + p;
        try { lock (gate) { Asked.Add(what); int odd = Odd == null ? 0 : Odd(what); if (odd > 0) throw new No(odd, "odd"); o = Do(c, c.Request.HttpMethod, p, m.ToArray()); } }
        catch (No e) { status = e.S; o = Encoding.UTF8.GetBytes(J(new { code = e.C, message = e.Message })); }
        if (o == null) { c.Response.Close(); return; }
        c.Response.StatusCode = status; c.Response.ContentLength64 = o.Length; c.Response.OutputStream.Write(o, 0, o.Length); c.Response.Close();
    }
    byte[] T(object o) { return Encoding.UTF8.GetBytes(J(o)); }
    object NewLogin(string who) { string t = "t" + ++count, r = "r" + ++count; Tokens[t] = who; Refresh[r] = who; return new { access_token = t, refresh_token = r, expires_in = 3600, user = new { id = who } }; }
    byte[] Do(HttpListenerContext c, string how, string p, byte[] body) {
        if (c.Request.Headers["apikey"] == null && p != "/auth/v1/authorize") throw new No(401, "no apikey");
        var q = c.Request.QueryString; string auth = c.Request.Headers["Authorization"], me = null; if (auth != null && !Tokens.TryGetValue(auth.Replace("Bearer ", ""), out me)) throw new No(401, "bad token");
        bool owner = me == People["github"], banned = me != null && Bans.ContainsKey(me);
        var j = body.Length > 0 && (c.Request.ContentType ?? "").Contains("json") ? (Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(Encoding.UTF8.GetString(body)) : new Dictionary<string, object>();
        if (p == "/auth/v1/authorize") {
            if (q["code_challenge_method"] != "s256" || !Regex.IsMatch(q["redirect_to"], @"^http://127\.0\.0\.1:\d+/[\w-]{20,}$")) throw new No(400, "bad request");
            string code = "code" + ++count; codes[code] = new[] { People[q["provider"]], q["code_challenge"] };
            c.Response.Redirect(q["redirect_to"] + (SayNo ? "?error=access_denied&error_description=The+person+said+no" : "?code=" + code)); return null; }
        if (p == "/auth/v1/token") {
            if (q["grant_type"] == "pkce") { string[] x; if (!codes.TryGetValue(S(j, "auth_code"), out x)) throw new No(400, "bad code"); codes.Remove(S(j, "auth_code"));
                using (var s = SHA256.Create()) if (Convert.ToBase64String(s.ComputeHash(Encoding.ASCII.GetBytes(S(j, "code_verifier")))).TrimEnd('=').Replace('+', '-').Replace('/', '_') != x[1]) throw new No(400, "bad verifier"); return T(NewLogin(x[0])); }
            string who; if (!Refresh.TryGetValue(S(j, "refresh_token"), out who)) throw new No(400, "Invalid Refresh Token"); Refresh.Remove(S(j, "refresh_token")); return T(NewLogin(who)); }
        if (p == "/auth/v1/logout") { foreach (var r in Refresh.Where(x => x.Value == me).Select(x => x.Key).ToList()) Refresh.Remove(r); return new byte[0]; }
        if (p.StartsWith("/storage/v1/object/public/gallery/")) { byte[] f; if (!Files.TryGetValue(p.Substring(26), out f)) throw new No(400, "Object not found"); return f; }
        if (p.StartsWith("/storage/v1/object/")) {
            string k = p.Substring(19).Replace("authenticated/", ""), id = Path.GetFileNameWithoutExtension(k); var f = Faces.FirstOrDefault(x => S(x, "id") == id); bool mine = f != null && S(f, "user_id") == me;
            if (how == "GET") { if (!Files.ContainsKey(k) || !(owner || k.StartsWith("waiting/" + me + "/"))) throw new No(400, "Object not found"); return Files[k]; }
            if (how == "DELETE") { if (!Files.ContainsKey(k) || !(owner || k.StartsWith("waiting/" + me + "/") || k.StartsWith("gallery/") && mine)) throw new No(400, "Object not found"); Files.Remove(k); return T(new { message = "ok" }); }
            if (k.StartsWith("waiting/") ? banned || !mine || S(f, "status") != "waiting" || k != "waiting/" + me + "/" + id + ".zip" : !owner) throw new No(403, "row-level security"); if (Files.ContainsKey(k) && c.Request.Headers["x-upsert"] != "true") throw new No(409, "exists");
            if (body.Length > 5 << 20) throw new No(413, "too large"); Files[k] = body; return T(new { Key = k }); }
        if (p == "/rest/v1/shared_faces") {
            var rows = Faces.Where(f => S(f, "status") == "approved" && !Bans.ContainsKey(S(f, "user_id")) || me != null && S(f, "user_id") == me || owner);
            foreach (var k in new[] { "id", "user_id", "status" }) { string v = q[k]; if (v == null) continue; if (v.StartsWith("eq.")) rows = rows.Where(f => S(f, k) == v.Substring(3)); else { var many = v.Substring(4).TrimEnd(')').Split(','); rows = rows.Where(f => many.Contains(S(f, k))); } }
            if (how == "GET") { if (me == null && Regex.IsMatch(q["select"], "user_id|answer")) throw new No(401, "permission denied"); return T(rows.Select(f => { var r = new Dictionary<string, object>(f); if (q["select"].Contains("sender:profiles!shared_faces_user_id_fkey(nickname)")) { r["sender"] = new { nickname = Names[S(f, "user_id")] }; r["reports"] = Reports.Where(x => S(x, "face_id") == S(f, "id")).ToList(); } return r; }).ToList()); }
            if (me == null) throw new No(401, "log in");
            if (how == "DELETE") { foreach (var f in rows.Where(f => owner || S(f, "user_id") == me).ToList()) Faces.Remove(f); return new byte[0]; }
            if (banned || S(j, "user_id") != me) throw new No(403, "row-level security"); if (Faces.Count(f => S(f, "user_id") == me && S(f, "status") == "waiting") >= 5) throw new No(400, "You already have 5 faces waiting for an answer.", "P0001");
            j["status"] = "waiting"; j["answer"] = ""; j["created_at"] = DateTime.UtcNow.ToString("o"); j["needs"] = new string[0]; Faces.Add(j); return new byte[0]; }
        if (me == null) throw new No(401, "log in");
        if (p == "/rest/v1/profiles") { Names[q["id"].Substring(3)] = S(j, "nickname"); return new byte[0]; }
        if (p == "/rest/v1/reports") { if (how == "DELETE") { if (owner) Reports.RemoveAll(x => "eq." + S(x, "face_id") == q["face_id"]); return new byte[0]; } if (banned) throw new No(403, "row-level security"); if (Reports.Any(x => S(x, "face_id") == S(j, "face_id") && S(x, "user_id") == me)) throw new No(409, "duplicate", "23505"); Reports.Add(j); return new byte[0]; }
        if (p == "/rest/v1/rpc/my_account") return T(new { nickname = Names[me], owner = owner, banned = banned });
        if (p == "/rest/v1/rpc/delete_my_account") { Faces.RemoveAll(f => S(f, "user_id") == me); foreach (var t in Tokens.Where(x => x.Value == me).Select(x => x.Key).ToList()) Tokens.Remove(t); return new byte[0]; }
        if (!owner) throw new No(403, "Only an owner can do this.", "42501");
        var it = Faces.FirstOrDefault(f => S(f, "id") == S(j, "face"));
        if (p == "/rest/v1/rpc/approve_face") { if (it == null || S(it, "status") != "waiting" || S(it, "zip_sha256") != S(j, "sha256")) throw new No(400, "This face is not waiting anymore.", "P0001"); it["status"] = "approved"; it["decided_at"] = DateTime.UtcNow.ToString("o"); foreach (var k in new[] { "needs", "preview", "preview_sha256", "preview_size" }) it[k] = j[k]; return new byte[0]; }
        if (p == "/rest/v1/rpc/decide_face") { string d = S(j, "decision"); if (it == null || S(it, "status") != (d == "declined" ? "waiting" : "approved")) throw new No(400, "This face has changed. Look at the list again.", "P0001"); it["status"] = d; it["answer"] = S(j, "message"); return new byte[0]; }
        if (p == "/rest/v1/rpc/ban_user") { if (S(j, "who") == me) throw new No(400, "Owners cannot be banned.", "P0001"); Bans[S(j, "who")] = S(j, "why"); foreach (var f in Faces.Where(f => S(f, "user_id") == S(j, "who") && (S(f, "status") == "waiting" || S(f, "status") == "approved"))) f["status"] = "removed"; return new byte[0]; }
        if (p == "/rest/v1/rpc/unban_user") { Bans.Remove(S(j, "who")); return new byte[0]; }
        if (p == "/rest/v1/rpc/list_bans") return T(Bans.Select(b => new { user_id = b.Key, nickname = Names[b.Key], reason = b.Value }).ToList());
        throw new No(404, "unknown " + how + " " + p);
    }
}
