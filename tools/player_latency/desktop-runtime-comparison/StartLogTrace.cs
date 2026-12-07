using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Threading.Tasks;

public static class StartLogTrace
{
    public static Task Capture(string input, string output)
    {
        return Task.Run(() => {
            var timer = Stopwatch.StartNew();
            while (!File.Exists(input) && timer.Elapsed.TotalSeconds < 45) Thread.Sleep(5);
            using (var log = new FileStream(input, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new StreamReader(log))
            using (var writer = File.CreateText(output)) {
                writer.AutoFlush = true;
                string pending = "";
                while (timer.Elapsed.TotalSeconds < 45) {
                    pending += reader.ReadToEnd();
                    int end;
                    while ((end = pending.IndexOf('\n')) >= 0) {
                        var line = pending.Substring(0, end).TrimEnd('\r');
                        pending = pending.Substring(end + 1);
                        writer.WriteLine(Stopwatch.GetTimestamp() + "\t" + line);
                        if (line.StartsWith("TITLE_CLOCK title_drawn ")) return;
                    }
                    Thread.Sleep(5);
                }
            }
        });
    }
}
