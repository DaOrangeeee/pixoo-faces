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
        public int ScreenColor = 1;             // the number from version 1.5, 1 to 6. The four below replace it once they are set
        public int ColorRed, ColorGreen, ColorBlue, ColorDark;
        public bool NightTurnedItOff;           // so it is turned on again even after a restart

        string file, appFolder;

        /// <summary>How the Pixoo's colors are corrected.</summary>
        [ScriptIgnore]
        public ScreenColor Color
        {
            get { return ColorRed > 0 && ColorGreen > 0 && ColorBlue > 0 ? new ScreenColor(ColorRed, ColorGreen, ColorBlue, ColorDark) : PixooFaces.ScreenColor.FromNumber(ScreenColor); }
            set { ColorRed = value.Red; ColorGreen = value.Green; ColorBlue = value.Blue; ColorDark = value.Dark; }
        }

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
            s.file = path; s.appFolder = appFolder;
            return s;
        }

        public bool Save()
        {
            lock (this)
                try
                {
                    SafeFile.Write(file, new JavaScriptSerializer().Serialize(this));
                    return true;
                }
                catch (IOException e) { Log.Write("Settings not saved: " + e.Message); }
                catch (UnauthorizedAccessException e) { Log.Write("Settings not saved: " + e.Message); }
            return false;
        }
    }
}
