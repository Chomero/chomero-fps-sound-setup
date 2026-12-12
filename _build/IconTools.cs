// Used by build.ps1: turns logo.png into a Windows .ico and puts it into the built setup exe.
// (IExpress cannot set an icon itself.) C# 5 only: Windows PowerShell's Add-Type compiler.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class ChomeroIcon
{
    // ---------- PNG -> ICO (white rounded tile, drawing centred) ----------
    public static void MakeIco(string pngPath, string icoPath)
    {
        int[] sizes = { 256, 64, 48, 32, 24, 16 };
        var images = new List<byte[]>();
        using (var src0 = new Bitmap(pngPath))
        {
            int m = Math.Max(src0.Width, src0.Height) / 5;   // white margin so the square crop never leaves the image
            using (var src = new Bitmap(src0.Width + 2 * m, src0.Height + 2 * m, PixelFormat.Format32bppArgb))
            {
                using (var g = Graphics.FromImage(src))
                {
                    g.Clear(Color.White);
                    g.DrawImage(src0, m, m, src0.Width, src0.Height);
                }
                Rectangle bb = InkBounds(src);
                int side = (int)(Math.Max(bb.Width, bb.Height) * 1.04);
                var crop = new Rectangle(bb.X + bb.Width / 2 - side / 2, bb.Y + bb.Height / 2 - side / 2, side, side);
                foreach (int s in sizes)
                    using (var bmp = Render(src, crop, s))
                        images.Add(s >= 256 ? Png(bmp) : Dib(bmp));
            }
        }
        using (var fs = new FileStream(icoPath, FileMode.Create))
        using (var w = new BinaryWriter(fs))
        {
            w.Write((short)0); w.Write((short)1); w.Write((short)sizes.Length);
            int offset = 6 + 16 * sizes.Length;
            for (int i = 0; i < sizes.Length; i++)
            {
                byte d = (byte)(sizes[i] >= 256 ? 0 : sizes[i]);
                w.Write(d); w.Write(d); w.Write((byte)0); w.Write((byte)0);
                w.Write((short)1); w.Write((short)32);
                w.Write(images[i].Length); w.Write(offset);
                offset += images[i].Length;
            }
            foreach (var b in images) w.Write(b);
        }
    }

    static byte[] Pixels(Bitmap b, out int stride)
    {
        var data = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        stride = data.Stride;
        var px = new byte[stride * b.Height];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        b.UnlockBits(data);
        return px;
    }

    static Rectangle InkBounds(Bitmap b)
    {
        int stride; byte[] px = Pixels(b, out stride);
        int minX = b.Width, minY = b.Height, maxX = -1, maxY = -1;
        for (int y = 0; y < b.Height; y++)
            for (int x = 0; x < b.Width; x++)
            {
                int i = y * stride + x * 4;
                if ((px[i] + px[i + 1] + px[i + 2]) / 3 < 200)
                {
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
            }
        if (maxX < 0) return new Rectangle(0, 0, b.Width, b.Height);
        return Rectangle.FromLTRB(minX, minY, maxX + 1, maxY + 1);
    }

    static Bitmap Render(Bitmap src, Rectangle crop, int s)
    {
        var bmp = new Bitmap(s, s, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.Clear(Color.Transparent);
            float r = s * 0.22f;
            using (var path = new GraphicsPath())
            {
                float w = s - 1f, d = 2 * r;
                path.AddArc(0, 0, d, d, 180, 90);
                path.AddArc(w - d, 0, d, d, 270, 90);
                path.AddArc(w - d, w - d, d, d, 0, 90);
                path.AddArc(0, w - d, d, d, 90, 90);
                path.CloseFigure();
                using (var brush = new SolidBrush(Color.White)) g.FillPath(brush, path);
                using (var pen = new Pen(Color.FromArgb(70, 0, 0, 0), Math.Max(1f, s / 64f))) g.DrawPath(pen, path);
            }
            int pad = (int)Math.Round(s * 0.08);
            using (var attr = new ImageAttributes())
            {
                attr.SetWrapMode(WrapMode.TileFlipXY);
                g.DrawImage(src, new Rectangle(pad, pad, s - 2 * pad, s - 2 * pad),
                            crop.X, crop.Y, crop.Width, crop.Height, GraphicsUnit.Pixel, attr);
            }
        }
        return bmp;
    }

    static byte[] Png(Bitmap bmp)
    {
        using (var ms = new MemoryStream()) { bmp.Save(ms, ImageFormat.Png); return ms.ToArray(); }
    }

    static byte[] Dib(Bitmap bmp)   // classic 32-bit icon image: BITMAPINFOHEADER + BGRA rows + AND mask
    {
        int s = bmp.Width, stride;
        byte[] px = Pixels(bmp, out stride);
        int maskStride = ((s + 31) / 32) * 4;
        using (var ms = new MemoryStream())
        using (var w = new BinaryWriter(ms))
        {
            w.Write(40); w.Write(s); w.Write(s * 2); w.Write((short)1); w.Write((short)32);
            w.Write(0); w.Write(s * s * 4 + maskStride * s); w.Write(0); w.Write(0); w.Write(0); w.Write(0);
            for (int y = s - 1; y >= 0; y--) w.Write(px, y * stride, s * 4);
            for (int y = s - 1; y >= 0; y--)
            {
                var row = new byte[maskStride];
                for (int x = 0; x < s; x++)
                    if (px[y * stride + x * 4 + 3] == 0) row[x / 8] |= (byte)(0x80 >> (x % 8));
                w.Write(row);
            }
            return ms.ToArray();
        }
    }

    // ---------- replace the icon of an exe ----------
    delegate bool EnumNameProc(IntPtr h, IntPtr type, IntPtr name, IntPtr param);
    delegate bool EnumLangProc(IntPtr h, IntPtr type, IntPtr name, ushort lang, IntPtr param);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern IntPtr LoadLibraryEx(string file, IntPtr h, uint flags);
    [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool EnumResourceNames(IntPtr h, IntPtr type, EnumNameProc cb, IntPtr p);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool EnumResourceLanguages(IntPtr h, IntPtr type, IntPtr name, EnumLangProc cb, IntPtr p);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindResourceEx(IntPtr h, IntPtr type, IntPtr name, ushort lang);
    [DllImport("kernel32.dll")] static extern IntPtr LoadResource(IntPtr h, IntPtr res);
    [DllImport("kernel32.dll")] static extern IntPtr LockResource(IntPtr data);
    [DllImport("kernel32.dll")] static extern uint SizeofResource(IntPtr h, IntPtr res);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern IntPtr BeginUpdateResource(string file, bool deleteExisting);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool UpdateResource(IntPtr h, IntPtr type, IntPtr name, ushort lang, byte[] data, uint size);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool EndUpdateResource(IntPtr h, bool discard);

    static readonly IntPtr RT_ICON = (IntPtr)3, RT_GROUP_ICON = (IntPtr)14;

    class Group { public object Name; public ushort Lang; public List<ushort> Ids = new List<ushort>(); }

    static IntPtr NamePtr(object name) { return name is int ? (IntPtr)(int)name : Marshal.StringToHGlobalUni((string)name); }
    static void FreeName(IntPtr p, object name) { if (!(name is int)) Marshal.FreeHGlobal(p); }

    public static string SetExeIcon(string exe, string ico)
    {
        var groups = new List<Group>();
        IntPtr mod = LoadLibraryEx(exe, IntPtr.Zero, 0x2);   // LOAD_LIBRARY_AS_DATAFILE
        if (mod == IntPtr.Zero) throw new Exception("LoadLibraryEx failed: " + Marshal.GetLastWin32Error());
        try
        {
            var names = new List<object>();
            EnumResourceNames(mod, RT_GROUP_ICON, (h, t, n, p) =>
            {
                names.Add(((long)n >> 16) == 0 ? (object)(int)(long)n : Marshal.PtrToStringUni(n));
                return true;
            }, IntPtr.Zero);
            foreach (var nm in names)
            {
                IntPtr np = NamePtr(nm);
                var langs = new List<ushort>();
                EnumResourceLanguages(mod, RT_GROUP_ICON, np, (h, t, n, l, p) => { langs.Add(l); return true; }, IntPtr.Zero);
                foreach (var l in langs)
                {
                    IntPtr r = FindResourceEx(mod, RT_GROUP_ICON, np, l);
                    int size = (int)SizeofResource(mod, r);
                    var d = new byte[size];
                    Marshal.Copy(LockResource(LoadResource(mod, r)), d, 0, size);
                    var g = new Group { Name = nm, Lang = l };
                    int count = BitConverter.ToUInt16(d, 4);
                    for (int i = 0; i < count; i++) g.Ids.Add(BitConverter.ToUInt16(d, 6 + i * 14 + 12));
                    groups.Add(g);
                }
                FreeName(np, nm);
            }
        }
        finally { FreeLibrary(mod); }

        byte[] icoBytes = File.ReadAllBytes(ico);
        int n2 = BitConverter.ToUInt16(icoBytes, 4);
        object groupName = groups.Count > 0 ? groups[0].Name : (object)1;
        ushort lang = groups.Count > 0 ? groups[0].Lang : (ushort)1033;

        IntPtr hu = BeginUpdateResource(exe, false);
        if (hu == IntPtr.Zero) throw new Exception("BeginUpdateResource failed: " + Marshal.GetLastWin32Error());
        foreach (var g in groups)
        {
            foreach (var id in g.Ids) UpdateResource(hu, RT_ICON, (IntPtr)id, g.Lang, null, 0);
            IntPtr gp = NamePtr(g.Name);
            UpdateResource(hu, RT_GROUP_ICON, gp, g.Lang, null, 0);
            FreeName(gp, g.Name);
        }
        using (var grp = new MemoryStream())
        using (var gw = new BinaryWriter(grp))
        {
            gw.Write((short)0); gw.Write((short)1); gw.Write((short)n2);
            for (int i = 0; i < n2; i++)
            {
                int e = 6 + i * 16;
                int bytes = BitConverter.ToInt32(icoBytes, e + 8), off = BitConverter.ToInt32(icoBytes, e + 12);
                var img = new byte[bytes];
                Array.Copy(icoBytes, off, img, 0, bytes);
                ushort id = (ushort)(i + 1);
                if (!UpdateResource(hu, RT_ICON, (IntPtr)id, lang, img, (uint)bytes))
                    throw new Exception("UpdateResource(icon) failed: " + Marshal.GetLastWin32Error());
                gw.Write(icoBytes, e, 12);
                gw.Write(id);
            }
            byte[] gd = grp.ToArray();
            IntPtr np2 = NamePtr(groupName);
            bool ok = UpdateResource(hu, RT_GROUP_ICON, np2, lang, gd, (uint)gd.Length);
            FreeName(np2, groupName);
            if (!ok) throw new Exception("UpdateResource(group) failed: " + Marshal.GetLastWin32Error());
        }
        if (!EndUpdateResource(hu, false)) throw new Exception("EndUpdateResource failed: " + Marshal.GetLastWin32Error());
        return "replaced " + groups.Count + " icon group(s) with " + n2 + " sizes";
    }
}
