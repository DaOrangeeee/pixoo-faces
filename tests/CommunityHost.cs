// Runs the stand-in sharing server as its own program for two minutes. Usage: communityhost.exe folder
using System; using System.IO; using System.Threading;
static class CommunityHost { static void Main(string[] a) { using (var s = new FakeCommunity()) { File.WriteAllText(a[0] + "\\community.txt", s.Url); Thread.Sleep(120000); } } }
