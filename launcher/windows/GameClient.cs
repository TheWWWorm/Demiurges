using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace Demiurges.Launcher
{
    internal sealed class GameClient
    {
        public readonly Installation Installation;
        public static string UserData { get { return Path.Combine(Environment.GetEnvironmentVariable("APPDATA") ?? Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Etherlords Duel"); } }
        public GameClient(Installation installation) { Installation = installation; }
        private GraphicsAdapter[] adapters;
        public GraphicsAdapter[] Adapters { get { return adapters ?? (adapters = GraphicsAdapter.Read()); } }
        public GraphicsAdapter Adapter { get { return GraphicsAdapter.Prefer(Adapters); } }
        private StartupSettings startup;
        public StartupSettings Startup { get { return startup ?? (startup = new StartupSettings(Installation.Folder("game"), UserData)); } }
        public static string SettingsStamp()
        {
            string path = Path.Combine(UserData, "settings.json");
            return File.Exists(path) ? Data.Hash(path) : "missing";
        }
        public Dictionary<string, object> Prepare(Dictionary<string, object> response)
        {
            response["settings_stamp"] = SettingsStamp();
            response["game_path"] = Installation.Game;
            return response;
        }
        public bool CanReuse(Dictionary<string, object> prepared, Dictionary<string, object> settings)
        {
            if (Data.Text(prepared, "game_path") != Installation.Game || Data.Text(prepared, "settings_stamp") != SettingsStamp()) return false;
            var saved = Data.Object(prepared["settings"]);
            return settings.Count == saved.Count && settings.All(pair => saved.ContainsKey(pair.Key) && object.Equals(saved[pair.Key], pair.Value));
        }
        public static bool Running()
        {
            foreach (var process in Process.GetProcessesByName("Demiurges"))
                using (process) { if (!process.HasExited) return true; }
            return false;
        }
        public async Task<Dictionary<string, object>> Request(string action, Dictionary<string, object> settings, CancellationToken token, string[] rendererArguments = null)
        {
            token.ThrowIfCancellationRequested();
            if (action != "probe")
            {
                string crash = Path.Combine(UserData, "crash");
                // A marker can also belong to a game executable the player renamed.
                // Keep the game's PID-aware write guard on that uncommon path.
                bool recovery = (action == "read" || action == "write") && Directory.Exists(crash) && Directory.EnumerateFiles(crash, "running_*.cfg").Any() && !Running();
                var quick = recovery ? null : Startup.TryRequest(action, settings);
                if (quick != null) return quick;
            }
            string logs = Path.Combine(UserData, "logs", "launcher");
            Directory.CreateDirectory(logs);
            string path = Path.Combine(logs, DateTime.UtcNow.ToString("yyyyMMdd-HHmmss") + "-" + Guid.NewGuid().ToString("N"));
            var request = new Dictionary<string, object> { { "protocol", 1 }, { "action", action } };
            if (settings != null) request["settings"] = settings;
            File.WriteAllText(path, Data.Json(request));
            var args = new List<string>();
            if (action == "probe")
            {
                args.AddRange(rendererArguments);
                args.AddRange(new[] { "--audio-driver", "Dummy", "--windowed", "--resolution", "256x144", "--position", "-32000,-32000", "--max-fps", "60" });
            }
            else args.AddRange(new[] { "--headless", "--graphics-sdk=" });
            args.AddRange(new[] { "--log-file", path + ".log", "--", (action == "probe" ? "--launcher-probe=" : "--launcher-settings=") + path });
            try
            {
                using (var process = Process.Start(new ProcessStartInfo(Installation.Game, Data.Arguments(args)) {
                    WorkingDirectory = Installation.Folder("game"), UseShellExecute = false, CreateNoWindow = true,
                    WindowStyle = ProcessWindowStyle.Hidden, RedirectStandardOutput = true, RedirectStandardError = true
                }))
                {
                    process.BeginOutputReadLine(); process.BeginErrorReadLine();
                    await Task.Run(() => {
                        var clock = Stopwatch.StartNew();
                        try
                        {
                            while (!process.WaitForExit(200))
                            {
                                token.ThrowIfCancellationRequested();
                                if (clock.Elapsed.TotalSeconds > 60) throw new TimeoutException("The game did not finish its " + (action == "probe" ? "graphics test" : "settings request") + " within 60 seconds.");
                            }
                        }
                        finally { if (!process.HasExited) { process.Kill(); process.WaitForExit(5000); } }
                    });
                    string resultPath = path + ".result.json";
                    if (!File.Exists(resultPath)) throw new InvalidOperationException("The game could not complete the request. Use Play in Compatibility mode or check the diagnostic logs.");
                    var result = Data.Parse(File.ReadAllText(resultPath));
                    if (Data.Number(result, "protocol") != 1 || !Data.Flag(result, "ok")) throw new InvalidOperationException(Data.Text(result, "error"));
                    if (process.ExitCode != 0) throw new InvalidOperationException("The graphics process ended unexpectedly. Check the diagnostic logs.");
                    return result;
                }
            }
            finally
            {
                if (File.Exists(path)) File.Delete(path);
                if (File.Exists(path + ".result.json")) File.Delete(path + ".result.json");
            }
        }
        public string[] LaunchArguments(Dictionary<string, object> response)
        {
            return GraphicsAdapter.Arguments(((object[])response["arguments"]).Select(Convert.ToString), Adapter);
        }
    }

}
