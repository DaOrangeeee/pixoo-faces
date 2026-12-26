using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    /// <summary>
    /// Private keys and tokens for faces. Windows encrypts them for this user on this PC, and only the script
    /// of the face they were typed for gets them.
    /// </summary>
    public sealed class KeyStore
    {
        readonly string file;
        readonly object gate = new object();
        Dictionary<string, Dictionary<string, string>> all = new Dictionary<string, Dictionary<string, string>>();

        public KeyStore(string path)
        {
            file = path;
            try { if (File.Exists(path)) all = new JavaScriptSerializer().Deserialize<Dictionary<string, Dictionary<string, string>>>(File.ReadAllText(path)) ?? all; }
            catch (Exception e) { Log.Write("keys.json could not be read: " + e.GetType().Name); try { File.Copy(path, path + ".broken", true); } catch (IOException) { } }
        }

        public static bool GoodName(string n) { return Regex.IsMatch(n ?? "", "^[A-Z][A-Z0-9_]{0,49}$") && !n.StartsWith("FACE_"); }

        /// <summary>The wanted keys that have been saved for this face.</summary>
        public Dictionary<string, string> For(string face, IEnumerable<string> names)
        {
            var r = new Dictionary<string, string>();
            lock (gate)
            {
                Dictionary<string, string> mine;
                if (!all.TryGetValue(face.ToLowerInvariant(), out mine)) return r;
                foreach (var n in names)
                {
                    string kept;
                    if (!mine.TryGetValue(n, out kept)) continue;
                    try { r[n] = Encoding.UTF8.GetString(ProtectedData.Unprotect(Convert.FromBase64String(kept), Salt(face, n), DataProtectionScope.CurrentUser)); }
                    catch (CryptographicException) { Log.Write("The key " + n + " was saved on another PC or by another user."); }
                    catch (FormatException) { }
                }
            }
            return r;
        }

        /// <summary>Tied to the face and the name, so a stored key cannot be moved to another face by editing the file.</summary>
        static byte[] Salt(string face, string name) { return Encoding.UTF8.GetBytes("Pixoo Faces|" + face.ToLowerInvariant() + "|" + name); }

        /// <summary>Saves a key; empty text removes it.</summary>
        public bool Set(string face, string name, string value)
        {
            lock (gate)
            {
                face = face.ToLowerInvariant();
                Dictionary<string, string> mine;
                if (!all.TryGetValue(face, out mine)) all[face] = mine = new Dictionary<string, string>();
                if (string.IsNullOrEmpty(value)) mine.Remove(name);
                else mine[name] = Convert.ToBase64String(ProtectedData.Protect(Encoding.UTF8.GetBytes(value), Salt(face, name), DataProtectionScope.CurrentUser));
                if (mine.Count == 0) all.Remove(face);
                return Save();
            }
        }

        public void Forget(string face) { lock (gate) if (all.Remove(face.ToLowerInvariant())) Save(); }

        /// <summary>False when Windows kept the file blocked. What was chosen then lasts until the app quits.</summary>
        bool Save()
        {
            try { SafeFile.Write(file, new JavaScriptSerializer().Serialize(all)); return true; }
            catch (IOException e) { Log.Write(Path.GetFileName(file) + " not saved: " + e.Message); }
            catch (UnauthorizedAccessException e) { Log.Write(Path.GetFileName(file) + " not saved: " + e.Message); }
            return false;
        }
    }
}
