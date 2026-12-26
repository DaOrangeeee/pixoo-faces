using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    /// <summary>Picture shows what the choice looks like. In face.json it is a file in the face's folder; FaceStore makes it a full path, or null.</summary>
    public sealed class FaceOption { public string Value, Label, Picture; public override string ToString() { return Label; } }

    /// <summary>One thing a person can choose for a face, such as a team or a city. Described in face.json.</summary>
    public sealed class FaceSetting
    {
        public string Name, Label, Type = "text", Default = "", Help = "";
        public bool Required;
        public List<FaceOption> Options = new List<FaceOption>();

        /// <summary>The value to use, always a valid one.</summary>
        public string Clean(string v)
        {
            v = (v ?? "").Replace("\r", " ").Replace("\n", " ").Replace("\0", "").Trim();
            if (v.Length > 300) v = v.Substring(0, 300);
            if (Type == "switch") return v == "1" ? "1" : v == "0" ? "0" : Default;
            if (Type == "choice") return Options.Any(o => o.Value == v) ? v : Default;
            double n;
            if (Type == "number") return double.TryParse(v, NumberStyles.Float, CultureInfo.InvariantCulture, out n) ? v : Default;
            return v == "" ? Default : v;
        }

        /// <summary>Reads the list. Returns null and says why when something is wrong. optionsFile is the extra file it uses, if any.</summary>
        public static List<FaceSetting> Read(object raw, Func<string, string> openFile, out string problem)
        {
            problem = null;
            var list = raw as object[]; var all = new List<FaceSetting>();
            if (list == null || list.Length > 12) { problem = "\"settings\" in face.json should be a list of at most 12 settings."; return null; }
            foreach (var x in list)
            {
                var d = x as Dictionary<string, object>; var s = new FaceSetting();
                if (d == null || !KeyStore.GoodName(Str(d, "name"))) { problem = "A setting in face.json needs a \"name\" in capitals, like \"TEAM\"."; return null; }
                s.Name = Str(d, "name"); s.Label = Str(d, "label") ?? s.Name; s.Type = Str(d, "type") ?? "text"; s.Help = Str(d, "help") ?? "";
                object v; s.Required = d.TryGetValue("required", out v) && v is bool && (bool)v;
                if (!new[] { "text", "choice", "number", "switch" }.Contains(s.Type)) { problem = "The setting " + s.Name + " has the unknown type \"" + s.Type + "\". Use text, choice, number or switch."; return null; }
                if (all.Any(o => o.Name == s.Name)) { problem = "face.json has the setting " + s.Name + " twice."; return null; }
                if (s.Type == "choice")
                {
                    object o; d.TryGetValue("options", out o);
                    if (o is string)
                    {
                        string text = openFile((string)o);
                        if (text == null) { problem = "The options file " + o + " for " + s.Name + " is missing."; return null; }
                        try { o = new JavaScriptSerializer { MaxJsonLength = 4 << 20 }.DeserializeObject(text); } catch (ArgumentException) { o = null; } catch (InvalidOperationException) { o = null; }
                    }
                    var many = o as object[];
                    if (many != null) foreach (var one in many)
                    {
                        var e = one as Dictionary<string, object>;
                        if (e != null && Str(e, "value") != null) s.Options.Add(new FaceOption { Value = Str(e, "value"), Label = Str(e, "label") ?? Str(e, "value"), Picture = Str(e, "picture") });
                    }
                    if (s.Options.Count == 0 || s.Options.Count > 2000) { problem = "The setting " + s.Name + " needs a list of options, each with a \"value\" and a \"label\"."; return null; }
                }
                string def = d.TryGetValue("default", out v) && v is bool ? (bool)v ? "1" : "0" : Str(d, "default") ?? "";
                if (s.Type == "switch") s.Default = def == "1" ? "1" : "0";
                else if (s.Type == "choice") s.Default = s.Options.Any(o => o.Value == def) ? def : s.Required ? "" : s.Options[0].Value;
                else s.Default = def;
                all.Add(s);
            }
            return all;
        }

        static string Str(Dictionary<string, object> d, string k)
        {
            object v;
            if (!d.TryGetValue(k, out v) || v == null || v is Dictionary<string, object> || v is object[]) return null;
            return Convert.ToString(v, CultureInfo.InvariantCulture).Trim();
        }
    }

    /// <summary>What people chose for each face, in one small file. Private keys are not here; see KeyStore.</summary>
    public sealed class SettingStore
    {
        readonly string file; readonly object gate = new object();
        Dictionary<string, Dictionary<string, string>> all = new Dictionary<string, Dictionary<string, string>>();

        public SettingStore(string path)
        {
            file = path;
            try { if (File.Exists(path)) all = new JavaScriptSerializer { MaxJsonLength = 8 << 20 }.Deserialize<Dictionary<string, Dictionary<string, string>>>(File.ReadAllText(path)) ?? all; }
            catch (Exception e) { Log.Write("face-settings.json could not be read: " + e.Message); try { File.Copy(path, path + ".broken", true); } catch (IOException) { } }
        }

        /// <summary>A value for every setting of the face.</summary>
        public Dictionary<string, string> For(string face, List<FaceSetting> settings)
        {
            var r = new Dictionary<string, string>();
            lock (gate)
            {
                Dictionary<string, string> mine; all.TryGetValue(face.ToLowerInvariant(), out mine);
                foreach (var s in settings) { string v = null; if (mine != null) mine.TryGetValue(s.Name, out v); r[s.Name] = v == null ? s.Default : s.Clean(v); }
            }
            return r;
        }

        public bool Set(string face, Dictionary<string, string> values) { lock (gate) { all[face.ToLowerInvariant()] = new Dictionary<string, string>(values); return Save(); } }
        public void Forget(string face) { lock (gate) if (all.Remove(face.ToLowerInvariant())) Save(); }

        /// <summary>False when Windows kept the file blocked. What was chosen then lasts until the app quits.</summary>
        bool Save()
        {
            try { SafeFile.Write(file, new JavaScriptSerializer { MaxJsonLength = 8 << 20 }.Serialize(all)); return true; }
            catch (IOException e) { Log.Write(Path.GetFileName(file) + " not saved: " + e.Message); }
            catch (UnauthorizedAccessException e) { Log.Write(Path.GetFileName(file) + " not saved: " + e.Message); }
            return false;
        }
    }

    public static class Categories
    {
        public static readonly string[] All = { "Sports", "Chat and social", "Time and weather", "Games", "Art", "Other" };
        public static string Clean(string c) { return All.FirstOrDefault(a => string.Equals(a, (c ?? "").Trim(), StringComparison.OrdinalIgnoreCase)); }
    }
}
