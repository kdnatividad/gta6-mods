// Builds files from recipe.dat and from files of your own game: recipe.dat says which pieces to take, and holds what is new.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;

public static class KennyRecipe
{
    static string Text(BinaryReader r) { return Encoding.UTF8.GetString(r.ReadBytes(r.ReadInt32())); }
    static bool Same(byte[] a, byte[] hash)
    {
        byte[] h; using (var s = SHA256.Create()) h = s.ComputeHash(a);
        for (int i = 0; i < 32; i++) if (h[i] != hash[i]) return false;
        return true;
    }
    static string Place(string root, string rel)
    {
        string full = Path.GetFullPath(Path.Combine(root, rel.Replace('/', Path.DirectorySeparatorChar)));
        if (!full.StartsWith(Path.GetFullPath(root) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("Bad path in recipe.dat: " + rel);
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

    // sources: the folder with the files out of your game; target: the mod folder to write. Returns the number of files.
    public static int Build(string dat, string sources, string target)
    {
        byte[] all = File.ReadAllBytes(dat), body;
        if (all.Length < 9 || Encoding.ASCII.GetString(all, 0, 4) != "MVP1") throw new InvalidDataException("recipe.dat is damaged. Unpack the zip again.");
        body = new byte[BitConverter.ToInt32(all, 4)];
        using (var z = new DeflateStream(new MemoryStream(all, 8, all.Length - 8), CompressionMode.Decompress))
            for (int at = 0, n; at < body.Length; at += n) { n = z.Read(body, at, body.Length - at); if (n == 0) throw new InvalidDataException("recipe.dat is damaged. Unpack the zip again."); }
        var r = new BinaryReader(new MemoryStream(body)); int files = r.ReadInt32();
        for (int f = 0; f < files; f++)
        {
            byte kind = r.ReadByte(); string rel = Text(r); byte[] want = r.ReadBytes(32), made; if (kind != 0) throw new InvalidDataException("recipe.dat is damaged. Unpack the zip again."); made = Data(r, sources);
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
}
