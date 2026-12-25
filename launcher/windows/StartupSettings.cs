using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace Demiurges.Launcher
{
    // The exported game supplies the schema/defaults. Current-format graphics
    // preferences need only a small JSON read/merge, not another game startup.
    // Older formats and crash recovery still use the game's migration code.
    internal sealed class StartupSettings
    {
        public readonly Dictionary<string, object> Metadata;
        private readonly string path;
        private static readonly Dictionary<string, int> Limits = new Dictionary<string, int> { { "renderer", 1 }, { "upscaler", 2 }, { "upscale_quality", 3 } };
        public static readonly string[] Keys = { "renderer", "upscaler", "upscale_quality", "frame_generation", "path_tracing", "ray_reconstruction" };
        public StartupSettings(string folder, string userData)
        {
            path = Path.Combine(userData, "settings.json");
            string metadata = Path.Combine(folder, "launcher-settings.json");
            if (File.Exists(metadata)) Metadata = Data.Parse(File.ReadAllText(metadata));
        }
        private static bool Numeric(object value) { return value is int || value is long || value is decimal || value is double || value is float; }
        public static Dictionary<string, object> Validate(Dictionary<string, object> choices)
        {
            if (choices.Count != Keys.Length || Keys.Any(key => !choices.ContainsKey(key))) throw new InvalidDataException("Invalid graphics settings.");
            var result = new Dictionary<string, object>();
            foreach (string key in Keys)
            {
                object value = choices[key];
                if (Limits.ContainsKey(key))
                {
                    if (!Numeric(value)) throw new InvalidDataException("Invalid graphics choice.");
                    double number = Convert.ToDouble(value);
                    if (double.IsNaN(number) || double.IsInfinity(number) || Math.Floor(number) != number || number < 0 || number > Limits[key]) throw new InvalidDataException("Invalid graphics choice.");
                    result[key] = (int)number;
                }
                else { if (!(value is bool)) throw new InvalidDataException("Invalid graphics switch."); result[key] = value; }
            }
            if (Data.Number(result, "renderer") == 0) { result["upscaler"] = 0; result["frame_generation"] = false; result["path_tracing"] = false; }
            if (!Data.Flag(result, "path_tracing") || Data.Number(result, "upscaler") != 2) result["ray_reconstruction"] = false;
            return result;
        }
        // play: a normal start loads only the DLSS features these settings use
        // (ELRendererChoice.nvidia_features). The graphics check validates
        // without it, so every feature loads and reports its support.
        public static string[] Arguments(Dictionary<string, object> values, bool hasSdk, bool play = true)
        {
            int upscaler = Data.Number(values, "upscaler");
            string owner = upscaler == 2 ? "nvidia" : upscaler == 1 || Data.Flag(values, "frame_generation") ? "amd" : "";
            bool forward = Data.Number(values, "renderer") == 1 || hasSdk && owner != "";
            var result = forward ? new List<string> { "--rendering-method", "forward_plus", "--rendering-driver", "vulkan", "--graphics-sdk=" + owner }
                : new List<string> { "--rendering-method", "gl_compatibility", "--graphics-sdk=" + owner };
            // Forward+ draws on its own thread in the SDK engine, which carries the
            // fixes it needs (ELRendererChoice.separate_rendering). Only to play:
            // a graphics test on the hidden desktop never gets its frame back
            // from a separate rendering thread, and times out.
            if (play && forward && hasSdk) result.AddRange(new[] { "--render-thread", "separate" });
            if (play && owner == "nvidia")
            {
                string features = "dlss";
                if (Data.Flag(values, "ray_reconstruction") && Data.Flag(values, "path_tracing")) features += ",rr";
                if (Data.Flag(values, "frame_generation")) features += ",fg";
                result.Add("--graphics-sdk-features=" + features);
            }
            return result.ToArray();
        }
        public Dictionary<string, object> TryRequest(string action, Dictionary<string, object> choices)
        {
            if (Metadata == null || Data.Number(Metadata, "protocol") != 1 || Data.Number(Metadata, "settings_format") != 6) return null;
            var raw = File.Exists(path) ? Data.Parse(File.ReadAllText(path)) : new Dictionary<string, object> { { "version", 6 }, { "shared", new Dictionary<string, object>() } };
            if (Data.Number(raw, "version") != 6 || !raw.ContainsKey("shared") || !(raw["shared"] is Dictionary<string, object>)) return null;
            var shared = Data.Object(raw["shared"]);
            var defaults = Data.Object(Metadata["defaults"]);
            var values = new Dictionary<string, object>();
            foreach (string key in Keys)
            {
                object fallback = defaults[key], value;
                if (!shared.TryGetValue(key, out value)) value = fallback;
                if (fallback is bool) values[key] = value is bool ? value : fallback;
                else {
                    double number = Numeric(value) ? Convert.ToDouble(value) : Convert.ToDouble(fallback);
                    values[key] = double.IsNaN(number) || double.IsInfinity(number) ? fallback : (object)(int)Math.Max(0, Math.Min(Limits[key], Math.Truncate(number)));
                }
            }
            if (action != "read") values = Validate(choices);
            if (action == "write")
            {
                foreach (var pair in values) shared[pair.Key] = pair.Value;
                shared["renderer_auto"] = false;
                Data.AtomicWrite(path, Data.Json(raw));
            }
            // Files from before renderer_auto do not say whether Compatibility was
            // chosen or the game's own step back: Vulkan is picked once more, and
            // the first Play or Save records the choice.
            bool unset = !shared.ContainsKey("renderer") || (shared.ContainsKey("renderer_auto") ? Data.Flag(shared, "renderer_auto") : Data.Number(values, "renderer") == 0);
            var compiled = Data.Object(Metadata["compiled"]);
            return new Dictionary<string, object> { { "protocol", 1 }, { "ok", true }, { "settings", values }, { "compiled", compiled },
                { "version", Data.Text(Metadata, "version") }, { "renderer_unset", unset }, { "recovery", false }, { "settings_route", "native" },
                { "arguments", Arguments(values, Data.Flag(compiled, "nvidia") || Data.Flag(compiled, "amd"), action != "validate") } };
        }
    }
}
