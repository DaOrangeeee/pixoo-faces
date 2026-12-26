using System;
using System.Collections.Generic;
using System.IO;
using System.Web.Script.Serialization;

namespace PixooFaces
{
    public sealed class Settings
    {
        public string PixooAddress = "";        // empty means find it automatically
        public string FacesFolder = "";         // empty means the Faces folder beside the app
        public string DefaultFace = "";
        public string LastFound = "";
        public bool TrayHintShown;
        public bool TutorialDone;
        public bool ScriptsExplained;           // told once that live faces from the gallery run scripts
        public bool CheckForUpdates = true;     // once a day; installing always waits for a click
        public List<string> Background = new List<string>();     // faces whose scripts always run
        public bool NightOff;                   // turn the screen off overnight
        public int NightFrom = 23 * 60, NightTo = 7 * 60;     // minutes after midnight
        public int ScreenColor = 1;             // the number that looks white on this Pixoo, 1 to 6
        public bool NightTurnedItOff;           // so it is turned on again even after a restart

        string file, appFolder;

        public string Folder { get { return FacesFolder == "" ? Path.Combine(appFolder, "Faces") : FacesFolder; } }

        public static Settings Load(string dataFolder, string appFolder)
        {
            string path = Path.Combine(dataFolder, "settings.json");
            Settings s = null;
            try { if (File.Exists(path)) s = new JavaScriptSerializer().Deserialize<Settings>(File.ReadAllText(path)); }
            catch (Exception e)
            {
                Log.Write("settings.json could not be read, starting fresh: " + e.Message);
                try { File.Copy(path, path + ".broken", true); } catch (IOException) { }
            }
            s = s ?? new Settings();
            s.PixooAddress = s.PixooAddress ?? ""; s.FacesFolder = s.FacesFolder ?? ""; s.DefaultFace = s.DefaultFace ?? ""; s.LastFound = s.LastFound ?? ""; s.Background = s.Background ?? new List<string>();
            s.ScreenColor = PixooFaces.ScreenColor.Clean(s.ScreenColor);
            s.file = path; s.appFolder = appFolder;
            return s;
        }

        public bool Save()
        {
            lock (this)
                try
                {
                    string t = file + ".new";
                    File.WriteAllText(t, new JavaScriptSerializer().Serialize(this));
                    if (File.Exists(file)) File.Replace(t, file, null); else File.Move(t, file);
                    return true;
                }
                catch (IOException e) { Log.Write("Settings not saved: " + e.Message); }
                catch (UnauthorizedAccessException e) { Log.Write("Settings not saved: " + e.Message); }
            return false;
        }
    }
}
