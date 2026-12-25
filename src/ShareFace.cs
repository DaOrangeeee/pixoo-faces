using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace PixooFaces
{
    /// <summary>
    /// Packs one of the person's faces for the gallery. It only writes a zip on this PC; Community sends it.
    /// </summary>
    public static class ShareFace
    {
        // Files a script or the app writes while it runs. They can say a lot about the person, so they stay behind.
        static readonly Regex Diary = new Regex(@"(^|[^a-z])(logs?|history|keys?|settings?|config|tokens?|secrets?|passwords?|credentials?|cache|state|saved?|sessions?|cookies?|backup|private)([^a-z]|\z)", RegexOptions.IgnoreCase);

        /// <summary>Null when the face can be shared, else what to change first, one thing per line. Reads files, so not on the window's thread.</summary>
        public static string Check(Face f)
        {
            try { Collect(f, "Face", "A face", "Other", ""); return null; }
            catch (GalleryException e) { return e.Message; }
        }

        /// <summary>Makes the zip and returns its full path. Throws GalleryException with a plain message.</summary>
        public static string MakeZip(Face f, string name, string description, string category, string author, string outFolder)
        {
            name = Tidy(name); description = Tidy(description); author = Tidy(author);
            string bad = GalleryRules.DetailsProblem(name, description, category, author);
            if (bad != null) throw new GalleryException(bad);
            var files = Collect(f, name, description, category, author);
            string id = GalleryRules.Slug(name), temp = null;
            try
            {
                Directory.CreateDirectory(outFolder);
                temp = Path.Combine(outFolder, id + "." + Guid.NewGuid().ToString("N") + ".part");
                using (var s = File.Create(temp)) using (var z = new ZipArchive(s, ZipArchiveMode.Create))
                    foreach (var x in files.OrderBy(x => x.Key, StringComparer.Ordinal))
                    {
                        var e = z.CreateEntry(id + "/" + x.Key, CompressionLevel.Optimal);
                        using (var o = e.Open()) o.Write(x.Value, 0, x.Value.Length);
                    }
                for (int n = 1; ; n++)
                {
                    string to = Path.GetFullPath(Path.Combine(outFolder, n == 1 ? id + ".zip" : id + "-" + n + ".zip"));
                    if (File.Exists(to) || Directory.Exists(to)) continue;
                    File.Move(temp, to); temp = null;
                    return to;
                }
            }
            catch (IOException e) { throw new GalleryException("The zip could not be saved: " + e.Message, e); }
            catch (UnauthorizedAccessException e) { throw new GalleryException("Windows did not allow saving the zip there.", e); }
            finally { if (temp != null) try { File.Delete(temp); } catch (IOException) { } catch (UnauthorizedAccessException) { } }
        }

        static string Tidy(string s) { return Regex.Replace(s ?? "", @"\s+", " ").Trim(); }

        // ---------------- what goes in ----------------

        static Dictionary<string, byte[]> Collect(Face f, string name, string description, string category, string author)
        {
            if (f == null) throw new GalleryException("Pick a face first.");
            if (f.Problem != null) throw new GalleryException("Fix this first: " + f.Problem);
            try
            {
                string own = Path.Combine(f.Folder, f.Id);
                var files = File.Exists(own) ? Loose(own, f) : FromFolder(f);
                var j = new Dictionary<string, object> { { "name", name }, { "description", description }, { "category", category } };
                if (author != "") j["author"] = author;
                foreach (var x in (Dictionary<string, object>)GalleryRules.Json(files["face.json"])) if (x.Key != "gallery" && x.Key != "author" && !j.ContainsKey(x.Key)) j[x.Key] = x.Value;
                files["face.json"] = Encoding.UTF8.GetBytes(GalleryRules.Write(j));
                foreach (var p in files.Keys.Where(GalleryRules.IsPicture).ToList()) files[p] = GalleryRules.CleanPicture(files[p]);
                Refuse(GalleryRules.Problems(files));
                Refuse(GalleryRules.Secrets(files));
                return files;
            }
            catch (IOException e) { throw new GalleryException("A file of this face could not be read: " + e.Message, e); }
            catch (UnauthorizedAccessException e) { throw new GalleryException("Windows did not allow reading this face's files.", e); }
            catch (InvalidDataException e) { throw new GalleryException(e.Message, e); }
        }

        static void Refuse(List<string> why)
        {
            if (why.Count > 0) throw new GalleryException(string.Join("\n", why.Take(6)) + (why.Count > 6 ? "\nand " + (why.Count - 6) + " more." : ""));
        }

        /// <summary>A picture without a folder. A still one becomes 64x64, which also leaves behind where a photo was taken.</summary>
        static Dictionary<string, byte[]> Loose(string file, Face f)
        {
            var r = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase); var j = new Dictionary<string, object>();
            var bytes = Read(file); var img = FaceImage.Decode(bytes);
            bool moves = img.SourceFrames > 1;
            j["picture"] = moves ? "picture.gif" : "picture.png";
            r[(string)j["picture"]] = moves ? bytes : Png(img);
            if (moves && bytes.Length > GalleryRules.MostPreview) { r["preview.png"] = Png(img); j["preview"] = "preview.png"; }
            r["face.json"] = Encoding.UTF8.GetBytes(GalleryRules.Write(j));
            return r;
        }

        static Dictionary<string, byte[]> FromFolder(Face f)
        {
            string marker = Path.Combine(f.Folder, Gallery.Marker);
            if (File.Exists(marker) && Unchanged(f.Folder, marker)) throw new GalleryException("This face came from the gallery, so it is already there.");
            var json = Read(Path.Combine(f.Folder, "face.json")); var j = GalleryRules.Json(json) as Dictionary<string, object>;
            if (j == null) throw new GalleryException("face.json is broken.");
            var refs = GalleryRules.Refs(j); var named = new HashSet<string>(refs.Select(x => x.Value.Trim().Replace('\\', '/')), StringComparer.OrdinalIgnoreCase);
            var r = new Dictionary<string, byte[]>(StringComparer.OrdinalIgnoreCase) { { "face.json", json } };
            var left = new List<string>(); long total = json.Length;
            Walk(new DirectoryInfo(f.Folder), "", named, r, left, ref total);
            foreach (var x in refs)
                if (GalleryRules.Ref(r, x.Value) == null)
                    throw new GalleryException(x.Key == "script" && x.Value.Trim().EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? "The gallery can't take .exe programs, because nobody can read what they do. Scripts are fine."
                        : "The " + x.Key + " in face.json must be a normal file in the face's own folder: " + GalleryRules.Plain(x.Value));
            string code = string.Join("\n", r.Where(x => GalleryRules.IsScript(x.Key)).Select(x => GalleryRules.TextOf(x.Value)));
            string missing = left.FirstOrDefault(x => code.IndexOf(Path.GetFileName(x), StringComparison.OrdinalIgnoreCase) >= 0);
            if (missing != null) throw new GalleryException("The script uses " + GalleryRules.Plain(missing) + ", but the gallery doesn't take that type of file.");
            Refuse(GalleryRules.Secrets(r));        // here the line numbers still match the person's own files

            string shown = GalleryRules.Ref(r, refs.Where(x => x.Key == "preview").Concat(refs.Where(x => x.Key == "picture")).Select(x => x.Value).FirstOrDefault());
            if (shown == null || r[shown].Length > GalleryRules.MostPreview)
            {
                var img = f.Preview ?? f.Picture;
                if (img == null) throw new GalleryException("Add a preview picture first, so people can see the face in the gallery. Save it in the face's folder and name it in face.json, like \"preview\": \"preview.png\".");
                string n = r.ContainsKey("preview.png") ? "gallery-preview.png" : "preview.png";
                r[n] = Png(img); j["preview"] = n;
                r["face.json"] = Encoding.UTF8.GetBytes(GalleryRules.Write(j));
            }
            return r;
        }

        static void Walk(DirectoryInfo d, string under, HashSet<string> named, Dictionary<string, byte[]> r, List<string> left, ref long total)
        {
            foreach (var i in d.GetFileSystemInfos())
            {
                string p = under + i.Name; var f = i as FileInfo;
                if ((i.Attributes & (FileAttributes.ReparsePoint | FileAttributes.Hidden | FileAttributes.System)) != 0 || i.Name.StartsWith(".") || r.ContainsKey(p)) continue;
                if (f == null) { if (i.Name != "__pycache__" && !Diary.IsMatch(i.Name) && under.Split('/').Length < 5) Walk((DirectoryInfo)i, p + "/", named, r, left, ref total); continue; }
                if (!GalleryRules.Allowed(p)) { left.Add(p); continue; }
                if (!named.Contains(p) && !GalleryRules.IsPicture(p) && !GalleryRules.IsScript(p) && Diary.IsMatch(Path.GetFileNameWithoutExtension(p))) continue;
                if ((total += f.Length) > GalleryRules.MostBytes) throw new GalleryException("This face is larger than 10 MB, which is the most the gallery takes.");
                if (r.Count >= GalleryRules.MostFiles) throw new GalleryException("This face has more than " + GalleryRules.MostFiles + " files, which is the most the gallery takes.");
                r[p] = Read(f.FullName);
            }
        }

        static bool Unchanged(string folder, string marker)
        {
            try
            {
                var j = GalleryRules.Json(Read(marker)) as Dictionary<string, object>; object files;
                if (j == null || !j.TryGetValue("files", out files) || !(files is Dictionary<string, object>)) return false;
                return ((Dictionary<string, object>)files).All(x => { string p = Path.Combine(folder, x.Key); return File.Exists(p) && GalleryRules.Sha(Read(p)) == x.Value as string; });
            }
            catch (GalleryException) { return false; }
            catch (ArgumentException) { return false; }
        }

        static byte[] Read(string file)
        {
            if (new FileInfo(file).Length > GalleryRules.MostBytes) throw new GalleryException("This face is larger than 10 MB, which is the most the gallery takes.");
            return FaceImage.ReadShared(file);
        }

        static byte[] Png(FaceImage i)
        {
            const int n = FaceImage.Size;
            using (var b = new Bitmap(n, n, PixelFormat.Format24bppRgb)) using (var ms = new MemoryStream())
            {
                for (int k = 0; k < n * n; k++) b.SetPixel(k % n, k / n, Color.FromArgb(i.Frames[0][k * 3], i.Frames[0][k * 3 + 1], i.Frames[0][k * 3 + 2]));
                b.Save(ms, ImageFormat.Png);
                return ms.ToArray();
            }
        }
    }
}
