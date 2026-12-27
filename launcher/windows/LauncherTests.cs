using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace Demiurges.Launcher
{
    internal static class LauncherTests
    {
        private static int passed;
        private static void Check(bool condition, string message) { if (!condition) throw new Exception(message); passed++; }
        private static void Reject(Action action, string message)
        {
            bool rejected = false; try { action(); } catch { rejected = true; }
            Check(rejected, message);
        }
        private static int Main(string[] args)
        {
            if (args.Length > 0 && args[0] == "--adapters") { Console.WriteLine(Data.Json(GraphicsAdapter.Read())); return 0; }
            if (args.Length > 0 && args[0] == "--echo") { Console.OutputEncoding = new UTF8Encoding(false); Console.Write(Data.Json(args.Skip(1).ToArray())); return 0; }
            string scratch = Path.Combine(Path.GetTempPath(), "demiurges-launcher-tests-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(scratch);
            try
            {
                Run(scratch).GetAwaiter().GetResult();
                Console.WriteLine("Launcher checks: " + passed + " passed (signatures, downloads, extraction, activation, rollback and process arguments).");
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error); return 1; }
            finally
            {
                if (!Path.GetFullPath(scratch).StartsWith(Path.Combine(Path.GetTempPath(), "demiurges-launcher-tests-"), StringComparison.OrdinalIgnoreCase)) throw new Exception("Unexpected test directory.");
                Installation.RejectLinks(scratch); Directory.Delete(scratch, true);
            }
        }
        private sealed class QuietProgress : IProgress<string> { public void Report(string value) { } }
        private sealed class Percentages : IProgress<int> { public readonly List<int> Values = new List<int>(); public void Report(int value) { Values.Add(value); } }
        private sealed class FakeDownload : HttpMessageHandler
        {
            public Dictionary<string, byte[]> Files;
            public string Fail = "";
            protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
            {
                token.ThrowIfCancellationRequested();
                string path = request.RequestUri.AbsolutePath;
                if (path.Contains(Fail) && Fail != "") throw new HttpRequestException("Simulated interrupted download.");
                return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK) { RequestMessage = request, Content = new ByteArrayContent(Files[path]) });
            }
        }
        private static string Package(string scratch, string name, string version, int build = 0)
        {
            string folder = Path.Combine(scratch, name + "-" + version + (build == 0 ? "" : "-build" + build)); Directory.CreateDirectory(folder);
            string runtime = name == "launcher" ? Path.Combine(folder, "launcher", version) : folder;
            Directory.CreateDirectory(runtime);
            var receipt = new Dictionary<string, object> { { "protocol", 1 }, { "component", name }, { "version", version } };
            if (build != 0) receipt["build"] = build;
            File.WriteAllText(Path.Combine(runtime, "package.json"), Data.Json(receipt));
            File.WriteAllText(Path.Combine(runtime, name == "game" ? "Demiurges.exe" : "Launcher.exe"), "fixture executable");
            if (name == "game") File.WriteAllText(Path.Combine(folder, "Demiurges.pck"), "fixture pack");
            else {
                File.WriteAllText(Path.Combine(folder, "Demiurges Launcher.exe"), "fixture bootstrap");
                File.WriteAllText(Path.Combine(folder, "current.json"), Data.Json(new { schema = 1, launcher = new { version = version, path = "launcher/" + version } }));
            }
            string zip = folder + ".zip"; ZipFile.CreateFromDirectory(folder, zip); return zip;
        }
        private static string Signed(Dictionary<string, object> manifest, RSACryptoServiceProvider rsa)
        {
            byte[] payload = Encoding.UTF8.GetBytes(Data.Json(manifest));
            return Data.Json(new { payload = Convert.ToBase64String(payload), signature = Convert.ToBase64String(rsa.SignData(payload, CryptoConfig.MapNameToOID("SHA256"))) });
        }
        private static async Task Run(string scratch)
        {
            string startupFolder = Path.Combine(scratch, "startup"); Directory.CreateDirectory(startupFolder);
            string preferences = Path.Combine(startupFolder, "settings.json");
            var defaults = new Dictionary<string, object> { { "renderer", 0 }, { "upscaler", 0 }, { "upscale_quality", 1 }, { "frame_generation", false }, { "path_tracing", false }, { "ray_reconstruction", false } };
            File.WriteAllText(Path.Combine(startupFolder, "launcher-settings.json"), Data.Json(new { protocol = 1, settings_format = 6, defaults = defaults, compiled = new { nvidia = true, amd = true }, version = "1.0.0" }));
            var startup = new StartupSettings(startupFolder, startupFolder);
            Check(Data.Number(Data.Object(startup.TryRequest("read", null)["settings"]), "upscale_quality") == 1 && !File.Exists(preferences), "A new install reads the game's defaults without a helper or settings write.");
            Check(Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "A missing preference allows automatic Vulkan selection.");
            startup.TryRequest("write", defaults);
            Check(!Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "Explicit Compatibility mode survives a successful graphics check.");
            File.WriteAllText(preferences, "{\"version\":6,\"shared\":{\"renderer\":0}}");
            Check(Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "Compatibility saved by an older version allows one automatic Vulkan selection.");
            startup.TryRequest("write", defaults);
            Check(!Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "Compatibility chosen after that stays.");
            File.WriteAllText(preferences, "{\"version\":6,\"shared\":{\"renderer\":1}}");
            Check(!Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "Vulkan saved by an older version counts as chosen.");
            File.WriteAllText(preferences, "{\"version\":6,\"shared\":{\"renderer\":0,\"renderer_auto\":true}}");
            Check(Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "A Compatibility fallback or default the player never chose allows automatic Vulkan selection.");
            startup.TryRequest("write", defaults);
            Check(!Data.Flag(startup.TryRequest("read", null), "renderer_unset"), "Playing or saving in the launcher records the renderer as chosen.");
            File.WriteAllText(preferences, "{\"version\":6,\"edition\":\"el2\",\"shared\":{\"ambience\":0.33,\"renderer\":1},\"el1\":{\"hotkeys\":{\"end_day\":65}},\"custom\":\"keep\"}");
            var selected = new Dictionary<string, object>(defaults); selected["renderer"] = 1; selected["upscaler"] = 2; selected["path_tracing"] = true; selected["ray_reconstruction"] = true;
            var nativeResult = startup.TryRequest("write", selected);
            var kept = Data.Parse(File.ReadAllText(preferences));
            Check(Data.Text(kept, "edition") == "el2" && Data.Text(kept, "custom") == "keep" && Data.Object(kept["shared"]).ContainsKey("ambience") && Data.Object(kept["el1"]).ContainsKey("hotkeys"), "Native graphics writes preserve edition, other preferences, hotkeys and unknown fields.");
            Check(((string[])nativeResult["arguments"]).Contains("--graphics-sdk=nvidia") && ((string[])nativeResult["arguments"]).Contains("forward_plus"), "Native settings choose the game's NVIDIA/Vulkan startup route.");
            Check(string.Join(" ", (string[])nativeResult["arguments"]).Contains("--render-thread separate") && !StartupSettings.Arguments(new Dictionary<string, object> { { "renderer", 1 } }, false).Contains("--render-thread") && !StartupSettings.Arguments(new Dictionary<string, object> { { "renderer", 0 } }, true).Contains("--render-thread") && !StartupSettings.Arguments(new Dictionary<string, object> { { "renderer", 1 } }, true, false).Contains("--render-thread"), "Forward+ renders on its own thread only to play in the SDK engine; Compatibility and graphics tests stay safe.");
            Check(((string[])nativeResult["arguments"]).Contains("--graphics-sdk-features=dlss,rr"), "Play loads only the DLSS features the settings use (Ray Reconstruction, no Frame Generation).");
            Check(!((string[])startup.TryRequest("validate", selected)["arguments"]).Any(arg => arg.StartsWith("--graphics-sdk-features=")), "The graphics check loads every DLSS feature to report its support.");
            selected["frame_generation"] = true; selected["ray_reconstruction"] = false;
            Check(StartupSettings.Arguments(startup.TryRequest("validate", selected)["settings"] as Dictionary<string, object>, true).Contains("--graphics-sdk-features=dlss,fg"), "Frame Generation is loaded when the settings use it.");
            selected["upscaler"] = 1;
            Check(!StartupSettings.Arguments(startup.TryRequest("validate", selected)["settings"] as Dictionary<string, object>, true).Any(arg => arg.StartsWith("--graphics-sdk-features=")), "Other presentation owners get no DLSS feature list.");
            selected["upscaler"] = 2; selected["frame_generation"] = false; selected["ray_reconstruction"] = true;
            string untouched = File.ReadAllText(preferences);
            selected["renderer"] = 0.5;
            Reject(() => startup.TryRequest("write", selected), "Fractional renderer accepted by native settings.");
            Check(File.ReadAllText(preferences) == untouched, "Rejected native write changed player settings.");
            selected["renderer"] = 0;
            var safeSettings = Data.Object(startup.TryRequest("write", selected)["settings"]);
            Check(Data.Number(safeSettings, "upscaler") == 0 && !Data.Flag(safeSettings, "path_tracing") && !Data.Flag(safeSettings, "ray_reconstruction"), "Compatibility clears dependent features on the native path.");
            File.WriteAllText(preferences, "{\"version\":5,\"shared\":{\"upscaling\":22}}");
            Check(startup.TryRequest("read", null) == null && startup.TryRequest("write", defaults) == null && File.ReadAllText(preferences).Contains("upscaling"), "Legacy settings remain untouched for the game's own migration.");
            File.WriteAllText(preferences, "{\"version\":999,\"shared\":{}}");
            Check(startup.TryRequest("write", defaults) == null && Data.Number(Data.Parse(File.ReadAllText(preferences)), "version") == 999, "Future settings are not overwritten.");
            File.WriteAllText(preferences, "broken JSON");
            Reject(() => startup.TryRequest("write", defaults), "Corrupt settings were overwritten.");
            var integrated = new GraphicsAdapter { Index = 0, Type = 1, Vendor = 0x1002, Name = "AMD integrated" };
            var discrete = new GraphicsAdapter { Index = 1, Type = 2, Vendor = 0x10de, Name = "NVIDIA discrete" };
            var software = new GraphicsAdapter { Index = 2, Type = 4, Name = "Software" };
            Check(GraphicsAdapter.Prefer(new[] { integrated, discrete }) == discrete, "AMD integrated + NVIDIA discrete must select the discrete Vulkan device.");
            integrated.Vendor = 0x8086; discrete.Vendor = 0x1002;
            Check(GraphicsAdapter.Prefer(new[] { discrete, integrated }) == discrete, "Intel integrated + AMD discrete must select the discrete GPU regardless of vendor/order.");
            Check(GraphicsAdapter.Prefer(new[] { software, integrated }) == integrated, "Integrated hardware must outrank software rendering.");
            Check(GraphicsAdapter.Prefer(new GraphicsAdapter[0]) == null, "Missing Vulkan devices must leave recovery available.");
            Check(GraphicsAdapter.Arguments(new[] { "--rendering-method", "forward_plus" }, 1).SequenceEqual(new[] { "--rendering-method", "forward_plus", "--gpu-index", "1" }), "The selected GPU index must be sent to the game and probe.");
            Check(!GraphicsAdapter.Arguments(new[] { "--rendering-method", "gl_compatibility" }, 1).Contains("--gpu-index"), "Vulkan-only selection must not break OpenGL recovery.");
            Check(!GraphicsAdapter.Arguments(new[] { "--rendering-method", "forward_plus" }, null).Contains("--gpu-index"), "An unverified automatic choice must let the engine pick.");
            // Hybrid laptop seen in the field: this host enumerates AMD then NVIDIA,
            // while the game process (with vendor SDK interposers) reverses them.
            var amd = new GraphicsAdapter { Index = 0, Type = 1, Vendor = 0x1002, Device = 0x15bf, Name = "AMD Radeon 780M Graphics" };
            var nvidia = new GraphicsAdapter { Index = 1, Type = 2, Vendor = 0x10de, Device = 0x2717, Name = "NVIDIA GeForce RTX 4090 Laptop GPU" };
            var hybrid = new[] { amd, nvidia }; GraphicsAdapter.Identify(hybrid);
            Check(amd.Id == "1002:15bf:AMD Radeon 780M Graphics" && nvidia.Id != amd.Id, "Adapters need identities that do not depend on enumeration order.");
            Check(GraphicsAdapter.Select(hybrid, "auto") == nvidia && GraphicsAdapter.Select(hybrid, amd.Id) == amd && GraphicsAdapter.Select(hybrid, "gone") == nvidia, "Either GPU can be chosen; unknown choices fall back to automatic.");
            var engine = new Dictionary<string, int>();
            Check(GraphicsAdapter.Candidates(nvidia, hybrid, engine).SequenceEqual(new[] { 1, 0 }), "Without a verified index, try this host's index first and then every other index.");
            Check(GraphicsAdapter.Learn(engine, hybrid, 1, amd.Name) && engine[amd.Id] == 1, "A probe that reports another adapter teaches the game's numbering.");
            Check(GraphicsAdapter.Learn(engine, hybrid, 0, nvidia.Name) && engine[nvidia.Id] == 0, "The second probe finds the requested adapter.");
            Check(GraphicsAdapter.Candidates(nvidia, hybrid, engine)[0] == 0 && GraphicsAdapter.Candidates(amd, hybrid, engine)[0] == 1, "Learned game indices are tried first.");
            Check(GraphicsAdapter.Learn(engine, hybrid, 0, amd.Name) && engine[amd.Id] == 0 && !engine.ContainsKey(nvidia.Id), "A changed index replaces stale mappings.");
            var twins = new[] { new GraphicsAdapter { Index = 0, Type = 2, Vendor = 0x10de, Device = 1, Name = "Twin" }, new GraphicsAdapter { Index = 1, Type = 2, Vendor = 0x10de, Device = 1, Name = "Twin" } };
            GraphicsAdapter.Identify(twins);
            Check(twins[0].Id != twins[1].Id && !GraphicsAdapter.Learn(engine, twins, 0, "Twin"), "Identical GPUs stay distinct and are not mislearned by name.");
            string[] arguments = { "", "space here", "quote\"here", @"C:\folder with spaces\", @"a\""b", "日本語" };
            using (var child = Process.Start(new ProcessStartInfo(System.Reflection.Assembly.GetExecutingAssembly().Location,
                Data.Arguments(new[] { "--echo" }.Concat(arguments))) { UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true, StandardOutputEncoding = Encoding.UTF8 }))
            {
                string actual = child.StandardOutput.ReadToEnd(); child.WaitForExit();
                var decoded = (object[])new System.Web.Script.Serialization.JavaScriptSerializer().DeserializeObject(actual);
                Check(decoded.Select(Convert.ToString).SequenceEqual(arguments), "Windows command-line quoting changed arguments.");
            }
            foreach (string path in new[] { "../outside", "game/../../outside", @"C:\outside", "game/file:stream", "game/CON.txt", "game/file.", "game//file" })
                Reject(() => Installation.Inside(scratch, path), "Unsafe path accepted: " + path);
            Check(Installation.Inside(scratch, "game/1.0.0/Demiurges.exe").StartsWith(scratch), "Valid path rejected.");
            string traversal = Path.Combine(scratch, "traversal.zip");
            using (var zip = ZipFile.Open(traversal, ZipArchiveMode.Create)) using (var writer = new StreamWriter(zip.CreateEntry("../escaped").Open())) writer.Write("bad");
            Reject(() => Updates.Extract(traversal, Path.Combine(scratch, "extract"), CancellationToken.None), "Archive path traversal accepted.");
            Check(!File.Exists(Path.Combine(scratch, "escaped")), "Archive escaped destination.");
            string duplicate = Path.Combine(scratch, "duplicate.zip");
            using (var zip = ZipFile.Open(duplicate, ZipArchiveMode.Create)) { zip.CreateEntry("file"); zip.CreateEntry("FILE"); }
            Reject(() => Updates.Extract(duplicate, Path.Combine(scratch, "duplicate"), CancellationToken.None), "Duplicate Windows archive path accepted.");

            string root = Path.Combine(scratch, "installed"); Directory.CreateDirectory(root);
            foreach (string name in new[] { "game", "launcher" })
            {
                string archive = Package(scratch, name, "1.0.0");
                Updates.Extract(archive, name == "launcher" ? root : Path.Combine(root, name, "1.0.0"), CancellationToken.None);
            }
            File.WriteAllText(Path.Combine(root, "current.json"), Data.Json(new { schema = 1, game = new { version = "1.0.0", path = "game/1.0.0" }, launcher = new { version = "1.0.0", path = "launcher/1.0.0" } }));
            File.WriteAllText(Path.Combine(root, "save.fixture"), "keep this");
            var installation = new Installation(root);
            var manifest = new Dictionary<string, object> { { "schema", 1 } };
            var downloads = new Dictionary<string, byte[]>();
            foreach (string name in new[] { "game", "launcher" })
            {
                string archive = Package(scratch, name, "2.0.0");
                string url = "https://github.com/TheWWWorm/Demiurges/releases/download/v2.0.0/" + name + ".zip";
                manifest[name] = new Dictionary<string, object> { { "version", "2.0.0" }, { "url", url }, { "sha256", Data.Hash(archive) }, { "size", new FileInfo(archive).Length } };
                downloads[new Uri(url).AbsolutePath] = File.ReadAllBytes(archive);
            }
            using (var rsa = new RSACryptoServiceProvider(3072))
            {
                rsa.PersistKeyInCsp = false;
                string signed = Signed(manifest, rsa);
                var release = Release.Verify(signed, rsa.ToXmlString(false));
                Check(release.Newer(installation, "game"), "New game version not recognized.");
                var bad = Data.Parse(signed); bad["payload"] = Convert.ToBase64String(Encoding.UTF8.GetBytes("{}"));
                Reject(() => Release.Verify(Data.Json(bad), rsa.ToXmlString(false)), "Modified signed metadata accepted.");
                using (var wrong = new RSACryptoServiceProvider(3072)) { wrong.PersistKeyInCsp = false; Reject(() => Release.Verify(signed, wrong.ToXmlString(false)), "Wrong signing key accepted."); }
                var gameAsset = Data.Object(manifest["game"]); string realUrl = Data.Text(gameAsset, "url");
                gameAsset["url"] = "https://example.com/evil.zip";
                Reject(() => Release.Verify(Signed(manifest, rsa), rsa.ToXmlString(false)), "Foreign download host accepted.");
                gameAsset["url"] = realUrl;
                bool interrupted = false;
                try { await Updates.Install(installation, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads, Fail = "launcher.zip" })); }
                catch (HttpRequestException) { interrupted = true; }
                Check(interrupted, "Download interruption not reported.");
                Check(Data.Text(new Installation(root).Component("game"), "version") == "1.0.0", "Partial update replaced active game.");
                Check(!Directory.EnumerateDirectories(Path.Combine(root, "staging")).Any(), "Interrupted update left download staging behind.");
                byte[] original = downloads[new Uri(realUrl).AbsolutePath];
                byte[] corrupt = (byte[])original.Clone(); corrupt[corrupt.Length / 2] ^= 0x80;
                downloads[new Uri(realUrl).AbsolutePath] = corrupt;
                bool corruptRejected = false;
                try { await Updates.Install(installation, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads })); }
                catch (InvalidDataException) { corruptRejected = true; }
                Check(corruptRejected, "Corrupted download accepted.");
                Check(Data.Text(new Installation(root).Component("game"), "version") == "1.0.0", "Corrupt update replaced active game.");
                downloads[new Uri(realUrl).AbsolutePath] = original;
                var cancellation = new CancellationTokenSource(); cancellation.Cancel();
                bool cancelled = false;
                try { await Updates.Install(installation, release, cancellation.Token, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads })); }
                catch (OperationCanceledException) { cancelled = true; }
                Check(cancelled && Data.Text(new Installation(root).Component("launcher"), "version") == "1.0.0", "Cancelled update changed active launcher.");
                var percentages = new Percentages();
                bool restart = await Updates.Install(installation, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads }), percentages);
                Check(percentages.Values.First() == 0 && percentages.Values.Last() == 100 && percentages.Values.SequenceEqual(percentages.Values.OrderBy(x => x)), "Combined download progress must rise monotonically across both packages.");
                Check(restart, "Launcher update did not request restart.");
                var active = new Installation(root);
                Check(Data.Text(active.Component("game"), "version") == "2.0.0" && Data.Text(active.Component("launcher"), "version") == "2.0.0", "Update did not activate both components.");
                Check(File.Exists(Path.Combine(active.Folder("launcher"), "Launcher.exe")), "Bootstrap cannot resolve updated launcher.");
                Check(!release.Newer(active, "game"), "Installed version incorrectly considered outdated.");
                active.Rollback();
                Check(Data.Text(active.Component("game"), "version") == "1.0.0" && Data.Text(active.Component("launcher"), "version") == "2.0.0", "Rollback changed the wrong component.");
                Check(File.ReadAllText(Path.Combine(root, "save.fixture")) == "keep this", "Update or rollback touched user files.");

                string freshRoot = Path.Combine(scratch, "standalone");
                Updates.Extract(Path.Combine(scratch, "launcher-1.0.0.zip"), freshRoot, CancellationToken.None);
                string freshState = File.ReadAllText(Path.Combine(freshRoot, "current.json"));
                File.WriteAllText(Path.Combine(freshRoot, "save.fixture"), "keep this too");
                var fresh = new Installation(freshRoot);
                Check(!fresh.HasGame && File.Exists(Path.Combine(fresh.Folder("launcher"), "Launcher.exe")), "Standalone launcher must open without a game component.");
                Check(release.Newer(fresh, "game"), "Missing game must be offered for first installation.");
                Reject(() => fresh.Rollback(), "First installation must not offer a nonexistent rollback.");
                bool freshInterrupted = false;
                try { await Updates.Install(fresh, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads, Fail = "launcher.zip" })); }
                catch (HttpRequestException) { freshInterrupted = true; }
                Check(freshInterrupted && !new Installation(freshRoot).HasGame && File.ReadAllText(Path.Combine(freshRoot, "current.json")) == freshState, "Failed first installation must not activate a partially downloaded release.");
                downloads[new Uri(realUrl).AbsolutePath] = corrupt;
                bool freshCorrupt = false;
                try { await Updates.Install(fresh, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads })); }
                catch (InvalidDataException) { freshCorrupt = true; }
                Check(freshCorrupt && !fresh.HasGame, "First game download must pass checksum verification.");
                downloads[new Uri(realUrl).AbsolutePath] = original;
                bool freshCancelled = false;
                try { await Updates.Install(fresh, release, cancellation.Token, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads })); }
                catch (OperationCanceledException) { freshCancelled = true; }
                Check(freshCancelled && File.ReadAllText(Path.Combine(freshRoot, "current.json")) == freshState, "Cancelling first installation must preserve the standalone launcher.");
                var firstProgress = new Percentages();
                bool firstRestart = await Updates.Install(fresh, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads }), firstProgress);
                fresh = new Installation(freshRoot);
                Check(firstRestart && fresh.HasGame && Data.Text(fresh.Component("game"), "version") == "2.0.0", "Retry must install the first game and update the launcher together.");
                Check(!File.Exists(Path.Combine(fresh.Folder("launcher"), "current.json")) && File.Exists(Path.Combine(fresh.Folder("launcher"), "Launcher.exe")), "Updates must activate only the runtime from the same public launcher bundle.");
                Check(File.ReadAllText(Path.Combine(freshRoot, "Demiurges Launcher.exe")) == "fixture bootstrap", "Updates must preserve the stable entry point.");
                Check(!fresh.State.ContainsKey("previous_game") && firstProgress.Values.Last() == 100, "First installation must complete without inventing a previous game.");
                Check(!release.Newer(fresh, "game") && File.ReadAllText(Path.Combine(freshRoot, "save.fixture")) == "keep this too", "First installation must be recognized and preserve unrelated files.");
                File.Delete(Path.Combine(fresh.Folder("game"), "Demiurges.pck"));
                Check(!fresh.HasGame && release.Newer(fresh, "game"), "An incomplete game must allow reinstalling the same published version.");
                bool repairRestart = await Updates.Install(fresh, release, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads, Fail = "launcher.zip" }));
                Check(!repairRestart && fresh.HasGame && !fresh.State.ContainsKey("previous_game"), "Reinstall must fetch only the missing game and avoid an unusable rollback.");

                // The same version published again: only its build number grows.
                string buildUrl = "https://github.com/TheWWWorm/Demiurges/releases/download/v2.0.0/game-build2.zip";
                string buildArchive = Package(scratch, "game", "2.0.0", 2);
                downloads[new Uri(buildUrl).AbsolutePath] = File.ReadAllBytes(buildArchive);
                Func<string, object, Release> published = (version, build) => {
                    var asset = new Dictionary<string, object> { { "version", version }, { "url", buildUrl }, { "sha256", Data.Hash(buildArchive) }, { "size", new FileInfo(buildArchive).Length } };
                    if (build != null) asset["build"] = build;
                    return Release.Verify(Signed(new Dictionary<string, object> { { "schema", 1 }, { "game", asset }, { "launcher", manifest["launcher"] } }, rsa), rsa.ToXmlString(false));
                };
                Reject(() => published("2.0.0", 0), "A build below the first was accepted.");
                string firstBuild = Data.Text(fresh.Component("game"), "path");
                Check(fresh.GameBuild() == 1 && !published("2.0.0", null).Newer(fresh, "game") && !published("2.0.0", 1).Newer(fresh, "game"), "A missing build must count as the first on both sides.");
                Check(!published("1.9.9", 5).Newer(fresh, "game") && published("2.0.1", null).Newer(fresh, "game"), "The version must decide before the build.");
                var rebuilt = published("2.0.0", 2);
                Check(rebuilt.Newer(fresh, "game") && !rebuilt.Newer(fresh, "launcher"), "A greater build of the installed version must be offered.");
                bool mismatched = false;
                try { await Updates.Install(fresh, published("2.0.0", 3), CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads })); }
                catch (InvalidDataException) { mismatched = true; }
                Check(mismatched && Data.Text(new Installation(freshRoot).Component("game"), "path") == firstBuild, "A package with another build than the signed metadata must be refused.");
                bool rebuiltRestart = await Updates.Install(fresh, rebuilt, CancellationToken.None, new QuietProgress(), () => new HttpClient(new FakeDownload { Files = downloads, Fail = "launcher.zip" }));
                fresh = new Installation(freshRoot);
                Check(!rebuiltRestart && fresh.GameBuild() == 2 && Data.Text(fresh.Component("game"), "version") == "2.0.0" && Data.Text(fresh.Component("game"), "path") != firstBuild, "A greater build of the same version was not installed.");
                Check(!rebuilt.Newer(fresh, "game") && !published("2.0.0", null).Newer(fresh, "game"), "An installed build must not be offered again, nor an older one.");
                fresh.Rollback();
                fresh = new Installation(freshRoot);
                Check(Data.Text(fresh.Component("game"), "path") == firstBuild && fresh.GameBuild() == 1 && rebuilt.Newer(fresh, "game"), "Rollback must return to the earlier build of the same version.");
                fresh.Rollback();
                Check(new Installation(freshRoot).GameBuild() == 2 && !rebuilt.Newer(fresh, "game"), "Rolling forward must restore the greater build.");
            }
            using (var input = new MemoryStream(new byte[5]))
            using (var output = new MemoryStream())
            {
                bool rejected = false;
                try { await Updates.CopyBounded(input, output, 4, CancellationToken.None, null); } catch (InvalidDataException) { rejected = true; }
                Check(rejected, "Oversize download accepted.");
            }
        }
    }
}
