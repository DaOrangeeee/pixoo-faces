using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    public sealed class UpdateInfo { public Version Version; public string Url, Sha256, Page; }

    /// <summary>
    /// Looks at this project's GitHub releases. It installs only when the owner says so, replaces only the program
    /// and its READ ME, and never touches faces or settings.
    /// </summary>
    public sealed class Updater
    {
        public const string Project = "DaOrangeeee/pixoo-faces";
        public const string ProjectPage = "https://github.com/" + Project;
        const string Asset = "PixooFaces.zip", ExeName = "Pixoo Faces.exe", ReadMe = "READ ME.txt";
        const long Most = 50L * 1024 * 1024;
        readonly string api; readonly bool test;

        static Updater() { ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12; }

        /// <summary>The other address is for the automated tests and only works on this PC.</summary>
        public Updater(string testServer)
        {
            Uri u;
            test = testServer != null && Uri.TryCreate(testServer, UriKind.Absolute, out u) && u.IsLoopback;
            api = test ? testServer : "https://api.github.com/repos/" + Project + "/releases/latest";
        }

        public static Version Short(Version v) { return new Version(v.Major, v.Minor, Math.Max(0, v.Build)); }

        /// <summary>The newest release if it is newer than this one, else null. Throws WebException when offline.</summary>
        public UpdateInfo Check(Version mine)
        {
            Dictionary<string, object> j;
            try { using (var r = Open(api, 15000)) using (var s = new StreamReader(r.GetResponseStream())) j = new JavaScriptSerializer { MaxJsonLength = 8 << 20 }.DeserializeObject(s.ReadToEnd()) as Dictionary<string, object>; }
            catch (WebException e)
            {
                var a = e.Response as HttpWebResponse;
                if (a != null && a.StatusCode == HttpStatusCode.NotFound) return null;      // no release yet
                throw;
            }
            return Read(j, mine);
        }

        UpdateInfo Read(Dictionary<string, object> j, Version mine)
        {
            object tag, list; Version v;
            if (j == null || !j.TryGetValue("tag_name", out tag) || !j.TryGetValue("assets", out list) || !(list is IEnumerable)) return null;
            var m = Regex.Match(Convert.ToString(tag), @"^v?(\d{1,5}\.\d{1,5}(\.\d{1,5})?)$");
            if (!m.Success || !Version.TryParse(m.Groups[1].Value, out v)) return null;
            v = Short(v);
            if (v <= Short(mine)) return null;
            foreach (var item in (IEnumerable)list)
            {
                var a = item as Dictionary<string, object>; object name, url, digest;
                if (a == null || !a.TryGetValue("name", out name) || Convert.ToString(name) != Asset || !a.TryGetValue("browser_download_url", out url) || !a.TryGetValue("digest", out digest)) continue;
                var sha = Regex.Match(Convert.ToString(digest), "^sha256:([0-9a-fA-F]{64})$");
                if (!sha.Success || !Trusted(Convert.ToString(url))) continue;
                return new UpdateInfo { Version = v, Url = Convert.ToString(url), Sha256 = sha.Groups[1].Value.ToLowerInvariant(), Page = ProjectPage + "/releases/latest" };
            }
            throw new InvalidDataException("Version " + v + " is out, but its download isn't ready yet. Try again later.");
        }

        bool Trusted(string url)
        {
            Uri u;
            if (!Uri.TryCreate(url, UriKind.Absolute, out u)) return false;
            return test ? u.IsLoopback : u.Scheme == "https" && u.Host == "github.com" && u.AbsolutePath.StartsWith("/" + Project + "/releases/download/", StringComparison.OrdinalIgnoreCase);
        }

        static WebResponse Open(string url, int timeout)
        {
            var q = (HttpWebRequest)WebRequest.Create(url);
            q.UserAgent = "PixooFaces"; q.Accept = "application/vnd.github+json, application/octet-stream"; q.Timeout = timeout; q.ReadWriteTimeout = 30000;
            return q.GetResponse();
        }

        /// <summary>Downloads, checks and puts the new program in place. The caller restarts the app. Throws with a plain message.</summary>
        public void Install(UpdateInfo u, string exe, string dataFolder)
        {
            string work = Path.Combine(dataFolder, "Update");
            if (Directory.Exists(work)) Directory.Delete(work, true);
            Directory.CreateDirectory(work);
            byte[] zip;
            using (var r = Open(u.Url, 30000)) using (var s = r.GetResponseStream()) using (var ms = new MemoryStream())
            {
                var b = new byte[81920]; int n;
                while ((n = s.Read(b, 0, b.Length)) > 0) { ms.Write(b, 0, n); if (ms.Length > Most) throw new InvalidDataException("The download is too large."); }
                zip = ms.ToArray();
            }
            using (var sha = SHA256.Create())
                if (BitConverter.ToString(sha.ComputeHash(zip)).Replace("-", "").ToLowerInvariant() != u.Sha256) throw new InvalidDataException("The download was damaged. Nothing was changed.");

            string fresh = Path.Combine(work, ExeName), notes = Path.Combine(work, ReadMe);
            using (var a = new ZipArchive(new MemoryStream(zip), ZipArchiveMode.Read))
            {
                Take(a, ExeName, fresh, true); Take(a, ReadMe, notes, false);
            }
            var got = AssemblyName.GetAssemblyName(fresh);
            if (got.Name != "Pixoo Faces" || Short(got.Version) != u.Version) throw new InvalidDataException("The download is not the expected version. Nothing was changed.");

            // One swap at the end, so a power cut never leaves the folder without a program. Windows allows this while
            // the old one runs; it steps aside and is deleted at the next start.
            string old = exe + ".old", next = exe + ".new";
            if (File.Exists(old)) File.Delete(old);
            File.Copy(fresh, next, true);
            SafeFile.Patiently(delegate { File.Replace(next, exe, old); });
            try { if (File.Exists(notes)) File.Copy(notes, Path.Combine(Path.GetDirectoryName(exe), ReadMe), true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
            Log.Write("Updated to " + u.Version);
        }

        static void Take(ZipArchive a, string name, string to, bool must)
        {
            var e = a.Entries.FirstOrDefault(x => x.Name == name);
            if (e == null) { if (must) throw new InvalidDataException("The download has no program in it. Nothing was changed."); return; }
            if (e.Length > Most) throw new InvalidDataException("The download is too large.");
            using (var i = e.Open()) using (var o = File.Create(to)) i.CopyTo(o);
        }

        /// <summary>After an update: removes the old program and the download.</summary>
        public static void CleanUp(string exe, string dataFolder)
        {
            for (int i = 0; i < 20; i++)
                try
                {
                    foreach (var f in new[] { exe + ".old", exe + ".new" }) if (File.Exists(f)) File.Delete(f);
                    string work = Path.Combine(dataFolder, "Update"); if (Directory.Exists(work)) Directory.Delete(work, true);
                    return;
                }
                catch (IOException) { System.Threading.Thread.Sleep(500); }
                catch (UnauthorizedAccessException) { System.Threading.Thread.Sleep(500); }
        }
    }
}
