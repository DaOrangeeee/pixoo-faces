// Sends one picture to the real Pixoo and reports how it went.
using System; using System.Diagnostics; using System.Threading; using PixooFaces;
static class GifTry {
    static int Main(string[] a) {
        var img = FaceImage.Load(a[0]);
        Console.WriteLine(img.Frames.Length + " frames of " + img.SourceFrames + ", " + img.SpeedMs + " ms each");
        if (a.Length > 1 && a[1] == "--dry") return 0;
        var link = new PixooLink(); var t = Stopwatch.StartNew();
        link.Changed += delegate { Console.WriteLine(t.ElapsedMilliseconds + " ms: " + link.State + " " + link.Message + link.Refused + " upToDate=" + link.UpToDate); };
        link.Show(img); link.Start(a.Length > 1 ? a[1] : "", "");
        while (t.ElapsedMilliseconds < 30000 && !link.UpToDate) Thread.Sleep(50);
        Thread.Sleep(12000);   // include one more check afterwards
        bool ok = link.UpToDate; Console.WriteLine(ok ? "SENT" : "NOT SENT"); link.Dispose(); return ok ? 0 : 1;
    }
}
