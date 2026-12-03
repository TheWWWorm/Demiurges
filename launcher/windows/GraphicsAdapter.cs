using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;

namespace Demiurges.Launcher
{
    // Enumerate the rendering API, not WMI's display order. A laptop's screen
    // is often attached to its integrated GPU even while a discrete GPU renders.
    internal sealed class GraphicsAdapter
    {
        public int Index;
        public uint Type, Vendor, Device, Api, Driver;
        public string Name;
        // Stable across processes. Vulkan enumeration order is not: the game's
        // own process (with its vendor SDK interposers) can number adapters
        // differently from this host, so never trust Index outside this process.
        public string Id;
        public string Key { get { return Index + ":" + Vendor + ":" + Device + ":" + Type + ":" + Api + ":" + Driver + ":" + Name; } }
        public static GraphicsAdapter Prefer(IEnumerable<GraphicsAdapter> adapters)
        {
            // VkPhysicalDeviceType: discrete=2, integrated=1, virtual=3, CPU=4.
            return adapters.OrderBy(gpu => gpu.Type == 2 ? 0 : gpu.Type == 1 ? 1 : gpu.Type == 3 ? 2 : gpu.Type == 4 ? 4 : 3).ThenBy(gpu => gpu.Index).FirstOrDefault();
        }
        public static GraphicsAdapter Select(GraphicsAdapter[] adapters, string id)
        {
            return adapters.FirstOrDefault(gpu => gpu.Id == id) ?? Prefer(adapters);
        }
        public static void Identify(IList<GraphicsAdapter> adapters)
        {
            var seen = new Dictionary<string, int>();
            foreach (var gpu in adapters)
            {
                string id = gpu.Vendor.ToString("x4") + ":" + gpu.Device.ToString("x4") + ":" + gpu.Name;
                int count; seen.TryGetValue(id, out count); seen[id] = count + 1;
                gpu.Id = count == 0 ? id : id + "#" + (count + 1);
            }
        }
        public static string Signature(IEnumerable<GraphicsAdapter> adapters) { return string.Join("|", adapters.Select(gpu => gpu.Key)); }
        // Engine indices to try for the target: a learned index, this host's
        // index, then every other index. Each probe reports the adapter used.
        public static int[] Candidates(GraphicsAdapter target, GraphicsAdapter[] adapters, IDictionary<string, int> engine)
        {
            var result = new List<int>();
            int known;
            if (engine.TryGetValue(target.Id, out known)) result.Add(known);
            result.Add(target.Index);
            result.AddRange(Enumerable.Range(0, adapters.Length));
            return result.Distinct().ToArray();
        }
        // Records which adapter the game rendered with at an engine index.
        public static bool Learn(IDictionary<string, int> engine, GraphicsAdapter[] adapters, int index, string reported)
        {
            var matches = adapters.Where(gpu => gpu.Name == reported).ToArray();
            if (matches.Length != 1) return false; // Identical models cannot be told apart by name.
            foreach (var stale in engine.Where(pair => pair.Value == index && pair.Key != matches[0].Id).Select(pair => pair.Key).ToList()) engine.Remove(stale);
            engine[matches[0].Id] = index;
            return true;
        }
        public static string[] Arguments(IEnumerable<string> arguments, int? index)
        {
            var result = arguments.ToList();
            // Godot's GPU index applies to Vulkan, not OpenGL recovery mode.
            if (index != null && result.Contains("forward_plus")) result.AddRange(new[] { "--gpu-index", index.Value.ToString(System.Globalization.CultureInfo.InvariantCulture) });
            return result.ToArray();
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct InstanceInfo
        {
            public uint Type;
            public IntPtr Next;
            public uint Flags;
            public IntPtr Application;
            public uint LayerCount;
            public IntPtr Layers;
            public uint ExtensionCount;
            public IntPtr Extensions;
        }
        [DllImport("vulkan-1.dll")] private static extern int vkCreateInstance(ref InstanceInfo info, IntPtr allocator, out IntPtr instance);
        [DllImport("vulkan-1.dll")] private static extern void vkDestroyInstance(IntPtr instance, IntPtr allocator);
        [DllImport("vulkan-1.dll")] private static extern int vkEnumeratePhysicalDevices(IntPtr instance, ref uint count, IntPtr devices);
        [DllImport("vulkan-1.dll")] private static extern void vkGetPhysicalDeviceProperties(IntPtr device, IntPtr properties);

        public static GraphicsAdapter[] Read()
        {
            IntPtr instance = IntPtr.Zero;
            try
            {
                var info = new InstanceInfo { Type = 1 }; // VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO; Vulkan 1.0 suffices for enumeration.
                if (vkCreateInstance(ref info, IntPtr.Zero, out instance) != 0) return new GraphicsAdapter[0];
                for (int attempt = 0; attempt < 3; attempt++)
                {
                    uint count = 0;
                    if (vkEnumeratePhysicalDevices(instance, ref count, IntPtr.Zero) != 0 || count == 0 || count > 128) return new GraphicsAdapter[0];
                    IntPtr devices = Marshal.AllocHGlobal(checked((int)count * IntPtr.Size));
                    // VkPhysicalDeviceProperties is a fixed Vulkan 1.0 struct.
                    // Reserve its full storage; only the stable identity prefix is read.
                    IntPtr properties = Marshal.AllocHGlobal(4096);
                    try
                    {
                        int status = vkEnumeratePhysicalDevices(instance, ref count, devices);
                        if (status == 5) continue; // VK_INCOMPLETE: an adapter changed during enumeration.
                        if (status != 0) return new GraphicsAdapter[0];
                        var result = new List<GraphicsAdapter>();
                        for (int index = 0; index < count; index++)
                        {
                            vkGetPhysicalDeviceProperties(Marshal.ReadIntPtr(devices, index * IntPtr.Size), properties);
                            byte[] name = new byte[256]; Marshal.Copy(IntPtr.Add(properties, 20), name, 0, name.Length);
                            int end = Array.IndexOf(name, (byte)0);
                            result.Add(new GraphicsAdapter { Index = index, Api = unchecked((uint)Marshal.ReadInt32(properties, 0)),
                                Driver = unchecked((uint)Marshal.ReadInt32(properties, 4)), Vendor = unchecked((uint)Marshal.ReadInt32(properties, 8)),
                                Device = unchecked((uint)Marshal.ReadInt32(properties, 12)), Type = unchecked((uint)Marshal.ReadInt32(properties, 16)),
                                Name = Encoding.UTF8.GetString(name, 0, end < 0 ? name.Length : end) });
                        }
                        Identify(result);
                        return result.ToArray();
                    }
                    finally { Marshal.FreeHGlobal(properties); Marshal.FreeHGlobal(devices); }
                }
            }
            catch (DllNotFoundException) { } // Compatibility remains available without Vulkan.
            catch (EntryPointNotFoundException) { }
            catch (BadImageFormatException) { }
            finally { if (instance != IntPtr.Zero) vkDestroyInstance(instance, IntPtr.Zero); }
            return new GraphicsAdapter[0];
        }
    }
}
