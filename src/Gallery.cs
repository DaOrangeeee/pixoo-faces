using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    public sealed class GalleryFace
    {
        public string Id, Name, Description, Category, Author, Kind, Added, PreviewPath;
        public int Revision;
        public List<string> Needs;
        public List<GalleryFile> Files;
        public long Bytes;
        /// <summary>Set for faces people shared through the app. They arrive as one zip, and Files stays empty until then.</summary>
        public GalleryFile Zip, Picture;
    }

    public sealed class GalleryFile { public string Path, Sha256; public long Size; }

    public enum InstallState { NotInstalled, Installed, UpdateReady }

    /// <summary>The message is written for the person using the app.</summary>
    public sealed class GalleryException : Exception
    {
        public GalleryException(string message) : base(message) { }
        public GalleryException(string message, Exception inner) : base(message, inner) { }
    }

    /// <summary>
    /// Faces made by other people, kept in this project's GitHub repo. Reads the list, shows previews and installs.
    /// Everything that arrives is checked as if a stranger had sent it. Nothing here runs a face.
    /// </summary>
    public sealed class Gallery
    {
        // written out, because the owner's tools use this file without the updater
        const string Home = "https://raw.githubusercontent.com/DaOrangeeee/pixoo-faces/main/gallery/";
        /// <summary>Written into each installed face, so the app knows where it came from and what was in it.</summary>
        public const string Marker = ".from-gallery.json";
        const string Work = ".pixoo-gallery-work";      // has no face.json of its own, so it is never listed as a face
        const int MostIndex = 4 << 20;

        readonly string root, cache;
        readonly object gate = new object();
        readonly Dictionary<string, WeakReference> pictures = new Dictionary<string, WeakReference>();
        readonly Dictionary<string, object> loading = new Dictionary<string, object>();
        List<GalleryFace> list; DateTime listAt; bool fromCache;

        /// <summary>Downloads a shared face's zip or picture: path, most bytes, most seconds.</summary>
        public Func<string, long, int, byte[]> SharedFile;

        internal static Action<string> Step = null;            // lets the tests interrupt an install at the worst moments
        internal static int MoveWaitMs = 6000;

        static Gallery() { ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12; }

        /// <summary>The other address is for the automated tests and only works on this PC. It stands for the gallery folder.</summary>
        public Gallery(string dataFolder, string testServer)
        {
            Uri u;
            bool test = testServer != null && Uri.TryCreate(testServer, UriKind.Absolute, out u) && u.IsLoopback && u.Scheme == "http";
            root = test ? testServer.TrimEnd('/') + "/" : Home;
            cache = Path.Combine(dataFolder, "Gallery");
        }

        /// <summary>True when the gallery could not be reached and the list is the last good copy.</summary>
        public bool FromCache { get { lock (gate) return fromCache; } }

        // ---------------- the list ----------------

        /// <summary>The faces in the gallery. Without fresh, a list from the last ten minutes is good enough.</summary>
        public List<GalleryFace> Load(bool fresh)
        {
            lock (gate) if (!fresh && list != null && !fromCache && DateTime.UtcNow - listAt < TimeSpan.FromMinutes(10)) return new List<GalleryFace>(list);
            string kept = Path.Combine(cache, "index.json");
            List<GalleryFace> now; bool old = false;
            try
            {
                var bytes = Get("index.json", MostIndex, 45);
                now = GalleryRules.ReadIndex(bytes, false);
                Keep(kept, bytes);
                Tidy(now, "previews");
            }
            catch (GalleryException e)
            {
                Log.Write("Gallery: " + e.Message);
                try { now = GalleryRules.ReadIndex(File.ReadAllBytes(kept), false); old = true; }
                catch (GalleryException) { throw e; }
                catch (IOException) { throw e; }
                catch (UnauthorizedAccessException) { throw e; }
            }
            lock (gate) { list = now; listAt = DateTime.UtcNow; fromCache = old; return new List<GalleryFace>(now); }
        }

        static void Keep(string file, byte[] bytes)
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(file));
                SafeFile.Write(file, bytes);
            }
            catch (IOException e) { Log.Write("Gallery copy not kept: " + e.Message); }
            catch (UnauthorizedAccessException e) { Log.Write("Gallery copy not kept: " + e.Message); }
        }

        static void TryDelete(string file) { try { File.Delete(file); } catch (IOException) { } catch (UnauthorizedAccessException) { } }

        /// <summary>Drops kept previews of faces that are no longer in the gallery.</summary>
        public void Tidy(List<GalleryFace> faces, string folder)
        {
            try
            {
                string d = Path.Combine(cache, folder);
                if (!Directory.Exists(d)) return;
                var wanted = new HashSet<string>(faces.Select(f => PreviewFile(f).Sha256));
                foreach (var p in Directory.GetFiles(d)) if (!wanted.Contains(Path.GetFileName(p)) && File.GetLastWriteTimeUtc(p) < DateTime.UtcNow.AddHours(-1)) TryDelete(p);
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        // ---------------- previews ----------------

        static GalleryFile PreviewFile(GalleryFace f) { return f.Picture ?? f.Files.First(x => x.Path == f.PreviewPath); }

        /// <summary>The picture for a card, or null. May take a while, so call it away from the window's thread.</summary>
        public FaceImage Preview(GalleryFace f)
        {
            try
            {
                GalleryRules.Validate(f);
                var file = PreviewFile(f); object one;
                lock (gate) if (!loading.TryGetValue(file.Sha256, out one)) loading[file.Sha256] = one = new object();
                lock (one)      // two cards asking for the same picture download it once
                {
                    WeakReference w; FaceImage got = null;
                    lock (gate) if (pictures.TryGetValue(file.Sha256, out w)) got = w.Target as FaceImage;
                    if (got != null) return got;
                    string kept = Path.Combine(cache, f.Zip != null ? "shared" : "previews", file.Sha256);
                    byte[] bytes = null;
                    try { if (File.Exists(kept) && new FileInfo(kept).Length == file.Size) bytes = File.ReadAllBytes(kept); } catch (IOException) { } catch (UnauthorizedAccessException) { }
                    if (bytes == null || GalleryRules.Sha(bytes) != file.Sha256) { bytes = Fetch(f, file, 60); Keep(kept, bytes); }
                    string bad = GalleryRules.PictureProblem(bytes);
                    if (bad != null) throw new GalleryException(bad);
                    got = FaceImage.Decode(bytes);
                    lock (gate) pictures[file.Sha256] = new WeakReference(got);
                    return got;
                }
            }
            catch (GalleryException e) { Log.Write("Gallery preview: " + e.Message); }
            catch (InvalidDataException e) { Log.Write("Gallery preview: " + e.Message); }
            return null;
        }

        // ---------------- downloads ----------------

        byte[] Fetch(GalleryFace f, GalleryFile file, int seconds)
        {
            var b = f.Zip != null ? SharedFile(file.Path, file.Size, seconds) : Get("faces/" + f.Id + "/" + string.Join("/", file.Path.Split('/').Select(Uri.EscapeDataString)), file.Size, seconds);
            if (b.Length != file.Size || GalleryRules.Sha(b) != file.Sha256)
                throw new GalleryException("A file of this face did not arrive as expected (" + file.Path + "). Nothing was changed. Try again in a few minutes.");
            return b;
        }

        byte[] Get(string relative, long most, int seconds)
        {
            var clock = Stopwatch.StartNew();
            try
            {
                var q = (HttpWebRequest)WebRequest.Create(root + relative);
                q.UserAgent = "PixooFaces"; q.Timeout = 20000; q.ReadWriteTimeout = 20000;
                q.AllowAutoRedirect = false;            // GitHub serves these directly, so being sent elsewhere is wrong
                q.ServicePoint.ConnectionLimit = Math.Max(6, q.ServicePoint.ConnectionLimit);
                using (var r = (HttpWebResponse)q.GetResponse())
                {
                    if (r.StatusCode != HttpStatusCode.OK) throw new GalleryException("The gallery gave an unexpected answer. Try again later.");
                    using (var s = r.GetResponseStream()) using (var ms = new MemoryStream())
                    {
                        var b = new byte[65536]; int n;
                        while ((n = s.Read(b, 0, b.Length)) > 0)
                        {
                            ms.Write(b, 0, n);
                            if (ms.Length > most) throw new GalleryException("A download from the gallery is larger than it should be. Nothing was changed.");
                            if (clock.Elapsed.TotalSeconds > seconds) throw new GalleryException("The gallery is answering too slowly. Try again later.");
                        }
                        if (r.ContentLength >= 0 && ms.Length < r.ContentLength) throw new GalleryException("The download was cut off. Nothing was changed. Try again.");
                        return ms.ToArray();
                    }
                }
            }
            catch (WebException e)
            {
                var a = e.Response as HttpWebResponse;
                if (a != null) using (a)
                    throw new GalleryException(a.StatusCode == HttpStatusCode.NotFound ? "This isn't in the gallery right now. It may be being updated. Try again in a few minutes." : "The gallery has a problem right now (" + (int)a.StatusCode + "). Try again later.", e);
                throw new GalleryException("The gallery could not be reached. Check your internet connection.", e);
            }
            catch (IOException e) { throw new GalleryException("The download was cut off. Nothing was changed. Try again.", e); }
        }

        // ---------------- what is installed ----------------

        sealed class Installed { public string Folder; public int Revision; public Dictionary<string, string> Files; }

        static Installed ReadMarker(string folder)
        {
            try
            {
                string p = Path.Combine(folder, Marker);
                if (!File.Exists(p) || (File.GetAttributes(folder) & FileAttributes.ReparsePoint) != 0) return null;
                var j = GalleryRules.Json(File.ReadAllBytes(p)) as Dictionary<string, object>; object id, rev, files;
                if (j == null || !j.TryGetValue("id", out id) || !j.TryGetValue("revision", out rev) || !(rev is int) || !j.TryGetValue("files", out files) || !(files is Dictionary<string, object>)) return null;
                var r = new Installed { Folder = folder, Revision = (int)rev, Files = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase) };
                foreach (var f in (Dictionary<string, object>)files) r.Files[f.Key] = f.Value as string;
                r.Files["\n id"] = id as string;        // no file can have this name
                return r;
            }
            catch (GalleryException) { return null; }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
        }

        static Installed Find(string id, string faces)
        {
            Func<string, Installed> look = p => { var m = ReadMarker(p); return m != null && m.Files["\n id"] == id ? m : null; };
            var first = look(Path.Combine(faces, id));
            if (first != null) return first;
            try { return Directory.GetDirectories(faces).Where(d => Path.GetFileName(d) != Work).OrderBy(d => d, StringComparer.OrdinalIgnoreCase).Select(look).FirstOrDefault(m => m != null); }
            catch (IOException) { return null; }
            catch (UnauthorizedAccessException) { return null; }
        }

        /// <summary>True when the person changed or added a file. Missing files are no loss, so they don't count.</summary>
        static bool Changed(Installed m)
        {
            try
            {
                foreach (var p in Everything(m.Folder, ""))
                {
                    string name = Path.GetFileName(p).ToLowerInvariant(), sha;
                    if (p == Marker || name == "thumbs.db" || name == "desktop.ini" || p.IndexOf("__pycache__/", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                    if (!m.Files.TryGetValue(p, out sha) || GalleryRules.Sha(File.ReadAllBytes(Path.Combine(m.Folder, p))) != sha) return true;
                }
                return false;
            }
            catch (IOException) { return true; }        // when in doubt, it is kept
            catch (UnauthorizedAccessException) { return true; }
        }

        /// <summary>True for a face that was added from the gallery and not changed since.</summary>
        public static bool CameFromGallery(string faceFolder) { var m = ReadMarker(faceFolder); return m != null && !Changed(m); }

        static bool Complete(Installed m) { return m.Files.Keys.All(k => k == "\n id" || File.Exists(Path.Combine(m.Folder, k))); }

        /// <summary>Paths of all files, with / between folders. A link counts as one file and is not followed.</summary>
        static IEnumerable<string> Everything(string folder, string under)
        {
            foreach (var p in Directory.GetFiles(folder)) yield return under + Path.GetFileName(p);
            foreach (var p in Directory.GetDirectories(folder))
            {
                string n = under + Path.GetFileName(p);
                if ((File.GetAttributes(p) & FileAttributes.ReparsePoint) != 0) yield return n;
                else foreach (var x in Everything(p, n + "/")) yield return x;
            }
        }

        public InstallState StateOf(GalleryFace f, string facesFolder)
        {
            if (!GalleryRules.GoodId(f.Id) || !Directory.Exists(facesFolder)) return InstallState.NotInstalled;
            return State(f, Find(f.Id, facesFolder));
        }

        static InstallState State(GalleryFace f, Installed m)
        {
            if (m == null || !File.Exists(Path.Combine(m.Folder, "face.json"))) return InstallState.NotInstalled;
            return m.Revision < f.Revision ? InstallState.UpdateReady : InstallState.Installed;
        }

        /// <summary>The state of many faces at once. Looks at each installed face only once, so it is quick enough for a window.</summary>
        public Dictionary<string, InstallState> StatesOf(IEnumerable<GalleryFace> faces, string facesFolder)
        {
            var have = new Dictionary<string, Installed>();
            try
            {
                if (Directory.Exists(facesFolder)) foreach (var d in Directory.GetDirectories(facesFolder).Where(d => Path.GetFileName(d) != Work).OrderBy(d => d, StringComparer.OrdinalIgnoreCase))
                {
                    var m = ReadMarker(d); if (m == null) continue;
                    string id = m.Files["\n id"] ?? "";
                    if (!have.ContainsKey(id) || string.Equals(Path.GetFileName(d), id, StringComparison.OrdinalIgnoreCase)) have[id] = m;
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            var r = new Dictionary<string, InstallState>();
            foreach (var f in faces) { Installed m; have.TryGetValue(f.Id, out m); r[f.Id] = State(f, m); }
            return r;
        }

        /// <summary>The name of the folder the face is in, which can differ from its id, or null.</summary>
        public string InstalledFolder(GalleryFace f, string facesFolder)
        {
            var m = GalleryRules.GoodId(f.Id) && Directory.Exists(facesFolder) ? Find(f.Id, facesFolder) : null;
            return m == null ? null : Path.GetFileName(m.Folder);
        }

        /// <summary>True when installing the face again will first set the person's own changed version aside as a copy.</summary>
        public bool HasOwnChanges(GalleryFace f, string facesFolder)
        {
            var m = GalleryRules.GoodId(f.Id) && Directory.Exists(facesFolder) ? Find(f.Id, facesFolder) : null;
            return m != null && Changed(m);
        }

        // ---------------- installing ----------------

        /// <summary>
        /// Downloads and checks a face, then puts it in the Faces folder in one step. Also updates one that is there.
        /// Returns its folder name. Run it away from the window's thread.
        /// </summary>
        public string Install(GalleryFace f, string facesFolder)
        {
            GalleryRules.Validate(f);
            if (!Directory.Exists(facesFolder)) throw new GalleryException("The Faces folder is missing: " + facesFolder);
            facesFolder = Path.GetFullPath(facesFolder);
            try
            {
                Recover(facesFolder);
                var have = Find(f.Id, facesFolder);
                if (Same(have, f)) return Path.GetFileName(have.Folder);
                if (f.Zip != null) return InstallShared(f, facesFolder);
                // All of it is held and checked in memory (10 MB at most) before the first file is written.
                var files = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase);
                var clock = Stopwatch.StartNew();
                foreach (var x in f.Files)
                {
                    int left = 300 - (int)clock.Elapsed.TotalSeconds;
                    if (left <= 0) throw new GalleryException("The gallery is answering too slowly. Try again later.");
                    files[x.Path] = Fetch(f, x, left);
                }
                string wrong = GalleryRules.Structure(files, f.Kind);
                if (wrong != null) throw new GalleryException("This face can't be installed. " + wrong);
                return Place(f, files, facesFolder);
            }
            catch (IOException e) { Log.Write("Gallery install: " + e); throw new GalleryException("The face could not be saved: " + e.Message, e); }
            catch (UnauthorizedAccessException e) { Log.Write("Gallery install: " + e); throw new GalleryException("Windows did not allow saving to the Faces folder. Nothing was changed.", e); }
        }

        static string Place(GalleryFace f, Dictionary<string, byte[]> files, string facesFolder)
        {
            At("downloaded");
            using (var m = Lock(facesFolder))
            {
                if (!Take(m, 60000)) throw new GalleryException("Another face is being installed. Try again in a moment.");
                try { return PutInPlace(f, files, facesFolder); }
                finally { m.ReleaseMutex(); }
            }
        }

        /// <summary>The zip must be exactly the one that was approved, and its files must follow every rule of the gallery.</summary>
        string InstallShared(GalleryFace f, string facesFolder)
        {
            var files = GalleryRules.ReadZip(new MemoryStream(Fetch(f, f.Zip, 300)));
            var wrong = GalleryRules.Problems(files);
            if (wrong.Count > 0) throw new GalleryException("This face can't be installed. " + wrong[0]);
            var real = GalleryRules.Describe(f.Id, files);
            if (real.Kind != f.Kind) throw new GalleryException("This face can't be installed. The gallery describes it wrongly.");
            real.Revision = f.Revision; real.Added = f.Added; real.Zip = f.Zip;
            GalleryRules.ValidateFiles(real);
            return Place(real, files, facesFolder);
        }

        static bool Same(Installed have, GalleryFace f) { return have != null && (have.Revision > f.Revision || have.Revision == f.Revision && Complete(have) && !Changed(have)); }

        static void At(string step) { var s = Step; if (s != null) s(step); }

        static string PutInPlace(GalleryFace f, Dictionary<string, byte[]> files, string faces)
        {
            CleanWork(faces);
            var have = Find(f.Id, faces);
            if (Same(have, f)) return Path.GetFileName(have.Folder);        // another install was quicker
            string work = Path.Combine(faces, Work), fresh = Path.Combine(work, "new"), old = Path.Combine(work, "old");
            try
            {
                Directory.CreateDirectory(fresh);
                try { File.SetAttributes(work, File.GetAttributes(work) | FileAttributes.Hidden); } catch (IOException) { } catch (UnauthorizedAccessException) { }
                foreach (var x in files)
                {
                    string to = Path.GetFullPath(Path.Combine(fresh, x.Key.Replace('/', '\\')));
                    if (!to.StartsWith(fresh + "\\", StringComparison.OrdinalIgnoreCase)) throw new GalleryException("This face can't be installed. It has a file outside its folder.");
                    Directory.CreateDirectory(Path.GetDirectoryName(to));
                    File.WriteAllBytes(to, x.Value);
                    At("one written");
                }
                File.WriteAllText(Path.Combine(fresh, Marker), GalleryRules.Write(new Dictionary<string, object> {
                    { "about", "Pixoo Faces wrote this. It says which gallery face this is, so the app can offer updates." },
                    { "id", f.Id }, { "revision", f.Revision }, { "files", f.Files.ToDictionary(x => x.Path, x => (object)x.Sha256) } }));
                // antivirus programs sometimes remove a file right after it is written
                foreach (var x in f.Files) if (GalleryRules.Sha(File.ReadAllBytes(Path.Combine(fresh, x.Path))) != x.Sha256) throw new GalleryException("A file changed while it was being saved. Nothing was changed.");
                At("written");

                if (have == null)
                {
                    for (int n = 1; ; n++)
                    {
                        string first = FolderFor(f), name = n == 1 ? first : first + "-" + n, to = Path.Combine(faces, name);
                        if (Taken(to)) continue;
                        try { Move(fresh, to); } catch (IOException) { if (Taken(to) && n < 1000) continue; throw; }
                        At("in place");
                        return name;
                    }
                }

                string mine = Path.GetFileName(have.Folder);
                File.WriteAllText(Path.Combine(work, "plan.txt"), mine);
                try { Move(have.Folder, old); }
                catch (IOException e) { throw new GalleryException("This face is in use. Show another face, close its files, and try again. Nothing was changed.", e); }
                catch (UnauthorizedAccessException e) { throw new GalleryException("This face is in use. Show another face, close its files, and try again. Nothing was changed.", e); }
                At("old out");
                Move(fresh, have.Folder);       // if this fails, CleanWork puts the old one back
                At("in place");
                return mine;
            }
            finally { CleanWork(faces); }
        }

        /// <summary>Moving a folder fails while anything reads a file in it, such as antivirus, so it tries for a while.</summary>
        static void Move(string from, string to)
        {
            for (var t = Stopwatch.StartNew(); ; Thread.Sleep(100))
                try { Directory.Move(from, to); return; }
                catch (IOException) { if (t.ElapsedMilliseconds > MoveWaitMs || Taken(to) || !Directory.Exists(from)) throw; }
                catch (UnauthorizedAccessException) { if (t.ElapsedMilliseconds > MoveWaitMs || Taken(to)) throw; }
        }

        /// <summary>The folder name a face gets if it is free. A shared face's id is a long number, so it gets its name.</summary>
        public static string FolderFor(GalleryFace f) { return f.Zip != null ? GalleryRules.Slug(f.Name) : f.Id; }

        static bool Taken(string path) { return Directory.Exists(path) || File.Exists(path); }

        static string FreeName(string faces, string name)
        {
            for (int n = 1; ; n++) { string x = n == 1 ? name : name + "-" + n; if (!Taken(Path.Combine(faces, x))) return x; }
        }

        static Mutex Lock(string faces) { return new Mutex(false, "Local\\PixooFaces-gallery-" + GalleryRules.Sha(Encoding.UTF8.GetBytes(Path.GetFullPath(faces).TrimEnd('\\').ToLowerInvariant())).Substring(0, 24)); }

        static bool Take(Mutex m, int ms) { try { return m.WaitOne(ms); } catch (AbandonedMutexException) { return true; } }

        /// <summary>
        /// If the PC or the app stopped in the middle of an update, puts the face back. Call it when the app starts,
        /// before the Faces folder is read. Does nothing when there is nothing to do.
        /// </summary>
        public static void Recover(string facesFolder)
        {
            try
            {
                if (!Directory.Exists(Path.Combine(facesFolder, Work))) return;
                using (var m = Lock(facesFolder))
                {
                    if (!Take(m, 0)) return;            // an install is busy there right now
                    try { CleanWork(facesFolder); } finally { m.ReleaseMutex(); }
                }
            }
            catch (IOException e) { Log.Write("Gallery recovery: " + e.Message); }
            catch (UnauthorizedAccessException e) { Log.Write("Gallery recovery: " + e.Message); }
        }

        /// <summary>
        /// Ends an install, whether it worked or not: the old version goes back if nothing took its place, is kept as a
        /// copy if the person had changed it, and is deleted otherwise. Only called while holding the lock.
        /// </summary>
        static void CleanWork(string faces)
        {
            string work = Path.Combine(faces, Work), old = Path.Combine(work, "old"), plan = Path.Combine(work, "plan.txt");
            if (!Directory.Exists(work)) return;
            try
            {
                if (Directory.Exists(old))
                {
                    string name = File.Exists(plan) ? File.ReadAllText(plan).Trim() : "";
                    if (name == "" || name != Path.GetFileName(name) || name.Trim('.', ' ') == "") name = FreeName(faces, "recovered-face");
                    if (!Taken(Path.Combine(faces, name))) Move(old, Path.Combine(faces, name));
                    else
                    {
                        var m = ReadMarker(old);
                        if (m != null && !Changed(m)) DeleteFolder(old);
                        else
                        {
                            TryDelete(Path.Combine(old, Marker));       // from now on it is the person's own face
                            CallItACopy(Path.Combine(old, "face.json"));
                            string to = FreeName(faces, name + "-my-copy");
                            Move(old, Path.Combine(faces, to));
                            Log.Write("Gallery: the changed version of " + name + " was kept as " + to);
                        }
                    }
                }
                string fresh = Path.Combine(work, "new");
                if (Directory.Exists(fresh)) DeleteFolder(fresh);
                File.Delete(plan);
                Directory.Delete(work);
            }
            catch (IOException e) { Log.Write("Gallery clean-up, will try again: " + e.Message); }
            catch (UnauthorizedAccessException e) { Log.Write("Gallery clean-up, will try again: " + e.Message); }
        }

        /// <summary>The marker goes last, so a half-deleted folder is still known to hold nothing of the person's.</summary>
        static void DeleteFolder(string folder)
        {
            foreach (var p in Everything(folder, "").ToList())
            {
                string full = Path.Combine(folder, p);
                if (p == Marker) continue;
                if (Directory.Exists(full)) { Directory.Delete(full); continue; }       // a link: only the link goes
                File.SetAttributes(full, FileAttributes.Normal); File.Delete(full);
            }
            Directory.Delete(folder, true);
        }

        /// <summary>Adds "(my copy)" to the name, and only that, so the two can be told apart in the app.</summary>
        static void CallItACopy(string file)
        {
            try
            {
                var bytes = File.ReadAllBytes(file); string text = GalleryRules.TextOf(bytes);
                var j = GalleryRules.Json(bytes) as Dictionary<string, object>; object name;
                if (j == null || !j.TryGetValue("name", out name) || !(name is string) || ((string)name).EndsWith("(my copy)")) return;
                string changed = new Regex("(\"name\"\\s*:\\s*\"(?:\\\\.|[^\"\\\\])*)\"").Replace(text, "$1 (my copy)\"", 1);
                var k = GalleryRules.Json(Encoding.UTF8.GetBytes(changed)) as Dictionary<string, object>;
                j["name"] = (string)name + " (my copy)";
                if (GalleryRules.Write(j) == GalleryRules.Write(k)) File.WriteAllText(file, changed);
            }
            catch (GalleryException) { }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }

    /// <summary>
    /// The rules for gallery faces. The app, sharing and the owner's tools (tools\gallery-*.ps1) all use these.
    /// </summary>
    public static class GalleryRules
    {
        public const int MostFiles = 30, MostFaces = 5000;
        public const long MostBytes = 10L << 20, MostPreview = 1L << 20, MostZip = 5L << 20;
        public static readonly string[] Categories = { "Sports", "Chat and social", "Time and weather", "Games", "Art", "Other" };
        public static readonly string[] PictureTypes = { ".png", ".jpg", ".jpeg", ".bmp", ".gif" };
        public static readonly string[] ScriptTypes = { ".ps1", ".py", ".bat", ".cmd" };        // no .exe: nobody can read one
        public static readonly string[] TextTypes = { ".json", ".txt", ".md", ".csv" };
        const string Device = @"^(con|prn|aux|nul|com\d|lpt\d)$";

        public static bool GoodId(string id) { return id != null && id.Length <= 40 && Regex.IsMatch(id, @"^[a-z0-9]+(-[a-z0-9]+)*\z") && !Regex.IsMatch(id, Device); }

        /// <summary>A folder name made from a face's name.</summary>
        public static string Slug(string name)
        {
            var plain = name.Normalize(NormalizationForm.FormD).ToLowerInvariant().Where(c => char.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark).ToArray();
            string s = Regex.Replace(new string(plain), "[^a-z0-9]+", "-");
            s = s.Substring(0, Math.Min(40, s.Length)).Trim('-');
            return GoodId(s) ? s : "face";
        }

        /// <summary>Null when a path is safe to create inside a face's folder, else why not.</summary>
        public static string PathProblem(string p)
        {
            if (string.IsNullOrEmpty(p) || p.Length > 120) return "A file has no name, or a very long one.";
            var parts = p.Split('/');
            for (int i = 0; i < parts.Length; i++)
            {
                bool last = i == parts.Length - 1;
                if (parts.Length > 4 || parts[i].Length > 60 || parts[i].Contains("..") || !Regex.IsMatch(parts[i], last ? @"^[A-Za-z0-9_][A-Za-z0-9 _.()+-]*[A-Za-z0-9]\z" : @"^[A-Za-z0-9_]([A-Za-z0-9 _()-]*[A-Za-z0-9_()-])?\z")
                    || Regex.IsMatch(parts[i].Split('.')[0].Trim(), Device, RegexOptions.IgnoreCase))
                    return "The file name \"" + Plain(p) + "\" can't be used. Use plain letters, numbers, spaces, - and _.";
            }
            return Allowed(p) ? null : "The file \"" + Plain(p) + "\" is not a type the gallery takes. It takes pictures, .ps1, .py, .bat and .cmd scripts, and .json, .txt, .md and .csv files.";
        }

        public static bool Allowed(string p) { string x = Ext(p); return PictureTypes.Contains(x) || ScriptTypes.Contains(x) || TextTypes.Contains(x); }
        public static bool IsPicture(string p) { return PictureTypes.Contains(Ext(p)); }
        public static bool IsScript(string p) { return ScriptTypes.Contains(Ext(p)); }
        static string Ext(string p) { int d = p.LastIndexOf('.'); return d < 0 ? "" : p.Substring(d).ToLowerInvariant(); }

        /// <summary>For showing a stranger's text: no control or direction characters, and not too long.</summary>
        public static string Plain(string s)
        {
            s = new string((s ?? "").Select(c => Invisible(c) ? '?' : c).ToArray());
            return s.Length > 160 ? s.Substring(0, 157) + "..." : s;
        }

        static bool Invisible(char c)
        {
            var k = char.GetUnicodeCategory(c);
            return k == UnicodeCategory.Control || k == UnicodeCategory.LineSeparator || k == UnicodeCategory.ParagraphSeparator || k == UnicodeCategory.Format && c != '\u200D';     // that one joins emoji
        }

        public static string Sha(byte[] b) { using (var s = SHA256.Create()) return BitConverter.ToString(s.ComputeHash(b)).Replace("-", "").ToLowerInvariant(); }

        static string WordsProblem(string what, string s, int most, bool must)
        {
            if (s == null || s.Trim() == "") return must ? "The " + what + " is missing." : null;
            if (s.Length > most) return "The " + what + " is too long. " + most + " characters is the most.";
            if (s != s.Trim() || s.Any(Invisible)) return "The " + what + " has characters that can't be used.";
            for (int i = 0; i < s.Length; i++)
                if (char.IsHighSurrogate(s[i]) && i + 1 < s.Length && char.IsLowSurrogate(s[i + 1])) i++;
                else if (char.IsSurrogate(s[i])) return "The " + what + " has characters that can't be used.";
            return null;
        }

        /// <summary>Problems with the words people see, or null.</summary>
        public static string DetailsProblem(string name, string description, string category, string author)
        {
            return WordsProblem("name", name, 40, true) ?? WordsProblem("description", description, 200, true) ?? WordsProblem("author", author, 40, false)
                ?? (Categories.Contains(category) ? null : "Pick a category: " + string.Join(", ", Categories) + ".");
        }

        // ---------------- index.json ----------------

        /// <summary>Checks a listed face as if it came from a stranger. Throws GalleryException.</summary>
        public static void Validate(GalleryFace f)
        {
            string bad = null; DateTime d;
            if (f == null || !GoodId(f.Id)) bad = "Its id can't be used.";
            else bad = DetailsProblem(f.Name, f.Description, f.Category, f.Author);
            if (bad == null && f.Kind != "picture" && f.Kind != "animation" && f.Kind != "script") bad = "Its kind is unknown.";
            if (bad == null && (f.Revision < 1 || f.Revision > 1000000)) bad = "Its revision is wrong.";
            if (bad == null && !DateTime.TryParseExact(f.Added, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out d)) bad = "Its date is wrong.";
            if (bad == null && (f.Needs == null || f.Needs.Count > 10 || f.Needs.Any(n => WordsProblem("need", n, 100, true) != null))) bad = "What it needs is not readable.";
            if (bad == null && f.Zip != null)
            {
                if (!GoodFile(f.Zip, MostZip) || !GoodFile(f.Picture, MostPreview)) bad = "Its files are not described well.";
                if (bad == null) return;
            }
            if (bad != null) throw new GalleryException("This gallery face has a problem. " + bad);
            ValidateFiles(f);
        }

        static bool GoodFile(GalleryFile x, long most) { return x != null && x.Size > 0 && x.Size <= most && Regex.IsMatch(x.Sha256 ?? "", @"^[0-9a-f]{64}\z"); }

        /// <summary>The part of Validate about the list of files.</summary>
        public static void ValidateFiles(GalleryFace f)
        {
            string bad = null;
            if (bad == null && (f.Files == null || f.Files.Count == 0 || f.Files.Count > MostFiles || f.Files.Any(x => x == null))) bad = "It has too many files, or none.";
            if (bad == null)
            {
                long total = 0; var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (var x in f.Files)
                {
                    bad = bad ?? PathProblem(x.Path);
                    if (bad != null) break;
                    if (!seen.Add(x.Path)) bad = "It lists a file twice.";
                    if (x.Size < 0 || x.Size > MostBytes || (total += x.Size) > MostBytes) { bad = "It is larger than 10 MB."; break; }
                    if (x.Sha256 == null || !Regex.IsMatch(x.Sha256, @"^[0-9a-f]{64}\z")) bad = "A file has no proper checksum.";
                }
                if (bad == null && !f.Files.Any(x => x.Path == "face.json")) bad = "It has no face.json.";
                var p = bad == null ? f.Files.FirstOrDefault(x => x.Path == f.PreviewPath) : null;
                if (bad == null && (p == null || !IsPicture(p.Path) || p.Size > MostPreview)) bad = "It has no preview picture, or a very large one.";
                if (bad == null && f.Kind != "script" && f.Files.Any(x => IsScript(x.Path))) bad = "It holds a script but does not say so.";
            }
            if (bad != null) throw new GalleryException("This gallery face has a problem. " + bad);
        }

        /// <summary>Reads index.json. The app leaves out faces that break a rule; strict, for the owner's tool, refuses them.</summary>
        public static List<GalleryFace> ReadIndex(byte[] bytes, bool strict)
        {
            var j = Json(bytes) as Dictionary<string, object>; object v, faces;
            if (j == null || !j.TryGetValue("version", out v) || !(v is int) || !j.TryGetValue("faces", out faces) || !(faces is object[])) throw new GalleryException("The gallery's list could not be read. Try again later.");
            if ((int)v != 1) throw new GalleryException("The gallery needs a newer version of Pixoo Faces.");
            var all = (object[])faces; var r = new List<GalleryFace>(); var ids = new HashSet<string>();
            if (all.Length > MostFaces) throw new GalleryException("The gallery's list is too long.");
            foreach (var x in all)
                try
                {
                    var f = Entry(x as Dictionary<string, object>);
                    Validate(f);
                    if (!ids.Add(f.Id)) throw new GalleryException("The id " + f.Id + " is used twice.");
                    r.Add(f);
                }
                catch (GalleryException e) { if (strict) throw; Log.Write("Gallery face left out: " + e.Message); }
            if (r.Count == 0 && all.Length > 0) throw new GalleryException("The gallery's list could not be read. Try again later.");
            return r;
        }

        static GalleryFace Entry(Dictionary<string, object> j)
        {
            if (j == null) throw new GalleryException("A face in the list is not readable.");
            object rev, needs, files;
            j.TryGetValue("revision", out rev); j.TryGetValue("needs", out needs); j.TryGetValue("files", out files);
            var f = new GalleryFace { Id = Str(j, "id"), Name = Str(j, "name"), Description = Str(j, "description"), Category = Str(j, "category"), Author = Str(j, "author") ?? "", Kind = Str(j, "kind"), Added = Str(j, "added"), PreviewPath = Str(j, "preview"), Revision = rev is int ? (int)rev : 0, Needs = new List<string>(), Files = new List<GalleryFile>() };
            foreach (var n in needs as object[] ?? new object[0]) f.Needs.Add(n as string);
            var fs = files as object[] ?? new object[0];
            if (fs.Length > MostFiles) throw new GalleryException("The face " + Plain(f.Id) + " has too many files.");
            foreach (var o in fs)
            {
                var x = o as Dictionary<string, object>; object size = null;
                if (x != null) x.TryGetValue("size", out size);
                if (!(size is int)) throw new GalleryException("The face " + Plain(f.Id) + " has a file without a size.");
                f.Files.Add(new GalleryFile { Path = Str(x, "path"), Size = (int)size, Sha256 = (Str(x, "sha256") ?? "").ToLowerInvariant() });
                f.Bytes += (int)size;
            }
            return f;
        }

        static string Str(Dictionary<string, object> j, string key) { object v; return j.TryGetValue(key, out v) ? v as string : null; }

        /// <summary>The list entry for a face's files. For the owner's tool, after Problems found nothing.</summary>
        public static GalleryFace Describe(string id, Dictionary<string, byte[]> files)
        {
            var j = (Dictionary<string, object>)Json(files["face.json"]); object g, keys, rev; string script = Str(j, "script");
            j.TryGetValue("gallery", out g); j.TryGetValue("keys", out keys);
            var own = g as Dictionary<string, object> ?? new Dictionary<string, object>(); own.TryGetValue("revision", out rev);
            string picture = Ref(files, Str(j, "picture"));
            var f = new GalleryFace { Id = id, Name = Str(j, "name"), Description = Str(j, "description"), Category = Str(j, "category"), Author = Str(j, "author") ?? "", Added = Str(own, "added"), Revision = rev is int ? (int)rev : 0, Needs = new List<string>(), Files = new List<GalleryFile>() };
            f.Kind = script != null ? "script" : FaceImage.Decode(files[picture]).SourceFrames > 1 ? "animation" : "picture";
            f.PreviewPath = Ref(files, Str(j, "preview")) ?? picture;
            foreach (var k in keys as object[] ?? new object[0])
            {
                var d = k as Dictionary<string, object>;
                string name = d == null ? (string)k : Str(d, "name"), label = d == null ? null : Str(d, "label");
                f.Needs.Add(string.IsNullOrWhiteSpace(label) ? char.ToUpperInvariant(name[0]) + name.Substring(1).ToLowerInvariant().Replace('_', ' ') : label.Trim());
            }
            foreach (var x in files.OrderBy(x => x.Key, StringComparer.Ordinal)) { f.Files.Add(new GalleryFile { Path = x.Key, Size = x.Value.Length, Sha256 = Sha(x.Value) }); f.Bytes += x.Value.Length; }
            return f;
        }

        /// <summary>Notes the date and revision at the end of face.json, where Describe finds them. For the owner's tool.</summary>
        public static void Stamp(Dictionary<string, byte[]> files, string added, int revision)
        {
            var j = new Dictionary<string, object>();
            foreach (var x in (Dictionary<string, object>)Json(files["face.json"])) if (x.Key != "gallery") j[x.Key] = x.Value;
            j["gallery"] = new Dictionary<string, object> { { "added", added }, { "revision", revision } };
            files["face.json"] = Encoding.UTF8.GetBytes(Write(j));
        }

        public static string WriteIndex(IEnumerable<GalleryFace> faces)
        {
            return Write(new Dictionary<string, object> { { "version", 1 }, { "faces", faces.OrderBy(f => f.Id, StringComparer.Ordinal).Select(f => (object)new Dictionary<string, object> {
                { "id", f.Id }, { "name", f.Name }, { "description", f.Description }, { "category", f.Category }, { "author", f.Author }, { "kind", f.Kind }, { "added", f.Added }, { "revision", f.Revision }, { "needs", f.Needs },
                { "files", f.Files.Select(x => (object)new Dictionary<string, object> { { "path", x.Path }, { "size", x.Size }, { "sha256", x.Sha256 } }).ToList() }, { "preview", f.PreviewPath } }).ToList() } });
        }

        // ---------------- a face's files ----------------

        /// <summary>The file a face.json field means, spelled as in the list, or null.</summary>
        public static string Ref(Dictionary<string, byte[]> files, string value)
        {
            if (value == null) return null;
            string p = value.Trim().Replace('\\', '/');
            return files.Keys.FirstOrDefault(k => string.Equals(k, p, StringComparison.OrdinalIgnoreCase));
        }

        /// <summary>Files that face.json names, as field and value. Lists of choices in a file count too.</summary>
        public static List<KeyValuePair<string, string>> Refs(Dictionary<string, object> j)
        {
            var r = new List<KeyValuePair<string, string>>(); object o;
            foreach (var k in new[] { "picture", "script", "preview", "guide" }) if (j.TryGetValue(k, out o) && o != null && !(o is string && ((string)o).Trim() == "")) r.Add(new KeyValuePair<string, string>(k, o as string ?? "?"));
            if (j.TryGetValue("settings", out o) && o is object[])
                foreach (var s in ((object[])o).OfType<Dictionary<string, object>>()) if (Str(s, "options") != null) r.Add(new KeyValuePair<string, string>("options", Str(s, "options")));
            return r;
        }

        /// <summary>What must hold before a face may be placed in the Faces folder, or null. kind may be null.</summary>
        public static string Structure(Dictionary<string, byte[]> files, string kind)
        {
            byte[] b; Dictionary<string, object> j = null;
            if (files.TryGetValue("face.json", out b)) try { j = Json(b) as Dictionary<string, object>; } catch (GalleryException) { }
            if (j == null) return "Its face.json is missing or broken.";
            var refs = Refs(j);
            bool script = refs.Any(r => r.Key == "script"), picture = refs.Any(r => r.Key == "picture");
            if (script == picture) return "Its face.json needs a picture or a script, and not both.";
            if (kind != null && script != (kind == "script")) return "The gallery describes it wrongly.";
            foreach (var r in refs)
            {
                string p = Ref(files, r.Value);
                if (p == null) return "Its face.json names a file that isn't there (" + r.Key + ").";
                if (r.Key == "script" ? !IsScript(p) : r.Key == "guide" ? Ext(p) != ".txt" : r.Key == "options" ? Ext(p) != ".json" : !IsPicture(p)) return "Its face.json names the wrong type of file (" + r.Key + ").";
                if (r.Key == "picture" || r.Key == "preview") { string bad = PictureProblem(files[p]); if (bad != null) return Plain(p) + ": " + bad; }
            }
            return !script && files.Keys.Any(IsScript) ? "It is a picture but also holds a script." : null;
        }

        /// <summary>Everything that keeps a face out of the gallery. An empty list means it may go in.</summary>
        public static List<string> Problems(Dictionary<string, byte[]> files)
        {
            var r = new List<string>(); string s; object o, s2;
            if (files.Count > MostFiles) r.Add("It has " + files.Count + " files. " + MostFiles + " is the most.");
            if (files.Values.Sum(x => (long)x.Length) > MostBytes) r.Add("It is larger than 10 MB.");
            foreach (var x in files)
            {
                if ((s = PathProblem(x.Key)) != null) r.Add(s);
                else if (IsPicture(x.Key)) { if ((s = PictureProblem(x.Value)) != null) r.Add(x.Key + ": " + s); }
                else if (TextOf(x.Value).Contains('\0')) r.Add(x.Key + " is not plain text.");
            }
            if (r.Count > 0) return r;
            foreach (var x in files.Where(x => IsScript(x.Key)))
            {
                int line = Array.FindIndex(TextOf(x.Value).Split('\n'), l => Regex.IsMatch(l, @"(^|[^\w.])\.\.[\\/]")) + 1;
                if (line > 0) r.Add(x.Key + ", line " + line + ": the script uses a file outside its own folder (\"..\"), which other people won't have. Copy that file into the face's folder.");
            }
            if ((s = Structure(files, null)) != null) { r.Add(s); return r; }
            var j = (Dictionary<string, object>)Json(files["face.json"]);
            if ((s = DetailsProblem(Str(j, "name"), Str(j, "description"), Str(j, "category"), Str(j, "author"))) != null) r.Add(s);
            string shown = Ref(files, Str(j, "preview")) ?? Ref(files, Str(j, "picture"));
            if (shown == null) r.Add("It needs a preview picture, so people can see it in the gallery.");
            else if (files[shown].Length > MostPreview) r.Add("Its preview picture is larger than 1 MB.");
            foreach (var n in new[] { "every", "alertSeconds" })
                if (j.TryGetValue(n, out o) && o != null && !(Number(o) >= 1 && Number(o) <= (n == "every" ? 604800 : 60))) r.Add("\"" + n + "\" in face.json is out of range.");
            var names = new HashSet<string>();
            if (j.TryGetValue("keys", out o) && o != null)
            {
                var a = o as object[];
                if (a == null || a.Length > 10 || !a.All(k => { var d = k as Dictionary<string, object>; string l = d == null ? null : Str(d, "label"); return GoodName(d == null ? k as string : Str(d, "name"), names) && WordsProblem("label", l == null ? null : l.Trim(), 100, false) == null; }))
                    r.Add("\"keys\" in face.json should be a list of at most 10 names in capitals.");
            }
            if (j.TryGetValue("settings", out o) && o != null)
            {
                var a = o as object[];
                if (a == null || a.Length > 12 || !a.All(k => { var d = k as Dictionary<string, object>; return d != null && GoodName(Str(d, "name"), names) && new[] { "text", "choice", "number", "switch" }.Contains(Str(d, "type")); }))
                    r.Add("\"settings\" in face.json should be a list of at most 12, each with a name in capitals and a type.");
            }
            if (r.Count == 0 && j.TryGetValue("buttons", out o) && o != null)
            {
                string wrong; var made = j.TryGetValue("settings", out s2) && s2 is object[] ? ((object[])s2).OfType<Dictionary<string, object>>().Select(d => new FaceSetting { Name = Str(d, "name"), Type = Str(d, "type") ?? "text" }).ToList() : new List<FaceSetting>();
                var b = FaceButton.Read(o, made, out wrong); if (wrong != null) r.Add(wrong);
                else foreach (var one in b) if ((s = WordsProblem("label", Regex.Replace(one.Label, @"[{}_]", " ").Trim(), 60, false)) != null) { r.Add(s); break; }
            }
            return r;
        }

        static bool GoodName(string n, HashSet<string> seen) { return n != null && Regex.IsMatch(n, @"^[A-Z][A-Z0-9_]{0,49}\z") && !n.StartsWith("FACE_") && seen.Add(n); }

        static double Number(object o) { double d; return double.TryParse(Convert.ToString(o, CultureInfo.InvariantCulture), NumberStyles.Float, CultureInfo.InvariantCulture, out d) ? d : double.NaN; }

        /// <summary>Null when the bytes are a picture of a sensible size. Looks at the size before unpacking it.</summary>
        public static string PictureProblem(byte[] b)
        {
            try
            {
                using (var ms = new MemoryStream(b)) using (var i = Image.FromStream(ms, false, false))
                {
                    if ((long)i.Width * i.Height > 16L * 1000 * 1000) return "The picture is too large. 4000 x 4000 is the most.";
                    if (i.RawFormat.Guid == ImageFormat.Gif.Guid && i.GetFrameCount(FrameDimension.Time) > 2000) return "The GIF has too many frames.";
                    if (!new[] { ImageFormat.Png.Guid, ImageFormat.Jpeg.Guid, ImageFormat.Bmp.Guid, ImageFormat.Gif.Guid }.Contains(i.RawFormat.Guid)) return "It is not a PNG, JPG, BMP or GIF.";
                }
                FaceImage.Decode(b);
                return null;
            }
            catch (InvalidDataException e) { return e.Message; }
            catch (Exception) { return "The picture could not be read."; }      // GDI+ uses several exception types for bad files
        }

        /// <summary>Reads a shared zip without trusting its names or sizes. One folder around everything is taken off.</summary>
        public static Dictionary<string, byte[]> ReadZip(string zip) { using (var s = File.OpenRead(zip)) return ReadZip(s); }

        public static Dictionary<string, byte[]> ReadZip(Stream s)
        {
            var r = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase); long total = 0;
            try
            {
                using (var a = new ZipArchive(s, ZipArchiveMode.Read))
                {
                    if (a.Entries.Count > 200) throw new GalleryException("The zip has too many files.");
                    foreach (var e in a.Entries)
                    {
                        string n = e.FullName.Replace('\\', '/');
                        if (n.EndsWith("/") || n.StartsWith("__MACOSX/") || n.EndsWith("/.DS_Store") || n == ".DS_Store") continue;       // folders, and what a Mac adds
                        if (r.ContainsKey(n)) throw new GalleryException("The zip holds the same file twice: " + Plain(n));
                        using (var i = e.Open()) using (var ms = new MemoryStream())
                        {
                            var b = new byte[65536]; int k;
                            while ((k = i.Read(b, 0, b.Length)) > 0) { ms.Write(b, 0, k); if ((total += k) > MostBytes) throw new GalleryException("It is larger than 10 MB."); }
                            r[n] = ms.ToArray();
                        }
                        if (r.Count > MostFiles) throw new GalleryException("It has more than " + MostFiles + " files.");
                    }
                }
            }
            catch (InvalidDataException e) { throw new GalleryException("The zip is damaged or not a zip.", e); }
            string top = r.Count == 0 ? "" : r.Keys.First().Split('/')[0] + "/";
            if (!r.ContainsKey("face.json") && top != "/" && r.Keys.All(k => k.StartsWith(top, StringComparison.OrdinalIgnoreCase) && k.Length > top.Length)) r = r.ToDictionary(x => x.Key.Substring(top.Length), x => x.Value, StringComparer.OrdinalIgnoreCase);
            return r;
        }

        /// <summary>Reads a face folder for the tools. Hidden files and links are not passed over but refused.</summary>
        public static Dictionary<string, byte[]> ReadFolder(string folder)
        {
            var r = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase); long total = 0;
            ReadInto(new DirectoryInfo(folder), "", r, ref total);
            return r;
        }

        static void ReadInto(DirectoryInfo d, string under, Dictionary<string, byte[]> r, ref long total)
        {
            foreach (var i in d.GetFileSystemInfos())
            {
                string n = under + i.Name; var f = i as FileInfo;
                if ((i.Attributes & (FileAttributes.ReparsePoint | FileAttributes.Hidden | FileAttributes.System)) != 0) throw new GalleryException("It holds a hidden file or a link: " + Plain(n));
                if (f == null) { if (under.Split('/').Length > 4) throw new GalleryException("Its folders are too deep."); ReadInto((DirectoryInfo)i, n + "/", r, ref total); continue; }
                if ((total += f.Length) > MostBytes) throw new GalleryException("It is larger than 10 MB.");
                if (r.Count >= MostFiles) throw new GalleryException("It has more than " + MostFiles + " files.");
                r[n] = File.ReadAllBytes(f.FullName);
            }
        }

        // ---------------- private things in files ----------------

        static readonly KeyValuePair<string, Regex>[] Private = new[] {
            P("a webhook address", @"(discord(app)?\.com/api/(v\d+/)?webhooks/\d|hooks\.slack\.com/(services|workflows)/\w|\boffice\.com/webhook|maker\.ifttt\.com/trigger/[^\s""']+/key/\w)"),
            P("a private key", @"-----BEGIN [A-Z ]*PRIVATE KEY"),
            P("a token or key", @"(\bAIza[0-9A-Za-z_-]{30,}|\bgh[pousr]_[A-Za-z0-9]{30,}|\bgithub_pat_\w{20,}|\bglpat-[\w-]{15,}|\bsk-[A-Za-z0-9_-]{20,}|\b[sr]k_live_\w{10,}|\bxox[a-z]-[\w-]{10,}|\bAKIA[0-9A-Z]{16}\b|\bya29\.[\w-]{20,}|\bGOCSPX-[\w-]{20,}|\boauth:[a-z0-9]{25,}|\beyJ[\w-]{10,}\.[\w-]{10,}|(?<![\w-])[A-Za-z0-9_-]{23,28}\.[A-Za-z0-9_-]{6}\.[A-Za-z0-9_-]{27,})"),
            P("a token or key", @"(?i)\b(bearer|bot|basic)\s+(?=[\w.~+/-]*\d)[\w.~+/-]{20,}"),
            P("a token or key in a web address", @"(?i)[?&;](\w*key|\w*token|appid|app_id|auth|secret|client_secret|sig|signature|pass|password)=(?=[\w.~%-]*\d)[\w.~%-]{8,}"),
            P("a password in a web address", @"(?i)\b[a-z][a-z0-9+.-]{0,20}://[^/\s:@""'$%{}]+:[^/\s@""'$%{}]+@"),
            P("a password, token or key", @"(?i)(passw(or)?d|passwd|\bpwd|secret|token|api[_-]?key|access[_-]?key|auth[_-]?key|private[_-]?key|credential)\w*[""']?\]?\s*(=>|[:=])\s*[bru]?[""'](?!(your|my|the|put|paste|enter|type|example|test|change|insert|none|null|true|false|x{3,}|\*{3,}|\.{3})[^""']*[""'])[^""'$%{}<>\s]{6,}[""']"),
            P("a long code that looks like a key", @"[""']([0-9a-fA-F]{32}|[0-9a-fA-F]{40}|[0-9a-fA-F]{64})[""']"),
            P("a long code that looks like a key", @"[""'](?=[\w+/=-]*[a-z])(?=[\w+/=-]*[A-Z])(?=(?:[^""']*\d){3})[\w+/=-]{30,200}[""']"),
            P("an email address", @"(?i)(?<![a-z0-9._%+-])[a-z0-9._%+-]{1,64}@(?!(example|domain|email)\.)(?!users\.noreply\.)[a-z0-9-]+(\.[a-z0-9-]+)*\.(?!(png|jpe?g|gif|bmp|ps1|py)\b)[a-z]{2,}\b"),
            P("a folder with a Windows user name in it", @"(?i)\b[a-z]:[\\/]+(users|documents and settings)[\\/]+(?!(public|default|all users)\b)[^\\/\s""'%$<>{}*]"),
            P("a folder with a user name in it", @"(?:^|[\s""'(=])/(home|Users)/[A-Za-z0-9._-]+/") };
        // without quotes only where that is normal, so code like $token = Get-It is not mistaken for one
        static readonly Regex Bare = new Regex(@"(?i)(passw(or)?d|passwd|\bpwd|secret|token|api[ _-]?key|access[ _-]?key)\w*[""']?\s*[:=]\s*(?=[^\s""'$%{}<>]*\d)[^\s""'$%{}<>,;()]{6,}", RegexOptions.Compiled);
        static readonly Regex BareSet = new Regex(@"(?i)^\s*@?set\s+""?\w*(passw(or)?d|passwd|pwd|secret|token|key)\w*=[^%\s""]{4,}", RegexOptions.Compiled);

        static KeyValuePair<string, Regex> P(string what, string pattern) { return new KeyValuePair<string, Regex>(what, new Regex(pattern, RegexOptions.CultureInvariant | RegexOptions.Compiled)); }

        /// <summary>Places that look private, as "run.ps1, line 4: ..." and never with the value itself.</summary>
        public static List<string> Secrets(Dictionary<string, byte[]> files)
        {
            var r = new List<string>();
            foreach (var f in files.Where(x => !IsPicture(x.Key)).OrderBy(x => x.Key, StringComparer.Ordinal))
            {
                string kind = Ext(f.Key); int n = 0;
                foreach (var raw in Regex.Split(TextOf(f.Value), "\r\n|\r|\n"))
                {
                    n++;
                    string what = null;
                    // very long lines are cut into overlapping pieces, so no pattern can take forever
                    for (int at = 0; what == null && (at == 0 || at < raw.Length); at += 4000)
                    {
                        string line = raw.Substring(at, Math.Min(4400, raw.Length - at));
                        what = Private.Where(p => p.Value.IsMatch(line)).Select(p => p.Key).FirstOrDefault();
                        if (what == null && (kind == ".bat" || kind == ".cmd" ? BareSet.IsMatch(line) || Bare.IsMatch(line) : TextTypes.Contains(kind) && Bare.IsMatch(line))) what = "a password, token or key";
                    }
                    if (what != null) r.Add(f.Key + ", line " + n + ": this looks like " + what + ".");
                }
                if (f.Key != "face.json") continue;
                try
                {
                    object o; var j = Json(f.Value) as Dictionary<string, object>;
                    if (j != null && j.TryGetValue("settings", out o) && o is object[])
                        foreach (var s in ((object[])o).OfType<Dictionary<string, object>>())
                            if (Regex.IsMatch(Str(s, "name") ?? "", "PASSW|SECRET|TOKEN|KEY|WEBHOOK") && !string.IsNullOrWhiteSpace(Str(s, "default"))) r.Add("face.json: the setting " + Plain(Str(s, "name")) + " has something filled in. Leave its default empty.");
                }
                catch (GalleryException) { }
            }
            return r;
        }

        // ---------------- what a script does ----------------

        /// <summary>Things in a script that the person checking it should read closely, as a kind and a pattern.</summary>
        public static readonly System.Collections.Specialized.OrderedDictionary LookFor = new System.Collections.Specialized.OrderedDictionary {
            { "Web addresses and connections", @"(?i)\b[a-z][a-z0-9+.-]{1,12}://\S+|\b\d{1,3}(\.\d{1,3}){3}\b|\\\\[\w.-]+\\|Net\.Sockets|TcpClient|UdpClient|\bsocket\b|WebClient|HttpClient|Invoke-(WebRequest|RestMethod)|\b(iwr|irm|curl|wget)\b|\burllib|\brequests\b|Start-BitsTransfer|bitsadmin|Send-MailMessage|smtplib|ftplib" },
            { "Starts other programs or code", @"(?i)Start-(Process|Job)|\b(saps|iex|ii)\b|Invoke-(Expression|Item|Command|WmiMethod|CimMethod)|\b(cmd|powershell|pwsh|mshta|rundll32|regsvr32|wscript|cscript|schtasks|certutil|msiexec|wmic|bash|wsl)(\.exe)?\b|\.exe\b|Diagnostics\.Process|Process\]|subprocess|os\.(system|popen|exec\w*|spawn\w*|startfile)|\b(eval|exec|compile|__import__|getattr)\s*\(|importlib|ctypes|DllImport|Add-Type|ScriptBlock|Win32_|New-Object\s+-Com|ActiveX|^\s*@?(start|call)\s|&\s*[$(""']|^\s*\.\s+\S|Register-\w+|New-Service" },
            { "Registry and Windows settings", @"(?i)\bHK(CU|LM|CR|U)\b|HKEY_|Registry|\breg(\.exe)?\s+\w|winreg|(New|Set|Remove)-ItemProperty|Set-ExecutionPolicy|MpPreference|\bnetsh\b|\\Startup\b|ScheduledTask|\bsetx\b|SetEnvironmentVariable|\battrib\b|\bicacls\b" },
            { "Saves, moves or deletes files", @"(?i)(Set|Add|Clear)-Content|Out-File|Tee-Object|Export-\w+|(Remove|Move|Copy|New|Rename)-Item\b|\b(rm|del|erase|rd|rmdir|mkdir|md|move|copy|xcopy|robocopy|ren|ni|sc|cp|mv)\b\s|\.Save\w*\(|(Write|Append)All\w*|File\]|FileStream|StreamWriter|Directory\]|\bopen\s*\([^)]*['""][rbt]*[wax+]|write_(text|bytes)|shutil|os\.(remove|unlink|rename|replace|makedirs|mkdir|rmdir)|\.unlink\(|\.touch\(|>>|(?<![-=<>])>(?!=)\s*[""'$%\w]|Expand-Archive|extractall|OutFile" },
            { "Encoded or hidden", @"(?i)\s-e(nc?|ncodedcommand)?\s|EncodedCommand|Base64|b64|\[char\]|\bchr\s*\(|-bxor|Gzip|Deflate|zlib|marshal|pickle|codecs|WindowStyle|CREATE_NO_WINDOW|Reflection|GetMethod|-join|-f\s*['""]|\.Replace\(|\[::-1\]|(\\x[0-9a-f]{2}){3}|\\u[0-9a-f]{4}|[a-z]`[a-z]|\^[a-z]|[A-Za-z0-9+/]{80,}|\S\s{25,}\S" },
            { "Looks at private things", @"(?i)USERPROFILE|APPDATA|HOMEPATH|\$HOME\b|\$env:(USERNAME|COMPUTERNAME|TEMP|PUBLIC|OneDrive)|\b(env|environ):?\s*(\||$|\))|expanduser|Path\.home|GetFolderPath|Documents|Desktop|Downloads|Cookies|Login Data|\.ssh\b|clip(board|\b)|CopyFromScreen|ImageGrab|GetAsyncKeyState|SendKeys|keyboard|pynput|Get-Credential|SecureString|PasswordVault|ProtectedData|webcam|microphone|Get-(Process|ComputerInfo|WmiObject|CimInstance|ChildItem)|\b(gci|gwmi|gcim)\b|\bnetstat\b|\bipconfig\b|\bwhoami\b" },
        };

        /// <summary>Those things in a face's scripts: the kind, and where with the piece of code. Finding nothing proves nothing.</summary>
        public static List<KeyValuePair<string, string>> Review(Dictionary<string, byte[]> files)
        {
            var r = new List<KeyValuePair<string, string>>();
            foreach (var f in files.Where(x => IsScript(x.Key)).OrderBy(x => x.Key, StringComparer.Ordinal))
            {
                var lines = Regex.Split(TextOf(f.Value), "\r\n|\r|\n");
                for (int i = 0; i < lines.Length; i++)
                {
                    string at = f.Key + ", line " + (i + 1) + ": "; string l = lines[i], cut = l.Length > 4000 ? l.Substring(0, 4000) : l;
                    foreach (DictionaryEntry k in LookFor)
                    {
                        var m = Regex.Match(cut, (string)k.Value); if (!m.Success) continue;
                        int from = Math.Max(0, m.Index - 40);
                        r.Add(new KeyValuePair<string, string>((string)k.Key, at + Plain(cut.Substring(from, Math.Min(150, cut.Length - from)).Trim())));
                    }
                    if (l.Length > 400) r.Add(new KeyValuePair<string, string>("Encoded or hidden", at + "a very long line (" + l.Length + " characters)"));
                    if (l.Any(c => c != '\t' && (c < ' ' || c > '~'))) r.Add(new KeyValuePair<string, string>("Encoded or hidden", at + "has characters outside plain English"));
                }
            }
            return r;
        }

        // ---------------- hidden extras in pictures ----------------

        /// <summary>
        /// The same picture without comments and camera notes, which can hold a name or the place a photo was taken.
        /// Returns the very same array when there was nothing to remove.
        /// </summary>
        public static byte[] CleanPicture(byte[] b)
        {
            try
            {
                if (b.Length > 8 && b[0] == 0x89 && b[1] == 'P') return CleanPng(b);
                if (b.Length > 13 && b[0] == 'G' && b[1] == 'I') return CleanGif(b);
                if (b.Length > 4 && b[0] == 0xFF && b[1] == 0xD8) return CleanJpeg(b);
            }
            // Windows may still show a damaged picture, so it is refused instead of passed on with its notes in it
            catch (IndexOutOfRangeException) { throw Odd(); }
            catch (ArgumentException) { throw Odd(); }
            catch (System.Runtime.InteropServices.ExternalException) { throw Odd(); }
            catch (OutOfMemoryException) { throw Odd(); }       // GDI+ says this about bad pictures
            return b;
        }

        static GalleryException Odd() { return new GalleryException("A picture in this face is damaged. Open it in an image editor, save it again and try once more."); }

        static byte[] CleanPng(byte[] b)
        {
            var o = new MemoryStream(); o.Write(b, 0, 8); int at = 8;
            while (at + 12 <= b.Length)
            {
                long len = ((long)b[at] << 24 | (long)b[at + 1] << 16 | (long)b[at + 2] << 8 | b[at + 3]) + 12;
                if (at + len > b.Length) throw Odd();
                string kind = Encoding.ASCII.GetString(b, at + 4, 4);
                if (kind == "IHDR" || kind == "PLTE" || kind == "IDAT" || kind == "IEND" || kind == "tRNS" || kind == "gAMA" || kind == "sRGB" || kind == "cHRM" || kind == "pHYs" || kind == "bKGD" || kind == "sBIT") o.Write(b, at, (int)len);
                at += (int)len;
                if (kind == "IEND") return o.Length == b.Length ? b : o.ToArray();
            }
            throw Odd();
        }

        static byte[] CleanGif(byte[] b)
        {
            var o = new MemoryStream(); int at = 13 + ((b[10] & 0x80) != 0 ? 3 << (b[10] & 7) + 1 : 0);
            o.Write(b, 0, at);
            while (true)
            {
                int start = at; bool keep = true;
                if (at == b.Length || b[at] == 0x3B) { o.WriteByte(0x3B); return o.Length == b.Length ? b : o.ToArray(); }
                if (b[at] == 0x21)
                {
                    // timing and drawing stay, and the note that says it repeats
                    keep = b[at + 1] == 0xF9 || b[at + 1] == 0x01 || b[at + 1] == 0xFF && b[at + 2] == 11 && (Encoding.ASCII.GetString(b, at + 3, 11) == "NETSCAPE2.0" || Encoding.ASCII.GetString(b, at + 3, 11) == "ANIMEXTS1.0");
                    at += 2;
                }
                else if (b[at] == 0x2C) at += 10 + ((b[at + 9] & 0x80) != 0 ? 3 << (b[at + 9] & 7) + 1 : 0) + 1;
                else throw Odd();
                while (b[at] != 0) at += b[at] + 1;
                at++;
                if (keep) o.Write(b, start, at - start);
            }
        }

        static byte[] CleanJpeg(byte[] b)
        {
            bool extra = false;
            for (int at = 2; at + 4 <= b.Length && b[at] == 0xFF && b[at + 1] != 0xDA; at += 2 + (b[at + 2] << 8 | b[at + 3]))
                if (b[at + 1] == 0xFE || b[at + 1] >= 0xE1 && b[at + 1] <= 0xEF && b[at + 1] != 0xEE) extra = true;
            if (!extra) return b;
            // Drawn again, because the notes also say which way up the photo goes.
            using (var ms = new MemoryStream(b)) using (var i = Image.FromStream(ms))
            {
                if (i.PropertyIdList.Contains(0x0112))
                {
                    int way = i.GetPropertyItem(0x0112).Value[0];
                    if (way == 3) i.RotateFlip(RotateFlipType.Rotate180FlipNone); else if (way == 6) i.RotateFlip(RotateFlipType.Rotate90FlipNone); else if (way == 8) i.RotateFlip(RotateFlipType.Rotate270FlipNone);
                }
                using (var n = new Bitmap(i.Width, i.Height, PixelFormat.Format24bppRgb)) using (var o = new MemoryStream()) using (var p = new EncoderParameters(1))
                {
                    using (var g = Graphics.FromImage(n)) g.DrawImage(i, new Rectangle(0, 0, i.Width, i.Height), 0, 0, i.Width, i.Height, GraphicsUnit.Pixel);
                    p.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 95L);
                    n.Save(o, ImageCodecInfo.GetImageEncoders().First(c => c.FormatID == ImageFormat.Jpeg.Guid), p);
                    return o.ToArray();
                }
            }
        }

        // ---------------- JSON and text ----------------

        /// <summary>Text in the way Windows programs save it: UTF-8, or UTF-16 with its mark in front.</summary>
        public static string TextOf(byte[] b) { using (var r = new StreamReader(new MemoryStream(b), Encoding.UTF8, true)) return r.ReadToEnd(); }

        public static object Json(byte[] b)
        {
            try { return new JavaScriptSerializer { MaxJsonLength = 8 << 20, RecursionLimit = 20 }.DeserializeObject(TextOf(b)); }
            catch (ArgumentException e) { throw new GalleryException("This is not readable: " + Plain(e.Message), e); }
            catch (InvalidOperationException e) { throw new GalleryException("This is not readable: " + Plain(e.Message), e); }
        }

        /// <summary>JSON that people can read and that comes out the same every time.</summary>
        public static string Write(object o) { var sb = new StringBuilder(); Write(sb, o, ""); return sb.Append('\n').ToString(); }

        static void Write(StringBuilder sb, object o, string pad)
        {
            var d = o as IDictionary; var l = o as IEnumerable; string more = pad + "  "; bool first = true;
            if (o == null) sb.Append("null");
            else if (o is string) Quote(sb, (string)o);
            else if (o is bool) sb.Append((bool)o ? "true" : "false");
            else if (d != null)
            {
                foreach (DictionaryEntry e in d) { sb.Append(first ? "{\n" : ",\n").Append(more); Quote(sb, (string)e.Key); sb.Append(": "); Write(sb, e.Value, more); first = false; }
                sb.Append(first ? "{}" : "\n" + pad + "}");
            }
            else if (l != null)
            {
                foreach (var e in l) { sb.Append(first ? "[\n" : ",\n").Append(more); Write(sb, e, more); first = false; }
                sb.Append(first ? "[]" : "\n" + pad + "]");
            }
            else sb.Append(o is double ? ((double)o).ToString("R", CultureInfo.InvariantCulture) : Convert.ToString(o, CultureInfo.InvariantCulture));
        }

        static void Quote(StringBuilder sb, string s)
        {
            sb.Append('"');
            foreach (char c in s)
                if (c == '"' || c == '\\') sb.Append('\\').Append(c);
                else if (c == '\n') sb.Append("\\n");
                else if (c < ' ' || Invisible(c)) sb.Append("\\u").Append(((int)c).ToString("x4"));
                else sb.Append(c);
            sb.Append('"');
        }
    }
}
