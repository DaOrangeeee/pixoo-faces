using System; using System.Collections.Generic; using System.IO; using System.Linq; using System.Net; using System.Text; using System.Threading; using System.Web.Script.Serialization;
/// <summary>A stand-in Pixoo: checks every command strictly, keeps the picture it was given, and can go offline.</summary>
public sealed class FakePixoo : IDisposable {
    public readonly int Port; public readonly string Address; readonly string path;
    HttpListener l; readonly object gate = new object();
    public List<string> Commands = new List<string>(); public List<string> Errors = new List<string>();
    byte[][] loading; int speed; public byte[][] Showing; public int ShowingSpeed, Pictures, Lookups; public int Brightness = 80, Screen = 1; public int FrameDelayMs, RefuseNext;
    static int next = 47600 + (int)((uint)Guid.NewGuid().GetHashCode() % 8000);
    public FakePixoo(string api = "/divoom_api") { path = api; for (int i = 0; ; i++) { Port = Interlocked.Increment(ref next); Address = "localhost:" + Port; try { GoOnline(); return; } catch (HttpListenerException) { if (i > 20) throw; } } }
    public string LookupUrl { get { return "http://localhost:" + Port + "/lookup"; } }
    public void GoOnline() { l = new HttpListener(); l.Prefixes.Add("http://localhost:" + Port + "/"); l.Start(); var me = l; new Thread(delegate() { while (true) { HttpListenerContext c; try { c = me.GetContext(); } catch { return; } try { Serve(c, me); } catch { } } }) { IsBackground = true }.Start(); }
    /// <summary>Power cut: the picture is gone too.</summary>
    public void GoOffline() { l.Close(); lock (gate) { Showing = null; loading = null; } }
    public void Dispose() { try { l.Close(); } catch { } }
    public int Count(string c) { lock (gate) return Commands.Count(x => x == c); }
    void Serve(HttpListenerContext c, HttpListener mine) {
        string body = new StreamReader(c.Request.InputStream).ReadToEnd(), reply = "{\"error_code\":0}";
        string at = c.Request.Url.AbsolutePath;
        if (at == "/lookup") { Lookups++; reply = "{\"ReturnCode\":0,\"DeviceList\":[{\"DeviceName\":\"Lamp\",\"Hardware\":1,\"DevicePrivateIP\":\"127.0.0.9\"},{\"DeviceName\":\"Pixoo64\",\"Hardware\":92,\"DevicePrivateIP\":\"127.0.0.1\"}]}"; }
        else if (at != path) { c.Response.StatusCode = 404; reply = "no"; }
        else {
            var j = (Dictionary<string, object>)new JavaScriptSerializer { MaxJsonLength = 1 << 24 }.DeserializeObject(body); string cmd = (string)j["Command"];
            if (FrameDelayMs > 0 && cmd == "Draw/SendHttpGif") Thread.Sleep(FrameDelayMs);
            lock (gate) {
                if (mine != l || !mine.IsListening) return;     // the power went out while this was arriving
                Commands.Add(cmd);
                if (RefuseNext > 0) { RefuseNext--; reply = "{\"error_code\":1}"; }
                else if (cmd == "Draw/ResetHttpGifId") loading = null;
                else if (cmd == "Draw/SendHttpGif") Frame(j);
                else if (cmd == "Channel/SetBrightness") Brightness = (int)j["Brightness"];
                else if (cmd == "Channel/OnOffScreen") Screen = (int)j["OnOff"];
                else if (cmd == "Channel/GetAllConf") reply = "{\"error_code\":0,\"Brightness\":" + Brightness + ",\"LightSwitch\":" + Screen + "}";
                else if (cmd != "Channel/GetIndex") Errors.Add("unknown " + cmd);
            }
        }
        var b = Encoding.UTF8.GetBytes(reply); c.Response.ContentLength64 = b.Length; c.Response.OutputStream.Write(b, 0, b.Length); c.Response.Close();
    }
    void Frame(Dictionary<string, object> j) {
        int num = (int)j["PicNum"], off = (int)j["PicOffset"]; var px = Convert.FromBase64String((string)j["PicData"]);
        if (px.Length != 12288) Errors.Add("frame of " + px.Length + " bytes"); if (num < 1 || num > 40) Errors.Add("PicNum " + num);
        if ((int)j["PicWidth"] != 64) Errors.Add("PicWidth"); if ((int)j["PicID"] < 1) Errors.Add("PicID");
        if (off == 0) { loading = new byte[num][]; speed = (int)j["PicSpeed"]; }
        if (loading == null || loading.Length != num) { Errors.Add("frame " + off + " without a start"); return; }
        if (off > 0 && loading[off - 1] == null) Errors.Add("frame " + off + " out of order"); if ((int)j["PicSpeed"] != speed) Errors.Add("PicSpeed changed");
        loading[off] = px; if (off == num - 1) { Showing = loading; ShowingSpeed = speed; Pictures++; loading = null; }
    }
}
