// Builds the Principe Multivia 1200 from multivia.dat and from copies of two bikes out of your own game.
// The engine and the inner workings come from your game's Esskey; multivia.dat only says which pieces to take and where they go.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

public static class MultiviaBuilder
{
    static readonly double[][] Rule = { new[] { 1.1, 0 }, new[] { 1.21, 0 }, new[] { 1.331, 0 }, new[] { 1.1, 0.0266 }, new[] { 1.1, -0.0280 } };
    static readonly double[] Shift = { 0, 0.0675, -0.005 }, Origin = { 0, 0.0266, -0.0280 };

    static string Text(BinaryReader r) { return Encoding.UTF8.GetString(r.ReadBytes(r.ReadInt32())); }
    static int[] Ints(BinaryReader r, int n) { var a = new int[n]; Buffer.BlockCopy(r.ReadBytes(4 * n), 0, a, 0, 4 * n); return a; }
    static uint U32(byte[] b, long o) { return BitConverter.ToUInt32(b, checked((int)o)); }
    static void Put(byte[] b, int o, byte[] v) { Buffer.BlockCopy(v, 0, b, o, v.Length); }
    static bool Same(byte[] a, byte[] hash)
    {
        byte[] h; using (var s = SHA256.Create()) h = s.ComputeHash(a);
        for (int i = 0; i < 32; i++) if (h[i] != hash[i]) return false;
        return true;
    }
    static string Place(string root, string rel)
    {
        string full = Path.GetFullPath(Path.Combine(root, rel.Replace('/', Path.DirectorySeparatorChar)));
        if (!full.StartsWith(Path.GetFullPath(root) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("Bad path in multivia.dat: " + rel);
        return full;
    }
    static byte[] Source(string root, string rel, byte[] hash)
    {
        string p = Place(root, rel);
        if (!File.Exists(p)) throw new InvalidDataException("VERSION: missing " + rel);
        byte[] b = File.ReadAllBytes(p);
        if (!Same(b, hash)) throw new InvalidDataException("VERSION: different " + rel);
        return b;
    }

    // sources: a folder with the copies "esskey" and "sanchez"; target: the mod folder to write. Returns the number of files.
    public static int Build(string dat, string sources, string target)
    {
        byte[] all = File.ReadAllBytes(dat), body;
        if (all.Length < 9 || Encoding.ASCII.GetString(all, 0, 4) != "MVP1") throw new InvalidDataException("multivia.dat is damaged. Unpack the zip again.");
        body = new byte[BitConverter.ToInt32(all, 4)];
        using (var z = new DeflateStream(new MemoryStream(all, 8, all.Length - 8), CompressionMode.Decompress))
            for (int at = 0, n; at < body.Length; at += n) { n = z.Read(body, at, body.Length - at); if (n == 0) throw new InvalidDataException("multivia.dat is damaged. Unpack the zip again."); }
        var r = new BinaryReader(new MemoryStream(body)); int files = r.ReadInt32();
        for (int f = 0; f < files; f++)
        {
            byte kind = r.ReadByte(); string rel = Text(r); byte[] want = r.ReadBytes(32), made = kind == 0 ? Data(r, sources) : Model(r, sources);
            if (!Same(made, want)) throw new InvalidDataException("CHECK: " + rel);
            string p = Place(target, rel); Directory.CreateDirectory(Path.GetDirectoryName(p)); File.WriteAllBytes(p, made);
        }
        return files;
    }

    static byte[] Data(BinaryReader r, string root)
    {
        var made = new byte[r.ReadInt32()]; var src = new byte[r.ReadInt32()][];
        for (int i = 0; i < src.Length; i++) { string n = Text(r); src[i] = Source(root, n, r.ReadBytes(32)); }
        int ops = r.ReadInt32(); byte[] list = r.ReadBytes(9 * ops), fresh = r.ReadBytes(r.ReadInt32()); int at = 0, used = 0;
        for (int i = 0; i < ops; i++)
        {
            int s = (sbyte)list[9 * i], o = BitConverter.ToInt32(list, 9 * i + 1), n = BitConverter.ToInt32(list, 9 * i + 5);
            if (s < 0) { Buffer.BlockCopy(fresh, used, made, at, n); used += n; } else Buffer.BlockCopy(src[s], o, made, at, n);
            at += n;
        }
        return made;
    }

    static byte[] Model(BinaryReader r, string root)
    {
        string name = Text(r); byte[] file = Source(root, name, r.ReadBytes(32)), head = r.ReadBytes(16);
        var stock = new byte[file.Length - 16]; Buffer.BlockCopy(file, 16, stock, 0, stock.Length);
        // numbers: most are the Esskey's own, 10 % larger
        int size = r.ReadInt32(), n = r.ReadInt32(); int[] where = Ints(r, n); byte[] rule = r.ReadBytes(n); var sys = new byte[size]; Buffer.BlockCopy(stock, 0, sys, 0, size);
        for (int i = 0; i < n; i++)
        {
            int o = 4 * where[i];
            if (rule[i] == 255) Put(sys, o, r.ReadBytes(4));
            else { double v = (double)BitConverter.ToSingle(stock, o) * Rule[rule[i]][0] + Rule[rule[i]][1]; Put(sys, o, BitConverter.GetBytes((float)v)); }
        }
        // shapes: the Multivia's own, with empty places for the engine
        byte[] g = r.ReadBytes(r.ReadInt32()); int fixes = r.ReadInt32(); for (int i = 0; i < fixes; i++) Engine(r, stock, g);
        var made = new byte[16 + size + g.Length]; Put(made, 0, head); Put(made, 16, sys); Put(made, 16 + size, g); return made;
    }

    static readonly int[][] Axes = { new[] { 2, 1, 0 }, new[] { 2, 0, 1 }, new[] { 0, 1, 2 } };
    sealed class Box
    {
        public readonly double[] Min = new double[3], Step = new double[3]; public readonly int[] Axis;
        public Box(byte[] b, int o) { for (int i = 0; i < 3; i++) { Min[i] = BitConverter.ToSingle(b, o + 4 * i); Step[i] = BitConverter.ToSingle(b, o + 16 + 4 * i); } Axis = Axes[U32(b, o + 12)]; }
    }

    static void Engine(BinaryReader r, byte[] stock, byte[] g)
    {
        int vertices = r.ReadInt32(), index = r.ReadInt32(); var pieces = new int[r.ReadInt32()][][]; int before = 0; var box = new Box(g, vertices + 0x60);
        for (int p = 0; p < pieces.Length; p++)
        {
            int positions = r.ReadInt32(), triangles = r.ReadInt32(); var from = new Box(r.ReadBytes(28), 0); int count = r.ReadInt32(), to = r.ReadInt32(); int[] take = Ints(r, r.ReadInt32()), slots = Ints(r, 3 * r.ReadInt32());
            // the wanted triangles, and the corners they use, in order
            int[][] tri = Triangles(stock, triangles); var seen = new SortedDictionary<int, int>(); var part = new int[tri.Length][];
            foreach (int t in take) foreach (int c in tri[t]) seen[c] = 0;
            var corner = new int[seen.Count]; seen.Keys.CopyTo(corner, 0); if (corner.Length != count) throw new InvalidDataException("CHECK: engine corners");
            for (int i = 0; i < count; i++) seen[corner[i]] = before + i;
            foreach (int t in take) part[t] = new[] { seen[tri[t][0]], seen[tri[t][1]], seen[tri[t][2]] };
            for (int i = 0; i < count; i++)
            {
                uint a = U32(stock, positions + 8 * corner[i]), b = U32(stock, positions + 8 * corner[i] + 4); double[] q = { a >> 8, (a & 255) | (b & 0xffff) << 8, b >> 16 }, v = new double[3]; var w = new ulong[3];
                for (int k = 0; k < 3; k++) v[from.Axis[k]] = from.Min[k] + q[k] * from.Step[k];
                for (int k = 0; k < 3; k++) { v[k] = v[k] + Shift[k]; v[k] = v[k] - Origin[k]; }
                for (int k = 0; k < 3; k++) w[k] = (ulong)Math.Max(0, Math.Min(k == 2 ? 0xffff : 0xffffff, Math.Round((v[box.Axis[k]] - box.Min[k]) / box.Step[k])));
                Put(g, to + 8 * i, BitConverter.GetBytes((uint)(w[0] << 8 | w[1] & 255))); Put(g, to + 8 * i + 4, BitConverter.GetBytes((uint)(w[1] >> 8 | w[2] << 16)));
                for (int s = 0; s < slots.Length; s += 3) Buffer.BlockCopy(stock, slots[s] + slots[s + 1] * corner[i], g, slots[s + 2] + slots[s + 1] * i, slots[s + 1]);
            }
            before += count; pieces[p] = part;
        }
        // the triangle list: engine and body in the order they are drawn
        int total = r.ReadInt32(); byte[] isEngine = r.ReadBytes((total + 7) / 8), refs = r.ReadBytes(r.ReadInt32()), own = r.ReadBytes(r.ReadInt32()); int ne = 0, no = 0, owned = own.Length / 6, done = 0;
        int groups = BitConverter.ToUInt16(g, index), at = index + 12 + 16 * groups, list = at + 4 * total; if (U32(g, index + 4) != total) throw new InvalidDataException("CHECK: triangle count");
        for (int m = 0; m < groups; m++)
        {
            uint h = U32(g, index + 12 + 16 * m); int corners = (int)(h & 127) + 1, count = (int)(h >> 7 & 127) + 1; var local = new Dictionary<int, uint>();
            for (int i = 0; i < count; i++, done++)
            {
                var t = new int[3];
                if ((isEngine[done >> 3] >> (7 - (done & 7)) & 1) != 0) { int x = BitConverter.ToInt32(refs, 4 * ne++); t = pieces[x >> 24][x & 0xffffff]; }
                else { for (int k = 0; k < 3; k++) t[k] = BitConverter.ToUInt16(own, 2 * (no + k * owned)); no++; }
                uint w = 0;
                for (int k = 0; k < 3; k++) { uint l; if (!local.TryGetValue(t[k], out l)) { l = (uint)local.Count; local[t[k]] = l; Put(g, list, BitConverter.GetBytes((ushort)t[k])); list += 2; } w |= l << 7 * k; }
                Put(g, at + 4 * done, BitConverter.GetBytes(w | (uint)m << 21)); // the game's damage look needs the group's number in the upper bits
            }
            if (local.Count != corners) throw new InvalidDataException("CHECK: corners of a group");
        }
        if (done != total || list != at + 4 * total + 2 * (int)U32(g, index + 8)) throw new InvalidDataException("CHECK: triangle list");
    }

    static int[][] Triangles(byte[] b, int o)
    {
        int groups = BitConverter.ToUInt16(b, o), total = (int)U32(b, o + 4), at = o + 12 + 16 * groups, list = at + 4 * total, done = 0; var t = new int[total][];
        for (int m = 0; m < groups; m++)
        {
            uint h = U32(b, o + 12 + 16 * m); int corners = (int)(h & 127) + 1, count = (int)(h >> 7 & 127) + 1;
            for (int i = 0; i < count; i++, done++) { uint w = U32(b, at + 4 * done); t[done] = new int[3]; for (int k = 0; k < 3; k++) t[done][k] = BitConverter.ToUInt16(b, list + 2 * (int)(w >> 7 * k & 127)); }
            list += 2 * corners;
        }
        return t;
    }
}
