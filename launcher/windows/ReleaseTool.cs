using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text;

namespace Demiurges.Launcher
{
    internal static class ReleaseTool
    {
        // Game versions published more than once. Installed launchers offer
        // the higher build of the same version; every other version is build 1.
        private static readonly Dictionary<string, int> GameBuilds = new Dictionary<string, int> { { "0.55.0", 2 }, { "0.60.0", 2 } };
        private static int Main(string[] args)
        {
            try
            {
                if (args.Length == 3 && args[0] == "keygen")
                {
                    if (File.Exists(args[1]) || File.Exists(args[2])) throw new IOException("A signing key already exists. Key rotation must be deliberate.");
                    using (var rsa = new RSACryptoServiceProvider(3072))
                    {
                        rsa.PersistKeyInCsp = false;
                        Data.AtomicWrite(args[1], rsa.ToXmlString(true));
                        Data.AtomicWrite(args[2], rsa.ToXmlString(false));
                    }
                    Console.WriteLine("Created update signing key. Keep the private file outside the repository and back it up securely.");
                }
                else if ((args.Length == 6 || args.Length == 7) && args[0] == "pack") Pack(args[1], args[2], args[3], args[4], args[5], GameBuild(args[4], args.Length == 7 ? args[6] : null));
                else if (args.Length == 3 && args[0] == "verify") Verify(args[1], args[2]);
                else throw new ArgumentException("Usage: ReleaseTool keygen PRIVATE.xml PUBLIC.xml | pack GAME_DIR LAUNCHER_BUILD OUTPUT GAME_VERSION PRIVATE.xml [GAME_BUILD] | verify OUTPUT PUBLIC.xml");
                return 0;
            }
            catch (Exception error) { Console.Error.WriteLine(error.Message); return 1; }
        }
        private static int GameBuild(string version, string requested)
        {
            int build;
            if (requested == null) return GameBuilds.TryGetValue(version, out build) ? build : 1;
            if (!int.TryParse(requested, NumberStyles.None, CultureInfo.InvariantCulture, out build) || build < 1) throw new ArgumentException("The game build must be a whole number from 1.");
            return build;
        }
        private static void CopyTree(string source, string destination)
        {
            Installation.RejectLinks(source);
            Directory.CreateDirectory(destination);
            foreach (string file in Directory.GetFiles(source))
            {
                Installation.RejectLinks(file);
                string name = Path.GetFileName(file);
                if (name == "settings.json" || name == "profiles.json") throw new InvalidDataException("The game package contains user data.");
                File.Copy(file, Path.Combine(destination, name), true);
            }
            foreach (string folder in Directory.GetDirectories(source))
            {
                string name = Path.GetFileName(folder);
                if (name == "Resources" || name == "Campaigns" || name == ".godot") throw new InvalidDataException("Use an exported game folder, without original game files or editor data.");
                CopyTree(folder, Path.Combine(destination, name));
            }
        }
        private static Dictionary<string, object> CheckBridge(string game, string version, string scratch)
        {
            string request = Path.Combine(scratch, "bridge-request.json");
            File.WriteAllText(request, "{\"protocol\":1,\"action\":\"read\"}");
            var start = new ProcessStartInfo(Path.Combine(game, "Demiurges.exe"), Data.Arguments(new[] { "--headless", "--graphics-sdk=", "--", "--launcher-settings=" + request })) {
                WorkingDirectory = game, UseShellExecute = false, CreateNoWindow = true
            };
            start.EnvironmentVariables["APPDATA"] = Path.Combine(scratch, "appdata");
            using (var process = Process.Start(start))
            {
                if (!process.WaitForExit(60000)) { process.Kill(); throw new TimeoutException("The exported game did not answer the launcher protocol. Export the updated source first."); }
                if (process.ExitCode != 0 || !File.Exists(request + ".result.json")) throw new InvalidDataException("The exported game does not support this launcher.");
            }
            var response = Data.Parse(File.ReadAllText(request + ".result.json"));
            if (!Data.Flag(response, "ok") || Data.Number(response, "protocol") != 1 || Data.Text(response, "version") != version)
                throw new InvalidDataException("Game version or launcher protocol does not match the package.");
            if (!response.ContainsKey("defaults") || Data.Number(response, "settings_format") != 6) throw new InvalidDataException("Export the game with the current launcher settings schema first.");
            return response;
        }
        private static Dictionary<string, object> Asset(string path, string version, string gameVersion)
        {
            return new Dictionary<string, object> { { "version", version }, { "size", new FileInfo(path).Length }, { "sha256", Data.Hash(path) },
                { "url", "https://github.com/TheWWWorm/Demiurges/releases/download/v" + gameVersion + "/" + Path.GetFileName(path) } };
        }
        private static int ReceiptBuild(string archive)
        {
            using (var zip = ZipFile.OpenRead(archive))
            using (var reader = new StreamReader(zip.GetEntry("package.json").Open())) return Data.Build(Data.Parse(reader.ReadToEnd()));
        }
        private static void Verify(string output, string publicKey)
        {
            var release = Release.Verify(File.ReadAllText(Path.Combine(output, "launcher-update.json")), File.ReadAllText(publicKey));
            foreach (string name in new[] { "game", "launcher" }) {
                var asset = Data.Object(release.Manifest[name]);
                string file = Installation.Inside(output, Path.GetFileName(new Uri(Data.Text(asset, "url")).AbsolutePath));
                if (new FileInfo(file).Length != Convert.ToInt64(asset["size"]) || Data.Hash(file) != Data.Text(asset, "sha256"))
                    throw new InvalidDataException("Release asset does not match signed metadata: " + name);
                if (name == "game" && ReceiptBuild(file) != Data.Build(asset)) throw new InvalidDataException("The game package has a different build than the signed metadata.");
                Console.WriteLine("Verified " + name + " " + Data.Text(asset, "version") + (name == "game" ? " build " + Data.Build(asset) : "") + ": " + Path.GetFileName(file));
            }
        }
        private static void Pack(string source, string launcherBuild, string output, string gameVersion, string privateKey, int gameBuild)
        {
            const string launcherVersion = "1.0.11";
            Data.Version(gameVersion);
            source = Path.GetFullPath(source); output = Path.GetFullPath(output); launcherBuild = Path.GetFullPath(launcherBuild);
            if (Directory.Exists(output) && Directory.EnumerateFileSystemEntries(output).Any()) throw new IOException("Release output must be empty.");
            if (output.StartsWith(source + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) throw new IOException("Keep release output outside the game export.");
            using (var key = new RSACryptoServiceProvider())
            {
                key.PersistKeyInCsp = false;
                key.FromXmlString(File.ReadAllText(privateKey));
                if (key.PublicOnly || key.KeySize < 3072) throw new InvalidDataException("A 3072-bit private update signing key is required.");
                // Prevent creating releases that the built launcher cannot authenticate.
                using (var publicRsa = new RSACryptoServiceProvider())
                {
                    publicRsa.PersistKeyInCsp = false;
                    publicRsa.FromXmlString(File.ReadAllText(Path.Combine(launcherBuild, "update-public-key.xml")));
                    if (key.ToXmlString(false) != publicRsa.ToXmlString(false)) throw new InvalidDataException("Signing key does not match the launcher's trusted key.");
                }
                Directory.CreateDirectory(output);
                string scratch = Path.Combine(output, ".validation"); Directory.CreateDirectory(scratch);
                var bridge = CheckBridge(source, gameVersion, scratch);
                // This is a fixed child of a fresh output directory, never a caller's game folder.
                Installation.RejectLinks(scratch); Directory.Delete(scratch, true);
                string distribution = Path.Combine(output, "Demiurges-" + gameVersion + "-windows-x86_64");
                string game = Path.Combine(distribution, "game", gameVersion);
                string launcher = Path.Combine(distribution, "launcher", launcherVersion);
                CopyTree(source, game);
                // Stable across install paths and unrelated PCK/content updates.
                // A new engine, SDK DLL or probe protocol invalidates GPU results.
                string graphicsSignature = string.Join("|", new[] { Path.Combine(game, "Demiurges.exe") }.Concat(Directory.GetFiles(game, "*.dll").OrderBy(file => file, StringComparer.OrdinalIgnoreCase)).Select(file => Path.GetFileName(file) + ":" + Data.Hash(file)));
                File.WriteAllText(Path.Combine(game, "launcher-settings.json"), Data.Json(new { protocol = 1, settings_format = bridge["settings_format"],
                    defaults = bridge["defaults"], compiled = bridge["compiled"], version = gameVersion, graphics_signature = graphicsSignature }));
                string electron = Path.Combine(launcherBuild, "electron", "Launcher-win32-x64");
                if (!File.Exists(Path.Combine(electron, "Launcher.exe")) || !File.Exists(Path.Combine(electron, "resources", "LauncherHost.exe")))
                    throw new InvalidDataException("Build the complete Electron launcher before packaging.");
                CopyTree(electron, launcher);
                File.Copy(Path.Combine(launcherBuild, "Demiurges Launcher.exe"), Path.Combine(distribution, "Demiurges Launcher.exe"));
                // Without it, a missing .NET Framework 4.8 gives no download prompt.
                if (!File.Exists(Path.Combine(launcherBuild, "Demiurges Launcher.exe.config"))) throw new InvalidDataException("Build the launcher with its .NET Framework requirement first.");
                File.Copy(Path.Combine(launcherBuild, "Demiurges Launcher.exe.config"), Path.Combine(distribution, "Demiurges Launcher.exe.config"));
                File.WriteAllText(Path.Combine(game, "package.json"), Data.Json(new { protocol = 1, component = "game", version = gameVersion, build = gameBuild }));
                File.WriteAllText(Path.Combine(launcher, "package.json"), Data.Json(new { protocol = 1, component = "launcher", version = launcherVersion }));
                Data.AtomicWrite(Path.Combine(distribution, "current.json"), Data.Json(new Dictionary<string, object> {
                    { "schema", 1 }, { "game", new { version = gameVersion, path = "game/" + gameVersion } },
                    { "launcher", new { version = launcherVersion, path = "launcher/" + launcherVersion } }
                }));
                File.WriteAllText(Path.Combine(distribution, "START HERE.txt"), "Run Demiurges Launcher.exe.\r\nKeep this complete folder in a writable location.\r\nWindows 10/11 with .NET Framework 4.8 or newer is required.\r\nYour original game files, saves and settings remain in the usual user-data folder.\r\n");
                string gameZip = Path.Combine(output, "Demiurges-" + gameVersion + "-game-windows-x86_64.zip");
                string launcherZip = Path.Combine(output, "Demiurges-Launcher-" + launcherVersion + "-windows-x86_64.zip");
                ZipFile.CreateFromDirectory(game, gameZip, CompressionLevel.Optimal, false);
                ZipFile.CreateFromDirectory(distribution, distribution + ".zip", CompressionLevel.Optimal, true);
                // This single archive serves fresh installations and updates.
                // The updater selects its nested launcher runtime after verifying
                // the entire archive; the player sees one clear entry point.
                string standalone = Path.Combine(output, Path.GetFileNameWithoutExtension(launcherZip));
                CopyTree(launcher, Path.Combine(standalone, "launcher", launcherVersion));
                File.Copy(Path.Combine(distribution, "Demiurges Launcher.exe"), Path.Combine(standalone, "Demiurges Launcher.exe"));
                File.Copy(Path.Combine(distribution, "Demiurges Launcher.exe.config"), Path.Combine(standalone, "Demiurges Launcher.exe.config"));
                Data.AtomicWrite(Path.Combine(standalone, "current.json"), Data.Json(new {
                    schema = 1, launcher = new { version = launcherVersion, path = "launcher/" + launcherVersion }
                }));
                File.WriteAllText(Path.Combine(standalone, "START HERE.txt"),
                    "Extract this entire folder to a writable location, then run Demiurges Launcher.exe.\r\n" +
                    "Choose Install Demiurges to download the latest game. An internet connection is required.\r\n" +
                    "Graphics are checked automatically after installation.\r\n" +
                    "Original Etherlords game files are not included. Choose their folder when the game first opens.\r\n" +
                    "Windows 10/11 with .NET Framework 4.8 or newer is required.\r\n\r\n" +
                    "Распакуйте всю папку в место с правом записи и запустите Demiurges Launcher.exe.\r\n" +
                    "Нажмите «Установить Demiurges». Для загрузки игры нужен интернет.\r\n" +
                    "После установки лаунчер автоматически проверит графику.\r\n" +
                    "Файлы оригинальных «Демиургов» не входят в пакет. Выберите их папку при первом запуске игры.\r\n", new UTF8Encoding(true));
                ZipFile.CreateFromDirectory(standalone, launcherZip, CompressionLevel.Optimal, false);
                var gameAsset = Asset(gameZip, gameVersion, gameVersion);
                gameAsset["build"] = gameBuild;
                byte[] payload = Encoding.UTF8.GetBytes(Data.Json(new Dictionary<string, object> {
                    { "schema", 1 }, { "game", gameAsset }, { "launcher", Asset(launcherZip, launcherVersion, gameVersion) }
                }));
                File.WriteAllText(Path.Combine(output, "launcher-update.json"), Data.Json(new {
                    payload = Convert.ToBase64String(payload), signature = Convert.ToBase64String(key.SignData(payload, CryptoConfig.MapNameToOID("SHA256")))
                }));
                Console.WriteLine("Packaged full distribution, universal launcher ZIP, game update (build " + gameBuild + ") and signed launcher-update.json in " + output);
            }
        }
    }
}
