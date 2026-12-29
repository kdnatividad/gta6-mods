// Pictures for clothes, made on the player's PC: reads PNG files, blurs, and writes the two compressed forms the game uses for leather (BC7 and BC5, as DDS).
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

public sealed class Pic
{
    public int W, H; public float[][] C; // red, green, blue, alpha
    public Pic(int w, int h, int n) { W = w; H = h; C = new float[n][]; for (int i = 0; i < n; i++) C[i] = new float[w * h]; }
    public static Pic Load(string file)
    {
        using (var b = new Bitmap(file))
        using (var c = new Bitmap(b.Width, b.Height, PixelFormat.Format32bppArgb))
        {
            // copied pixel by pixel, not drawn: drawing would mix in the alpha
            var r = new Rectangle(0, 0, b.Width, b.Height); var d = b.LockBits(r, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb); var raw = new byte[4 * b.Width * b.Height];
            for (int y = 0; y < b.Height; y++) Marshal.Copy(IntPtr.Add(d.Scan0, y * d.Stride), raw, 4 * b.Width * y, 4 * b.Width);
            b.UnlockBits(d); var p = new Pic(b.Width, b.Height, 4);
            for (int i = 0; i < p.W * p.H; i++) { p.C[0][i] = raw[4 * i + 2]; p.C[1][i] = raw[4 * i + 1]; p.C[2][i] = raw[4 * i]; p.C[3][i] = raw[4 * i + 3]; }
            return p;
        }
    }
    static byte B(float v) { return (byte)Math.Max(0, Math.Min(255, (int)(v + 0.5f))); }
    public Bitmap ToBitmap()
    {
        var b = new Bitmap(W, H, PixelFormat.Format24bppRgb); var d = b.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb); var row = new byte[3 * W];
        for (int y = 0; y < H; y++) { for (int x = 0; x < W; x++) for (int k = 0; k < 3; k++) row[3 * x + k] = B(C[2 - k][y * W + x]); Marshal.Copy(row, 0, IntPtr.Add(d.Scan0, y * d.Stride), 3 * W); }
        b.UnlockBits(d); return b;
    }
    public void Save(string file) { using (var b = ToBitmap()) b.Save(file, ImageFormat.Png); }

    // soft focus; the picture goes on at the other side, as clothing patterns do
    public static float[] Blur(float[] a, int w, int h, double s)
    {
        int r = Math.Max(1, (int)Math.Ceiling(4 * s)); var k = new float[2 * r + 1]; double t = 0; for (int i = -r; i <= r; i++) t += Math.Exp(-i * i / (2 * s * s)); for (int i = -r; i <= r; i++) k[i + r] = (float)(Math.Exp(-i * i / (2 * s * s)) / t);
        var m = new float[a.Length]; var o = new float[a.Length];
        Parallel.For(0, h, y => { for (int x = 0; x < w; x++) { float v = 0; for (int i = -r; i <= r; i++) v += k[i + r] * a[y * w + ((x + i) % w + w) % w]; m[y * w + x] = v; } });
        Parallel.For(0, h, y => { for (int i = -r; i <= r; i++) { float q = k[i + r]; int z = ((y + i) % h + h) % h * w; for (int x = 0; x < w; x++) o[y * w + x] += q * m[z + x]; } });
        return o;
    }
    static float Cubic(float x) { x = Math.Abs(x); return x < 1 ? (1.5f * x - 2.5f) * x * x + 1 : x < 2 ? ((-0.5f * x + 2.5f) * x - 4) * x + 2 : 0; }
    // twice as large, smoothly
    public static float[] Double(float[] a, int w, int h)
    {
        var m = new float[2 * w * h]; var o = new float[4 * w * h];
        for (int y = 0; y < h; y++) for (int x = 0; x < 2 * w; x++) m[y * 2 * w + x] = Along(a, y * w, 1, w, x);
        for (int x = 0; x < 2 * w; x++) for (int y = 0; y < 2 * h; y++) o[y * 2 * w + x] = Along(m, x, 2 * w, h, y);
        return o;
    }
    static float Along(float[] a, int from, int step, int n, int x)
    {
        float c = (x + 0.5f) / 2 - 0.5f, v = 0, t = 0; int f = (int)Math.Floor(c);
        for (int i = f - 1; i <= f + 2; i++) { if (i < 0 || i >= n) continue; float q = Cubic(c - i); v += q * a[from + step * i]; t += q; }
        return v / t;
    }
}

public static class Dds
{
    static readonly int[] W4 = { 0, 4, 9, 13, 17, 21, 26, 30, 34, 38, 43, 47, 51, 55, 60, 64 };
    // form: "bc7" (four channels) or "bc5" (the first two)
    public static void Save(string file, Pic p, string form, int levels)
    {
        bool seven = form == "bc7"; int w = p.W, h = p.H; var cur = p.C;
        using (var f = new BinaryWriter(File.Create(file)))
        {
            foreach (int v in new[] { 0x20534444, 124, 0xA1007, h, w, w * h, 1, levels }) f.Write(v);
            f.Write(new byte[44]); foreach (int v in new[] { 32, 4, 0x30315844, 0, 0, 0, 0, 0, 0x401008, 0, 0, 0, 0, seven ? 98 : 83, 3, 0, 1, 0 }) f.Write(v);
            for (int l = 0; l < levels; l++)
            {
                int bw = w / 4, bh = h / 4; var o = new ulong[2 * bw * bh]; var c = cur; int ww = w;
                Parallel.For(0, bh, y =>
                {
                    var b = new float[seven ? 4 : 2][]; for (int k = 0; k < b.Length; k++) b[k] = new float[16];
                    for (int x = 0; x < bw; x++)
                    {
                        for (int k = 0; k < b.Length; k++) for (int i = 0; i < 16; i++) b[k][i] = c[k][(4 * y + i / 4) * ww + 4 * x + i % 4];
                        int at = 2 * (y * bw + x);
                        if (seven) Bc7(b, out o[at], out o[at + 1]); else { o[at] = Bc4(b[0]); o[at + 1] = Bc4(b[1]); }
                    }
                });
                foreach (ulong v in o) f.Write(v);
                var half = new float[c.Length][];
                for (int k = 0; k < c.Length; k++) { half[k] = new float[w / 2 * (h / 2)]; for (int y = 0; y < h / 2; y++) for (int x = 0; x < w / 2; x++) half[k][y * (w / 2) + x] = (c[k][2 * y * w + 2 * x] + c[k][2 * y * w + 2 * x + 1] + c[k][(2 * y + 1) * w + 2 * x] + c[k][(2 * y + 1) * w + 2 * x + 1]) / 4; }
                cur = half; w /= 2; h /= 2;
            }
        }
    }
    // mode 6: one line of colours for each 4 x 4 pixels, in 16 steps
    static void Bc7(float[][] b, out ulong lo, out ulong hi)
    {
        var m = new double[4]; var cov = new double[4, 4]; double[] v = { 1, 1, 1, 1 };
        for (int k = 0; k < 4; k++) { for (int i = 0; i < 16; i++) m[k] += b[k][i]; m[k] /= 16; }
        for (int j = 0; j < 4; j++) for (int k = 0; k < 4; k++) for (int i = 0; i < 16; i++) cov[j, k] += (b[j][i] - m[j]) * (b[k][i] - m[k]);
        int top = 0; for (int k = 1; k < 4; k++) if (cov[k, k] > cov[top, top]) top = k; for (int k = 0; k < 4; k++) v[k] = cov[top, k];
        for (int n = 0; n < 12; n++) { var u = new double[4]; double s = 0; for (int j = 0; j < 4; j++) { for (int k = 0; k < 4; k++) u[j] += cov[j, k] * v[k]; s += u[j] * u[j]; } if (s < 1e-12) { v = new double[] { 1, 0, 0, 0 }; break; } s = 1 / Math.Sqrt(s); for (int j = 0; j < 4; j++) v[j] = u[j] * s; }
        double t0 = 0, t1 = 0; for (int i = 0; i < 16; i++) { double t = 0; for (int k = 0; k < 4; k++) t += (b[k][i] - m[k]) * v[k]; t0 = Math.Min(t0, t); t1 = Math.Max(t1, t); }
        double best = double.MaxValue; var Q = new int[2, 4]; var P = new int[2]; var I = new int[16]; var q = new int[2, 4]; var ix = new int[16];
        for (int p = 0; p < 4; p++)
        {
            int[] pb = { p >> 1, p & 1 }; double uu = 0, r = 0;
            for (int e = 0; e < 2; e++) for (int k = 0; k < 4; k++) q[e, k] = (int)Math.Max(0, Math.Min(127, Math.Round((Math.Max(0, Math.Min(255, m[k] + v[k] * (e == 0 ? t0 : t1))) - pb[e]) / 2)));
            for (int k = 0; k < 4; k++) { double d = 2 * q[1, k] + pb[1] - 2 * q[0, k] - pb[0]; uu += d * d; } if (uu < 1) uu = 1;
            for (int i = 0; i < 16; i++)
            {
                double z = 0; for (int k = 0; k < 4; k++) z += (b[k][i] - 2 * q[0, k] - pb[0]) * (2 * q[1, k] + pb[1] - 2 * q[0, k] - pb[0]);
                z = z / uu * 64; int g = 0; while (g < 15 && z > (W4[g] + W4[g + 1]) / 2.0) g++; ix[i] = g;
                for (int k = 0; k < 4; k++) { double d = b[k][i] - ((2 * q[0, k] + pb[0]) * (64 - W4[g]) + (2 * q[1, k] + pb[1]) * W4[g] + 32 >> 6); r += d * d; }
            }
            if (r < best) { best = r; Array.Copy(q, Q, 8); P[0] = pb[0]; P[1] = pb[1]; Array.Copy(ix, I, 16); }
        }
        if (I[0] > 7) { for (int k = 0; k < 4; k++) { int t = Q[0, k]; Q[0, k] = Q[1, k]; Q[1, k] = t; } int s = P[0]; P[0] = P[1]; P[1] = s; for (int i = 0; i < 16; i++) I[i] = 15 - I[i]; }
        lo = 1UL << 6; int at = 7; for (int k = 0; k < 4; k++) for (int e = 0; e < 2; e++) { lo |= (ulong)(uint)Q[e, k] << at; at += 7; }
        lo |= (ulong)(uint)P[0] << 63; hi = (ulong)(uint)P[1] | (ulong)(uint)I[0] << 1; at = 4; for (int i = 1; i < 16; i++) { hi |= (ulong)(uint)I[i] << at; at += 4; }
    }
    static ulong Bc4(float[] x)
    {
        float hi = x[0], lo = x[0]; foreach (float q in x) { hi = Math.Max(hi, q); lo = Math.Min(lo, q); }
        int a = (int)Math.Max(0, Math.Min(255, Math.Round(hi))), b = (int)Math.Max(0, Math.Min(255, Math.Round(lo))); if (a == b) { a = Math.Min(a + 1, 255); if (a == b) b--; }
        var pal = new float[8]; pal[0] = a; pal[1] = b; for (int k = 1; k < 7; k++) pal[k + 1] = ((7 - k) * a + k * b) / 7f;
        ulong v = (ulong)(uint)a | (ulong)(uint)b << 8;
        for (int i = 0; i < 16; i++) { int g = 0; for (int k = 1; k < 8; k++) if (Math.Abs(x[i] - pal[k]) < Math.Abs(x[i] - pal[g])) g = k; v |= (ulong)(uint)g << 16 + 3 * i; }
        return v;
    }
}
