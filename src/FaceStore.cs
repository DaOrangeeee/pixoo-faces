using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using Microsoft.Win32.SafeHandles;

namespace PixooFaces
{
    /// <summary>One face as found in the Faces folder. Never changes; a changed face is a new object.</summary>
    public sealed class Face
    {
        public string Id;               // file or folder name inside the Faces folder
        public string Name, Description = "";
        public string Folder;
        public string Script;           // full path, null for picture faces
        public double? Every;
        public string Category = "Other", Author = "";
        public List<FaceSetting> Settings = new List<FaceSetting>();
        public List<FaceButton> Buttons = new List<FaceButton>();
        public bool Live;               // its script reads presses and new settings itself, without a restart
        public Dictionary<string, string> KeyLabels = new Dictionary<string, string>(), KeyHelp = new Dictionary<string, string>();
        public string PictureFile { get { return IsScript ? null : pictureFile; } }
        public string Guide;            // a text file with setup steps, or null
        public List<string> Keys = new List<string>();   // names of private keys the script needs
        public double AlertSeconds = 8;
        public FaceImage Picture;       // what to show, for picture faces
        public FaceImage Preview;       // for the grid; may be null
        public string Problem;          // why it cannot be used, or null
        public string Note;             // harmless remark, or null
        public bool IsScript { get { return Script != null; } }
        internal string pictureFile, scriptFile, previewFile; internal List<string> moreFiles = new List<string>();
        internal string Stamp;          // null means "look again next time"
    }

    /// <summary>Watches the Faces folder and turns it into a list of faces. Never runs anything.</summary>
    public sealed class FaceStore : IDisposable
    {
        public static int RescanMs = 5000;      // also catches folders where Windows sends no notices
        static readonly string[] Pictures = { ".png", ".jpg", ".jpeg", ".bmp", ".gif" };

        public event Action Changed;
        readonly AutoResetEvent wake = new AutoResetEvent(false);
        readonly object gate = new object();
        List<Face> faces = new List<Face>();
        string root, problem;
        FileSystemWatcher watcher;
        volatile bool stop;

        public List<Face> Faces { get { lock (gate) return faces; } }
        public string Problem { get { lock (gate) return problem; } }
        public string Root { get { lock (gate) return root; } }
        public Face Get(string id) { return Faces.FirstOrDefault(f => string.Equals(f.Id, id, StringComparison.OrdinalIgnoreCase)); }

        public void Start(string folder)
        {
            root = folder;
            new Thread(Loop) { IsBackground = true, Name = "Faces folder" }.Start();
        }

        public void SetRoot(string folder)
        {
            lock (gate) { root = folder; faces = new List<Face>(); problem = null; loaded = false; Unwatch(); }
            wake.Set();
        }

        public void Dispose() { stop = true; lock (gate) Unwatch(); wake.Set(); }

        void Unwatch() { if (watcher != null) { watcher.Dispose(); watcher = null; } }

        /// <summary>False until the folder has been read once.</summary>
        public bool Loaded { get { return loaded; } }
        volatile bool loaded;

        void Loop()
        {
            try { Scan(); } catch (Exception e) { Log.Write("Folder scan: " + e); }
            while (!stop)
            {
                bool again = Faces.Any(f => f.Stamp == null);
                if (wake.WaitOne(again ? 500 : RescanMs)) Thread.Sleep(250);    // let a burst of changes settle
                if (stop) return;
                try { Scan(); } catch (Exception e) { Log.Write("Folder scan: " + e); }
            }
        }

        void Watch(string folder)
        {
            try
            {
                var w = new FileSystemWatcher(folder) { IncludeSubdirectories = true };
                FileSystemEventHandler h = delegate { wake.Set(); };
                w.Changed += h; w.Created += h; w.Deleted += h; w.Renamed += delegate { wake.Set(); };
                w.Error += delegate { lock (gate) if (watcher == w) Unwatch(); wake.Set(); };
                w.EnableRaisingEvents = true;
                watcher = w;
            }
            catch (ArgumentException) { }
            catch (IOException) { }
        }

        void Scan()
        {
            string folder; List<Face> before;
            lock (gate) { folder = root; before = faces; }
            string trouble = null;
            var now = new List<Face>();
            if (!Directory.Exists(folder))
            {
                trouble = "The Faces folder is missing: " + folder;
                lock (gate) Unwatch();
            }
            else
            {
                lock (gate) if (watcher == null && root == folder) Watch(folder);
                try
                {
                    foreach (var p in Directory.GetFileSystemEntries(folder))
                    {
                        string id = Path.GetFileName(p);
                        bool dir = Directory.Exists(p);
                        if (dir ? !File.Exists(Path.Combine(p, "face.json")) : !Pictures.Contains(Path.GetExtension(p).ToLowerInvariant())) continue;
                        var old = before.FirstOrDefault(f => f.Id == id);
                        now.Add(dir ? ReadFolder(folder, p, id, old) : ReadPicture(p, id, old));
                    }
                }
                catch (IOException e) { trouble = "The Faces folder could not be read: " + e.Message; now = before; }
                catch (UnauthorizedAccessException e) { trouble = "The Faces folder could not be read: " + e.Message; now = before; }
            }
            now = now.OrderBy(f => f.Name, StringComparer.CurrentCultureIgnoreCase).ThenBy(f => f.Id, StringComparer.OrdinalIgnoreCase).ToList();
            lock (gate)
            {
                if (root != folder) return;                 // the folder setting changed meanwhile
                if (loaded && trouble == problem && now.Count == faces.Count && now.Zip(faces, (a, b) => ReferenceEquals(a, b)).All(x => x)) return;
                faces = now; problem = trouble; loaded = true;
            }
            var c = Changed; if (c != null) c();
        }

        static string StampOf(params string[] files)
        {
            var sb = new StringBuilder();
            foreach (var f in files)
            {
                if (f == null) { sb.Append("-|"); continue; }
                var i = new FileInfo(f);
                sb.Append(f).Append('|').Append(i.Exists ? i.Length + "|" + i.LastWriteTimeUtc.Ticks : "missing").Append('|');
            }
            return sb.ToString();
        }

        static string Pretty(string fileName)
        {
            string s = Path.GetFileNameWithoutExtension(fileName).Replace('-', ' ').Replace('_', ' ').Trim();
            return s.Length == 0 ? fileName : char.ToUpper(s[0], CultureInfo.CurrentCulture) + s.Substring(1);
        }

        static string Shortened(FaceImage i)
        {
            return i.SourceFrames > i.Frames.Length ? "This GIF has " + i.SourceFrames + " frames. The app uses " + i.Frames.Length + " of them, spread evenly." : null;
        }

        static Face ReadPicture(string path, string id, Face old)
        {
            string stamp = StampOf(path);
            if (old != null && old.Stamp == stamp) return old;
            var f = new Face { Id = id, Name = Pretty(id), Folder = Path.GetDirectoryName(path), Stamp = stamp, Category = "Art" };
            f.pictureFile = path;
            f.Picture = f.Preview = Try(path, f, "The picture");
            if (f.Stamp == null && old != null && old.Stamp == null && old.Problem == f.Problem) return old;
            if (f.Picture != null) f.Note = Shortened(f.Picture);
            return f;
        }

        static FaceImage Try(string path, Face f, string what)
        {
            try { return FaceImage.Load(path); }
            catch (InvalidDataException e) { f.Problem = e.Message; }
            catch (FileNotFoundException) { f.Problem = what + " " + Path.GetFileName(path) + " is missing."; }
            catch (DirectoryNotFoundException) { f.Problem = what + " " + Path.GetFileName(path) + " is missing."; }
            catch (IOException) { f.Problem = Path.GetFileName(path) + " is still being copied or is open in another program."; f.Stamp = null; }
            catch (UnauthorizedAccessException) { f.Problem = "Windows did not allow reading " + Path.GetFileName(path) + "."; }
            return null;
        }

        static Face ReadFolder(string root, string dir, string id, Face old)
        {
            string json = Path.Combine(dir, "face.json");
            if (old != null && old.Stamp != null && old.Stamp == FolderStamp(json, old)) return old;
            var f = new Face { Id = id, Name = Pretty(id), Folder = dir };
            string text = null;
            f.pictureFile = f.scriptFile = f.previewFile = null;
            f.Stamp = FolderStamp(json, f);
            try { text = File.ReadAllText(json); }
            catch (IOException) { f.Problem = "face.json is open in another program."; f.Stamp = null; }
            catch (UnauthorizedAccessException) { f.Problem = "Windows did not allow reading face.json."; }
            if (text != null) { Understand(root, dir, text, f); if (f.Stamp != null) f.Stamp = FolderStamp(json, f); }
            if (f.Stamp == null && old != null && old.Stamp == null && old.Problem == f.Problem) return old;
            return f;
        }

        static string FolderStamp(string json, Face f) { return StampOf(new[] { json, f.pictureFile, f.scriptFile, f.previewFile }.Concat(f.moreFiles).ToArray()); }

        static void Understand(string root, string dir, string text, Face f)
        {
            Dictionary<string, object> j;
            try { j = new JavaScriptSerializer().DeserializeObject(text) as Dictionary<string, object>; }
            catch (Exception e) { f.Problem = "face.json is broken" + Near(e.Message, text) + ". Check for a missing comma, quote or bracket."; return; }
            if (j == null) { f.Problem = "face.json is broken. It should start with { and end with }."; return; }

            string name, about, picture, script, preview, category, author, guide;
            if (!Text(j, "name", f, out name) || !Text(j, "description", f, out about) || !Text(j, "picture", f, out picture)
                || !Text(j, "script", f, out script) || !Text(j, "preview", f, out preview)
                || !Text(j, "category", f, out category) || !Text(j, "author", f, out author) || !Text(j, "guide", f, out guide)) return;
            if (name != null) f.Name = name;
            f.Description = about ?? ""; f.Author = author ?? "";
            f.Category = Categories.Clean(category) ?? (picture != null ? "Art" : "Other");
            if (picture != null && script != null) { f.Problem = "face.json has both a \"picture\" and a \"script\". Keep only one."; return; }
            if (picture == null && script == null) { f.Problem = "face.json needs a \"picture\" or a \"script\"."; return; }

            if (picture != null) { if (!Inside(root, dir, picture, "picture", f, out f.pictureFile)) return; }
            else if (!Inside(root, dir, script, "script", f, out f.scriptFile)) return;
            if (preview != null)
            {
                if (!Inside(root, dir, preview, "preview", f, out f.previewFile)) return;
                f.Preview = Try(f.previewFile, f, "The preview picture");
                if (f.Problem != null) { f.Note = f.Problem; f.Problem = null; }     // a face works without its preview
            }
            if (picture != null)
            {
                f.Picture = Try(f.pictureFile, f, "The picture");
                if (f.Picture == null) return;
                f.Preview = f.Preview ?? f.Picture;
                f.Note = f.Note ?? Shortened(f.Picture);
                return;
            }
            if (!File.Exists(f.scriptFile)) { f.Problem = "The script " + script + " is missing."; return; }
            if (!ScriptRunner.Kinds.Contains(Path.GetExtension(f.scriptFile).ToLowerInvariant()))
            { f.Problem = "The app cannot run " + Path.GetExtension(f.scriptFile) + " files. Use .ps1, .bat, .cmd, .exe or .py."; return; }
            object every;
            if (j.TryGetValue("every", out every) && every != null)
            {
                double s;
                if (!double.TryParse(Convert.ToString(every, CultureInfo.InvariantCulture), NumberStyles.Float, CultureInfo.InvariantCulture, out s) || !(s >= 1 && s <= 604800))
                { f.Problem = "\"every\" in face.json should be a number of seconds, 1 or more (at most a week)."; return; }
                f.Every = s;
            }
            if (guide != null)
            {
                string g; if (!Inside(root, dir, guide, "guide", f, out g)) return;
                if (Path.GetExtension(g).ToLowerInvariant() != ".txt") { f.Problem = "The guide in face.json should be a .txt file."; return; }
                if (File.Exists(g)) f.Guide = g;
                f.moreFiles.Add(g);
            }
            object seconds, keys, settings;
            if (j.TryGetValue("settings", out settings) && settings != null)
            {
                string wrong; Face face = f;
                var list = FaceSetting.Read(settings, delegate(string file)
                {
                    string full; if (!Inside(root, dir, file, "options file", face, out full)) return null;
                    face.moreFiles.Add(full);
                    try { return File.ReadAllText(full); } catch (IOException) { return null; } catch (UnauthorizedAccessException) { return null; }
                }, out wrong);
                if (f.Problem != null) return;
                if (wrong != null) { f.Problem = wrong; return; }
                foreach (var o in list.SelectMany(s => s.Options)) o.Picture = PictureOf(dir, o.Picture);
                f.Settings = list;
            }
            object buttons, alive;
            if (j.TryGetValue("buttons", out buttons) && buttons != null)
            {
                string wrong; var list = FaceButton.Read(buttons, f.Settings, out wrong);
                if (wrong != null) { f.Problem = wrong; return; }
                f.Buttons = list;
            }
            f.Live = j.TryGetValue("live", out alive) && alive is bool && (bool)alive;
            if (j.TryGetValue("alertSeconds", out seconds) && seconds != null)
            {
                double s;
                if (!double.TryParse(Convert.ToString(seconds, CultureInfo.InvariantCulture), NumberStyles.Float, CultureInfo.InvariantCulture, out s) || !(s >= 1 && s <= 60))
                { f.Problem = "\"alertSeconds\" in face.json should be a number from 1 to 60."; return; }
                f.AlertSeconds = s;
            }
            if (j.TryGetValue("keys", out keys) && keys != null)
            {
                var list = keys as object[];
                if (list != null) for (int i = 0; i < list.Length; i++)
                {
                    var o = list[i] as Dictionary<string, object>; if (o == null) continue;       // the longer form, with a label and help
                    object n, l, h; o.TryGetValue("name", out n); o.TryGetValue("label", out l); o.TryGetValue("help", out h); list[i] = n as string;
                    if (n is string) { f.KeyLabels[(string)n] = l as string ?? (string)n; f.KeyHelp[(string)n] = h as string ?? ""; }
                }
                if (list == null || list.Length > 10 || !list.All(k => KeyStore.GoodName(k as string)))
                { f.Problem = "\"keys\" in face.json should be a list of names in capitals, like [\"DISCORD_TOKEN\"]."; return; }
                f.Keys = list.Cast<string>().Distinct().ToList();
            }
            f.Script = f.scriptFile;
        }

        /// <summary>A choice's picture as a full path. Anything but a picture in the face's own folder is left out.</summary>
        static string PictureOf(string folder, string file)
        {
            if (string.IsNullOrEmpty(file)) return null;
            try
            {
                string full = Path.GetFullPath(Path.Combine(folder, file));
                return new[] { ".png", ".gif", ".jpg", ".jpeg", ".bmp" }.Contains(Path.GetExtension(full).ToLowerInvariant()) && File.Exists(full) && IsInside(folder, full) ? full : null;
            }
            catch (ArgumentException) { return null; }
            catch (NotSupportedException) { return null; }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
        }

        static bool Text(Dictionary<string, object> j, string key, Face f, out string value)
        {
            object v; value = null;
            if (!j.TryGetValue(key, out v) || v == null) return true;
            value = v as string;
            if (value == null) { f.Problem = "\"" + key + "\" in face.json should be text in quotes."; return false; }
            value = value.Trim();
            if (value.Length == 0) value = null;
            return true;
        }

        static string Near(string message, string text)
        {
            var m = Regex.Match(message, @"\((\d+)\)");
            int at;
            if (!m.Success || !int.TryParse(m.Groups[1].Value, out at)) return "";
            at = Math.Min(at, text.Length);
            return " near line " + (text.Take(at).Count(c => c == '\n') + 1);
        }

        static bool Inside(string root, string dir, string file, string key, Face f, out string full)
        {
            full = null;
            try
            {
                full = Path.GetFullPath(Path.Combine(dir, file));
                if (IsInside(root, full)) return true;
            }
            catch (ArgumentException) { }
            catch (NotSupportedException) { }
            catch (IOException) { }
            full = null;
            f.Problem = "The " + key + " in face.json must be a file inside the Faces folder.";
            return false;
        }

        /// <summary>True when the file is inside the folder, also after following links and shortcuts in the path.</summary>
        public static bool IsInside(string root, string file)
        {
            if (!Under(Path.GetFullPath(root), Path.GetFullPath(file))) return false;
            if (!File.Exists(file)) return true;        // reported as missing elsewhere
            string r = Real(root), p = Real(file);
            return r != null && p != null && Under(r, p);
        }

        static bool Under(string root, string file)
        {
            return file.StartsWith(root.TrimEnd('\\') + "\\", StringComparison.OrdinalIgnoreCase);
        }

        static string Real(string path)
        {
            using (var h = CreateFile(path, 0, 7, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero))
            {
                if (h.IsInvalid) return null;
                var sb = new StringBuilder(33000);
                uint n = GetFinalPathNameByHandle(h, sb, (uint)sb.Capacity, 0);
                return n == 0 || n > sb.Capacity ? null : sb.ToString();
            }
        }

        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern SafeFileHandle CreateFile(string n, uint access, uint share, IntPtr sa, uint create, uint flags, IntPtr t);
        [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern uint GetFinalPathNameByHandle(SafeFileHandle h, StringBuilder s, uint n, uint flags);
    }
}
