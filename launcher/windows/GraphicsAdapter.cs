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
        public string Key { get { return Index + ":" + Vendor + ":" + Device + ":" + Type + ":" + Api + ":" + Driver + ":" + Name; } }
        public static GraphicsAdapter Prefer(IEnumerable<GraphicsAdapter> adapters)
        {
            // VkPhysicalDeviceType: discrete=2, integrated=1, virtual=3, CPU=4.
            return adapters.OrderBy(gpu => gpu.Type == 2 ? 0 : gpu.Type == 1 ? 1 : gpu.Type == 3 ? 2 : gpu.Type == 4 ? 4 : 3).ThenBy(gpu => gpu.Index).FirstOrDefault();
        }
        public static string[] Arguments(IEnumerable<string> arguments, GraphicsAdapter gpu)
        {
            var result = arguments.ToList();
            // Godot's GPU index applies to Vulkan, not OpenGL recovery mode.
            if (gpu != null && result.Contains("forward_plus")) result.AddRange(new[] { "--gpu-index", gpu.Index.ToString(System.Globalization.CultureInfo.InvariantCulture) });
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
