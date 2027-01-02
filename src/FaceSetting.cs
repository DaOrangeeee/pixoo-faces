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

        internal static string Str(Dictionary<string, object> d, string k)
        {
            object v;
            if (!d.TryGetValue(k, out v) || v == null || v is Dictionary<string, object> || v is object[]) return null;
            return Convert.ToString(v, CultureInfo.InvariantCulture).Trim();
        }
    }

    /// <summary>A button under the preview: it counts a number up and down, switches something, sets values, or only tells the script that it was pressed.</summary>
    public sealed class FaceButton
    {
        public const int Most = 8;
        public string Label, Add, Flip, Press; public double By = 1; public Dictionary<string, string> Set;

        /// <summary>The words on it, with the value of a setting for its name in braces. Null when one is empty; then the button is hidden.</summary>
        public string Text(Dictionary<string, string> values)
        {
            bool empty = false;
            string t = Regex.Replace(Label, @"\{([A-Z][A-Z0-9_]*)\}", delegate(Match m) { string v; values.TryGetValue(m.Groups[1].Value, out v); if (string.IsNullOrEmpty(v)) empty = true; return v ?? ""; }).Trim();
            return empty || t == "" ? null : t.Length > 40 ? t.Substring(0, 39).TrimEnd() + "\u2026" : t;
        }

        /// <summary>Changes the values the way this button does. times is -1 for the minus of a counter.</summary>
        public void Do(Dictionary<string, string> values, int times)
        {
            if (Add != null) { double n; string v; values.TryGetValue(Add, out v); double.TryParse(v, NumberStyles.Float, CultureInfo.InvariantCulture, out n); values[Add] = Math.Max(-999999, Math.Min(999999, n + By * times)).ToString("0.######", CultureInfo.InvariantCulture); }
            if (Flip != null) { string v; values.TryGetValue(Flip, out v); values[Flip] = v == "1" ? "0" : "1"; }
            if (Set != null) foreach (var s in Set) values[s.Key] = s.Value;
        }

        /// <summary>Reads the list. Returns null and says why when something is wrong.</summary>
        public static List<FaceButton> Read(object raw, List<FaceSetting> settings, out string problem)
        {
            problem = null; var list = raw as object[]; var all = new List<FaceButton>();
            if (list == null || list.Length > Most) { problem = "\"buttons\" in face.json should be a list of at most " + Most + " buttons."; return null; }
            foreach (var x in list)
            {
                var d = x as Dictionary<string, object>; var b = new FaceButton(); object o;
                b.Label = d == null ? null : FaceSetting.Str(d, "label");
                if (string.IsNullOrEmpty(b.Label) || b.Label.Length > 60) { problem = "A button in face.json needs a \"label\" of at most 60 letters."; return null; }
                b.Add = FaceSetting.Str(d, "add"); b.Flip = FaceSetting.Str(d, "flip"); b.Press = FaceSetting.Str(d, "press"); var set = d.TryGetValue("set", out o) ? o as Dictionary<string, object> : null;
                if (set != null) b.Set = set.Keys.ToDictionary(k => k, k => FaceSetting.Str(set, k) ?? "");
                if (new[] { b.Add, b.Flip, b.Press, set == null ? null : "" }.Count(v => v != null) != 1) { problem = "The button \"" + b.Label + "\" in face.json needs exactly one of add, flip, set or press."; return null; }
                if (b.Press != null && !KeyStore.GoodName(b.Press)) { problem = "\"press\" of the button \"" + b.Label + "\" should be a name in capitals."; return null; }
                if (d.TryGetValue("by", out o) && !(double.TryParse(Convert.ToString(o, CultureInfo.InvariantCulture), NumberStyles.Float, CultureInfo.InvariantCulture, out b.By) && Math.Abs(b.By) > 0 && Math.Abs(b.By) <= 100000)) { problem = "\"by\" of the button \"" + b.Label + "\" should be a number."; return null; }
                Func<string, string, bool> has = delegate(string n, string type) { return settings.Any(s => s.Name == n && (type == null || s.Type == type)); };
                if (b.Add != null && !has(b.Add, "number") || b.Flip != null && !has(b.Flip, "switch") || b.Set != null && (b.Set.Count == 0 || !b.Set.Keys.All(k => has(k, null)))) { problem = "The button \"" + b.Label + "\" in face.json changes a setting the face doesn't have, or one of the wrong type."; return null; }
                all.Add(b);
            }
            return all;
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
