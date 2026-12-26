using System;
using System.IO;
using System.Text;
using System.Threading;

namespace PixooFaces
{
    /// <summary>Saves files so that a crash never leaves half of one, and with patience: a virus scanner or a backup may hold a file for a moment.</summary>
    public static class SafeFile
    {
        public static int PatienceMs = 2000;        // shorter in the automated tests

        public static void Write(string file, string text) { Write(file, new UTF8Encoding(false).GetBytes(text)); }

        /// <summary>Throws IOException or UnauthorizedAccessException if the file stays blocked. The old one is then still whole.</summary>
        public static void Write(string file, byte[] bytes)
        {
            string part = file + "." + Guid.NewGuid().ToString("N").Substring(0, 8) + ".new";
            try
            {
                File.WriteAllBytes(part, bytes);
                Patiently(delegate { if (File.Exists(file)) File.Replace(part, file, null); else File.Move(part, file); });
            }
            finally { try { File.Delete(part); } catch (IOException) { } catch (UnauthorizedAccessException) { } }
        }

        /// <summary>Tries again until it works or the patience runs out.</summary>
        public static void Patiently(Action change)
        {
            var end = DateTime.UtcNow.AddMilliseconds(PatienceMs);
            for (int wait = 20; ; wait = Math.Min(200, wait * 2))
            {
                try { change(); return; }
                catch (IOException) { if (DateTime.UtcNow >= end) throw; }
                catch (UnauthorizedAccessException) { if (DateTime.UtcNow >= end) throw; }
                Thread.Sleep(wait);
            }
        }
    }
}
