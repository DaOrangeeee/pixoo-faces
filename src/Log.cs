using System;
using System.IO;

namespace PixooFaces
{
    /// <summary>A small text log for working out what went wrong. Starts over at 512 KB.</summary>
    public static class Log
    {
        static readonly object gate = new object();
        static string path;
        public static void Open(string file) { path = file; }
        public static void Write(string line)
        {
            if (path == null) return;
            lock (gate)
                try
                {
                    var f = new FileInfo(path);
                    if (f.Exists && f.Length > 512 * 1024) f.Delete();
                    File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff ") + line + Environment.NewLine);
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
        }
    }
}
