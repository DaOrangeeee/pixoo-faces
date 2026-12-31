using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    public enum LinkState { Looking, Connected, Missing }

    /// <summary>The Pixoo answered, but said no.</summary>
    public sealed class PixooRefusedException : Exception
    {
        public PixooRefusedException(string m) : base(m) { }
    }

    /// <summary>
    /// Owns every conversation with the Pixoo, on one thread. It asks Divoom's server which devices are on this network,
    /// keeps checking that it is there, and sends the wanted picture again after any interruption.
    /// </summary>
    public sealed class PixooLink : IDisposable
    {
        // shorter in the automated tests
        public int CheckEveryMs = 5000, RetryMs = 8000, BlipMs = 1000, LookupEveryMs = 60000, PingTimeoutMs = 5000, SendTimeoutMs = 15000;
        public string LookupUrl = "https://app.divoom-gz.com/Device/ReturnSameLANDevice";

        static PixooLink()
        {
            // Divoom's server refuses the old TLS versions that some .NET programs start with
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        }

        public event Action Changed;
        public event Action<string> Found;          // address that answered

        readonly object gate = new object();
        readonly AutoResetEvent wake = new AutoResetEvent(false);
        Thread thread;
        volatile bool stop;

        string typed = "", lastAddress = "";        // guarded by gate
        int configVersion;
        bool lookNow;
        FaceImage wanted;
        int wantedVersion;
        bool calm;                                  // the wanted picture may wait its turn

        // A Pixoo can freeze when it gets a new picture every second for a long time. So there is a store of pictures that may
        // go out at once, which fills up again slowly. Quiet faces never notice; a very busy chat settles at one picture every few seconds.
        public int MostAtOnce = 120, OneMoreEveryMs = 4000;
        double store = double.MaxValue; DateTime storeAt = DateTime.UtcNow;      // used on the Pixoo thread only
        double Store() { var now = DateTime.UtcNow; store = Math.Min(MostAtOnce, store + Math.Max(0, (now - storeAt).TotalMilliseconds) / OneMoreEveryMs); storeAt = now; return store; }

        ScreenColor tune = ScreenColor.Off;

        string lookupProblem;                       // stays until a lookup works; used on the Pixoo thread only
        LinkState state = LinkState.Looking;
        string message = "", address = "", refused = "";
        volatile int sentVersion;
        int? brightness, brightnessToSend;          // guarded by gate
        bool? screenOn, screenToSend;

        public LinkState State { get { lock (gate) return state; } }
        public string Message { get { lock (gate) return message; } }
        public string Address { get { lock (gate) return address; } }
        public string Refused { get { lock (gate) return refused; } }
        public bool UpToDate { get { lock (gate) return wanted != null && sentVersion == wantedVersion; } }

        public void Start(string typedAddress, string lastKnown)
        {
            typed = Clean(typedAddress); lastAddress = Clean(lastKnown);
            thread = new Thread(Loop) { IsBackground = true, Name = "Pixoo" };
            thread.Start();
        }

        public void SetAddress(string typedAddress)
        {
            lock (gate)
            {
                typed = Clean(typedAddress); configVersion++;
                state = LinkState.Looking; message = ""; address = "";
            }
            Raise(); wake.Set();
        }

        /// <summary>0 to 100, or null while unknown.</summary>
        public int? Brightness { get { lock (gate) return brightness; } }
        public bool? ScreenOn { get { lock (gate) return screenOn; } }

        public void SetBrightness(int percent)
        {
            lock (gate) brightness = brightnessToSend = Math.Max(0, Math.Min(100, percent));
            wake.Set();
        }

        public void SetScreen(bool on)
        {
            lock (gate) screenOn = screenToSend = on;
            Raise(); wake.Set();
        }

        /// <summary>Reads what the Pixoo is set to. Not every version answers this, and the app works without it.</summary>
        void ReadControls(string url)
        {
            Dictionary<string, object> r;
            try { r = Command(url, "{\"Command\":\"Channel/GetAllConf\"}", PingTimeoutMs); }
            catch (PixooRefusedException) { return; }
            object b, l; int n;
            lock (gate)
            {
                if (r.TryGetValue("Brightness", out b) && int.TryParse(Convert.ToString(b), out n) && brightnessToSend == null) brightness = n;
                if (r.TryGetValue("LightSwitch", out l) && int.TryParse(Convert.ToString(l), out n) && screenToSend == null) screenOn = n != 0;
            }
            Raise();
        }

        void SendControls(string url)
        {
            while (true)
            {
                int? b; bool? on;
                lock (gate) { b = brightnessToSend; on = screenToSend; }
                if (b == null && on == null) return;
                if (on != null) Command(url, "{\"Command\":\"Channel/OnOffScreen\",\"OnOff\":" + (on.Value ? 1 : 0) + "}", PingTimeoutMs);
                if (b != null) Command(url, "{\"Command\":\"Channel/SetBrightness\",\"Brightness\":" + b + "}", PingTimeoutMs);
                lock (gate)
                {
                    if (brightnessToSend == b) brightnessToSend = null;
                    if (screenToSend == on) screenToSend = null;
                }
            }
        }

        public void Show(FaceImage img) { Show(img, false); }

        /// <summary>With mayWait it goes out when it is its turn, for a face that changes by itself. Only the newest one is sent then.</summary>
        public void Show(FaceImage img, bool mayWait)
        {
            lock (gate) { calm = mayWait && (calm || wanted == null || sentVersion == wantedVersion); wanted = img; wantedVersion++; refused = ""; }
            wake.Set();
        }

        /// <summary>How colors are corrected for this Pixoo. What it shows is sent again when this changes.</summary>
        public ScreenColor Color
        {
            get { lock (gate) return tune; }
            set { lock (gate) { if (value.Same(tune)) return; tune = value; if (wanted != null) wantedVersion++; } wake.Set(); }
        }

        /// <summary>Check right now, for example after the PC wakes up.</summary>
        public void Poke() { wake.Set(); }

        /// <summary>The owner asked: look again now, including the lookup at Divoom.</summary>
        public void CheckNow()
        {
            lock (gate) { lookNow = true; if (state == LinkState.Missing) { state = LinkState.Looking; message = ""; } }
            Raise(); wake.Set();
        }

        /// <summary>Forget the picture, so it is not sent again.</summary>
        public void Clear() { lock (gate) { wanted = null; wantedVersion++; refused = ""; } }

        public void Dispose() { stop = true; wake.Set(); if (thread != null) thread.Join(300); }

        public static string Clean(string a)
        {
            a = (a ?? "").Trim();
            if (a.StartsWith("http://", StringComparison.OrdinalIgnoreCase)) a = a.Substring(7);
            int slash = a.IndexOf('/');
            return slash >= 0 ? a.Substring(0, slash) : a;
        }

        /// <summary>Four numbers with dots, and maybe a port. ("localhost" is for the stand-in Pixoo.)</summary>
        public static bool LooksLikeAddress(string a)
        {
            var m = System.Text.RegularExpressions.Regex.Match(Clean(a), @"^(?:localhost|(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3}))(?::(\d{1,5}))?$");
            if (!m.Success) return false;
            for (int i = 1; i <= 4; i++) if (m.Groups[i].Success && int.Parse(m.Groups[i].Value) > 255) return false;
            return !m.Groups[5].Success || int.Parse(m.Groups[5].Value) <= 65535;
        }

        void Raise() { var h = Changed; if (h != null) h(); }

        void Set(LinkState s, string msg, string addr)
        {
            lock (gate)
            {
                if (state == s && message == msg && address == addr) return;
                state = s; message = msg; address = addr;
            }
            Log.Write("Pixoo: " + s + " " + addr + " " + msg);
            Raise();
        }

        void Loop()
        {
            string url = null;
            int config = 0;
            bool blip = false;
            int checks = 0;
            DateTime nextLookup = DateTime.MinValue;
            List<string> looked = new List<string>();

            while (!stop)
            {
                int wait = CheckEveryMs;
                string typedNow, last;
                lock (gate)
                {
                    if (config != configVersion) { config = configVersion; url = null; sentVersion = 0; nextLookup = DateTime.MinValue; blip = false; }
                    if (lookNow) { lookNow = false; nextLookup = DateTime.MinValue; }
                    typedNow = typed; last = lastAddress;
                }
                try
                {
                    if (url == null)
                    {
                        string found;
                        url = Find(typedNow, last, ref nextLookup, looked, out found);
                        sentVersion = 0;
                        lock (gate) { if (config != configVersion) continue; lastAddress = found; }
                        Set(LinkState.Connected, "", found);
                        var h = Found; if (h != null) h(found);
                        ReadControls(url);
                    }
                    else if (!blip && ++checks % 12 == 0) ReadControls(url);         // the phone app may have changed them
                    else if (blip || UpToDateOrIdle()) Command(url, "{\"Command\":\"Channel/GetIndex\"}", PingTimeoutMs);
                    blip = false;
                    SendControls(url);
                    SendWanted(url);
                }
                catch (PixooRefusedException e)
                {
                    sentVersion = 0;
                    lock (gate) { refused = e.Message; brightnessToSend = null; screenToSend = null; }
                    Log.Write("Pixoo refused: " + e.Message);
                    Raise();
                    wait = RetryMs;
                }
                catch (Exception e)
                {
                    sentVersion = 0;        // whatever it shows now, send the picture again
                    if (url != null && !blip) { blip = true; wait = BlipMs; }
                    else
                    {
                        blip = false; url = null; wait = RetryMs;
                        bool current; lock (gate) current = config == configVersion;
                        if (!current) continue;
                        var plain = e as PixooMissingException;
                        Set(LinkState.Missing, plain != null ? plain.Message : Plain(typedNow), "");
                    }
                }
                if (!stop) wake.WaitOne(Math.Min(wait, turnInMs)); turnInMs = int.MaxValue;
            }
        }

        bool UpToDateOrIdle() { lock (gate) return wanted == null || sentVersion == wantedVersion; }

        static string Plain(string typedNow)
        {
            return typedNow != ""
                ? "Pixoo not found. Check that it is on, and that " + typedNow + " is still its address."
                : "Pixoo not found. Check that it is on and uses the same Wi-Fi as this PC.";
        }

        sealed class PixooMissingException : Exception { public PixooMissingException(string m) : base(m) { } }

        string Find(string typedNow, string last, ref DateTime nextLookup, List<string> looked, out string found)
        {
            var tries = new List<string>();
            if (typedNow != "") tries.Add(typedNow);
            else
            {
                if (last != "") { string u = TryAddress(last); if (u != null) { found = last; return u; } }
                if (DateTime.UtcNow >= nextLookup)
                {
                    try { var fresh = LookUp(); looked.Clear(); looked.AddRange(fresh); lookupProblem = null; nextLookup = DateTime.UtcNow.AddMilliseconds(LookupEveryMs); }
                    catch (Exception e)
                    {
                        Log.Write("Lookup failed: " + e.Message);
                        lookupProblem = "Pixoo not found. Couldn't reach Divoom to find it. Check the internet, or type its address in Settings.";
                        nextLookup = DateTime.UtcNow.AddMilliseconds(LookupEveryMs / 4);
                    }
                }
                tries.AddRange(looked);
                tries.Remove(last);
            }
            foreach (var a in tries)
            {
                string u = TryAddress(a);
                if (u != null) { found = a; return u; }
            }
            throw new PixooMissingException(typedNow == "" && lookupProblem != null ? lookupProblem : Plain(typedNow));
        }

        string TryAddress(string a)
        {
            // newer Pixoo 64s use the first address, older ones the second
            string[] urls = a.IndexOf(':') >= 0
                ? new[] { "http://" + a + "/divoom_api", "http://" + a + "/post" }
                : new[] { "http://" + a + ":9000/divoom_api", "http://" + a + ":80/post" };
            foreach (var u in urls)
            {
                if (stop) return null;
                try { Command(u, "{\"Command\":\"Channel/GetIndex\"}", PingTimeoutMs); return u; }
                catch (Exception) { }
            }
            return null;
        }

        /// <summary>Asks Divoom which of its devices are on this network, as the tracker did.</summary>
        List<string> LookUp()
        {
            var j = new JavaScriptSerializer().DeserializeObject(Post(LookupUrl, "{}", 20000, false)) as Dictionary<string, object>;
            var pixoos = new List<string>(); var all = new List<string>();
            object list;
            if (j != null && j.TryGetValue("DeviceList", out list) && list is IEnumerable)
                foreach (var item in (IEnumerable)list)
                {
                    var d = item as Dictionary<string, object>;
                    if (d == null) continue;
                    object ip, hw, name;
                    d.TryGetValue("DevicePrivateIP", out ip); d.TryGetValue("Hardware", out hw); d.TryGetValue("DeviceName", out name);
                    IPAddress parsed;
                    if (!IPAddress.TryParse(Convert.ToString(ip), out parsed)) continue;
                    all.Add(parsed.ToString());
                    string h = Convert.ToString(hw);
                    if (h == "90" || h == "92" || h == "96" || Convert.ToString(name).IndexOf("pixoo", StringComparison.OrdinalIgnoreCase) >= 0)
                        pixoos.Add(parsed.ToString());
                }
            return pixoos.Count > 0 ? pixoos : all;
        }

        int turnInMs = int.MaxValue;

        void SendWanted(string url)
        {
            while (!stop)
            {
                FaceImage img; int version, config; ScreenColor color; bool may;
                lock (gate) { img = wanted; version = wantedVersion; config = configVersion; color = img != null && img.AsIs ? ScreenColor.Off : tune; may = calm; }
                if (img == null || sentVersion == version) return;
                if (may && Store() < 1) { turnInMs = Math.Max(20, (int)((1 - store) * OneMoreEveryMs)); return; }
                store = Math.Max(0, Store() - 1 - img.Frames.Length / 12.0);
                if (!Send(url, img, color, delegate { lock (gate) return stop || wantedVersion != version || configVersion != config; }))
                {
                    lock (gate) if (configVersion != config) return;
                    continue;       // a newer picture is waiting
                }
                lock (gate) refused = "";
                sentVersion = version;
                Log.Write("Sent " + img.Frames.Length + " frame(s)");
                Raise();
            }
        }

        bool Send(string url, FaceImage img, ScreenColor color, Func<bool> cancelled)
        {
            Command(url, "{\"Command\":\"Draw/ResetHttpGifId\"}", SendTimeoutMs);
            for (int i = 0; i < img.Frames.Length; i++)
            {
                if (cancelled()) return false;
                SendControls(url);          // a slider should not wait for a long GIF
                Command(url, "{\"Command\":\"Draw/SendHttpGif\",\"PicNum\":" + img.Frames.Length + ",\"PicWidth\":64,\"PicOffset\":" + i +
                    ",\"PicID\":1,\"PicSpeed\":" + img.SpeedMs + ",\"PicData\":\"" + Convert.ToBase64String(color.Correct(img.Frames[i])) + "\"}", SendTimeoutMs);
            }
            return true;
        }

        static Dictionary<string, object> Command(string url, string json, int timeout)
        {
            Dictionary<string, object> r = null;
            try { r = new JavaScriptSerializer().DeserializeObject(Post(url, json, timeout, true)) as Dictionary<string, object>; }
            catch (ArgumentException) { }
            if (r != null)
                foreach (var f in new[] { "error_code", "ReturnCode" })
                {
                    object v;
                    if (!r.TryGetValue(f, out v)) continue;
                    string s = Convert.ToString(v);
                    if (s != "0") throw new PixooRefusedException("The Pixoo didn't accept that (error " + s + "). Trying again. If this continues, unplug it and plug it back in.");
                    return r;
                }
            throw new IOException("Something answered, but it was not a Pixoo.");
        }

        static string Post(string url, string json, int timeout, bool local)
        {
            var q = (HttpWebRequest)WebRequest.Create(url);
            q.Method = "POST"; q.ContentType = "application/json"; q.Timeout = timeout; q.ReadWriteTimeout = timeout;
            q.ServicePoint.UseNagleAlgorithm = false;       // else Windows holds every picture back for a moment, which doubles the time
            q.ServicePoint.Expect100Continue = false;       // small devices often stall on this
            q.AllowAutoRedirect = !local;
            if (local) q.Proxy = null;
            var body = Encoding.UTF8.GetBytes(json);
            q.ContentLength = body.Length;
            using (var s = q.GetRequestStream()) s.Write(body, 0, body.Length);
            using (var a = q.GetResponse())
            using (var rd = new StreamReader(a.GetResponseStream(), Encoding.UTF8)) return rd.ReadToEnd();
        }
    }
}
