// Finishes the Principe Corse jacket on the player's PC. The paint is the mod's own; the PRINCIPE letters, the relief, the seams and the shine are taken from the game's own Sponsor Racer jacket.
using System;
using System.IO;

public static class Jacket
{
    // where the letters go: middle x, middle y, width, height (on a grid of 1024), turn, colour, edge
    static readonly float[][] Spots = {
        new[] { 158f, 524, 150, 28, -2, 23, 22, 24 }, new[] { 113f, 792, 336, 72, -90, 23, 22, 24 }, new[] { 390f, 808, 302, 72, 90, 242, 240, 233 },
        new[] { 766f, 500, 272, 58, 0, 190, 18, 24, 120, 14, 18 }, new[] { 842f, 128, 200, 42, 0, 242, 240, 233 }, new[] { 330f, 174, 200, 42, 180, 242, 240, 233 },
        new[] { 338f, 473.16f, 33.6f, 7.2f, 0, 242, 240, 233 } };   // on the shield
    const float Crease = 0.107271306f, Wide = 0.45080823f;   // how strong the game's relief is, so that the shading comes out as designed

    sealed class Mask
    {
        public int W, H; float[] a;
        // the letters of the game's logo picture: the bright green part between two rows; tight: without the empty edge
        public Mask(Pic p, int y0, int y1, bool tight)
        {
            int l = p.W, r = 0, t = y1, b = y0; Func<int, bool> on = i => p.C[1][i] > 120 && p.C[0][i] < 140 && p.C[3][i] > 120;
            if (tight) { for (int y = y0; y < y1; y++) for (int x = 0; x < p.W; x++) if (on(y * p.W + x)) { l = Math.Min(l, x); r = Math.Max(r, x + 1); t = Math.Min(t, y); b = Math.Max(b, y + 1); } }
            else { l = 0; r = p.W; t = y0; b = y1; }
            if (r - l < 300 || b - t < 60) throw new InvalidDataException("VERSION: the logo picture is different");
            W = r - l; H = b - t; a = new float[W * H]; for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) a[y * W + x] = on((y + t) * p.W + x + l) ? 1 : 0;
        }
        public float At(double u, double v)     // 0..1 across and down
        {
            double x = u * W - 0.5, y = v * H - 0.5; int i = (int)Math.Floor(x), j = (int)Math.Floor(y); double f = x - i, g = y - j;
            return (float)((P(i, j) * (1 - f) + P(i + 1, j) * f) * (1 - g) + (P(i, j + 1) * (1 - f) + P(i + 1, j + 1) * f) * g);
        }
        float P(int x, int y) { return x < 0 || y < 0 || x >= W || y >= H ? 0 : a[y * W + x]; }
    }
    static void Stamp(Pic to, Mask m, double cx, double cy, double w, double h, double turn, Func<int, int, float> colour, double grow)
    {
        double c = Math.Cos(turn * Math.PI / 180), s = Math.Sin(turn * Math.PI / 180), r = Math.Sqrt(w * w + h * h) / 2 + 3; const int N = 4;
        double[][] near = grow == 0 ? new[] { new double[] { 0, 0 } } : new[] { new double[] { 0, 0 }, new[] { grow, 0 }, new[] { -grow, 0 }, new[] { 0, grow }, new[] { 0, -grow }, new[] { grow, grow }, new[] { -grow, grow }, new[] { grow, -grow }, new[] { -grow, -grow } };
        for (int y = Math.Max(0, (int)(cy - r)); y < Math.Min(to.H, cy + r); y++) for (int x = Math.Max(0, (int)(cx - r)); x < Math.Min(to.W, cx + r); x++)
        {
            float t = 0;
            for (int i = 0; i < N * N; i++)
            {
                double dx = x + (i % N + 0.5) / N - cx, dy = y + (i / N + 0.5) / N - cy; float q = 0;
                foreach (var n in near) { double ex = dx + n[0], ey = dy + n[1], u = c * ex - s * ey, v = s * ex + c * ey; if (Math.Abs(u) < w / 2 + 2 && Math.Abs(v) < h / 2 + 2) q = Math.Max(q, m.At(u / w + 0.5, v / h + 0.5)); }
                t += q;
            }
            t /= N * N; if (t <= 0) continue; int at = y * to.W + x; for (int k = 0; k < 3; k++) to.C[k][at] += (colour(k, y) - to.C[k][at]) * t;
        }
    }
    static float Clip(float v, float a, float b) { return v < a ? a : v > b ? b : v; }

    // game: the folder with the four pictures; own: the folder with the mod's own two; target: the mod folder
    public static void Make(string logo, string wear, string shine, string relief, string own, string target)
    {
        string peds = Path.Combine(target, @"data\ttdb\peds\ttdb_peds_1_3.ttpf"), ui = Path.Combine(target, @"data\ttdb\ui\ttdb_ui.ttpf"); Directory.CreateDirectory(peds); Directory.CreateDirectory(ui);
        Pic l = Pic.Load(logo), nm = Pic.Load(relief), ma = Pic.Load(wear), mb = Pic.Load(shine);
        if (l.W != 1024 || nm.W != 1024 || ma.W != 1024 || mb.W != 512) throw new InvalidDataException("VERSION: the jacket's pictures have another size");

        // the picture: paint, letters, then light creases
        Pic p = Pic.Load(Path.Combine(own, "jacket_base.png")); var word = new Mask(l, 437, 588, true); int n = p.W * p.H;
        foreach (var s in Spots)
        {
            if (s.Length > 8) Stamp(p, word, 2 * s[0], 2 * s[1], 2 * s[2], 2 * s[3], s[4], (k, y) => s[8 + k], 1);
            Stamp(p, word, 2 * s[0], 2 * s[1], 2 * s[2], 2 * s[3], s[4], (k, y) => s[5 + k], 0);
        }
        var g = new float[2][]; for (int k = 0; k < 2; k++) { var a = Pic.Double(nm.C[k], 1024, 1024); for (int i = 0; i < n; i++) a[i] = (float)Math.Round(Clip(a[i], 0, 255)) / 255 * 2 - 1; g[k] = Pic.Blur(a, 2048, 2048, 1.2); }
        var div = new float[n]; for (int y = 0; y < 2048; y++) for (int x = 0; x < 2048; x++)
        {
            int a = Math.Max(0, x - 1), b = Math.Min(2047, x + 1), c = Math.Max(0, y - 1), d = Math.Min(2047, y + 1);
            div[y * 2048 + x] = ((g[0][y * 2048 + b] - g[0][y * 2048 + a]) / (b - a) - (g[1][d * 2048 + x] - g[1][c * 2048 + x]) / (d - c)) / Crease;
        }
        var wide = Pic.Blur(div, 2048, 2048, 5);
        for (int i = 0; i < n; i++)
        {
            float v = div[i], w = wide[i] / Wide, shade = 1 - 0.05f * Clip(-v, 0, 1.5f) - 0.02f * Clip(-w, 0, 1.5f) + 0.025f * Clip(v, 0, 1.2f), dark = (p.C[0][i] + p.C[1][i] + p.C[2][i]) / 3 < 51 ? 0.018f * 255 * Clip(v, 0, 1) : 0;
            for (int k = 0; k < 3; k++) p.C[k][i] = p.C[k][i] * shade + dark;
        }
        p.Save(Path.Combine(peds, "jmxprincipe__corse_00_ab.png"));

        // the shop picture
        Pic t = Pic.Load(Path.Combine(own, "thumb_base.png")); float[] cream = { 236, 232, 222 };
        Stamp(t, new Mask(l, 395, 632, false), 512 / 4.0, 501.5 / 4, 980 / 4.0, 227 / 4.0, 0, (k, y) => cream[k] * (1.08f - 0.24f * (y + 0.5f) / 256), 0); t.Save(Path.Combine(ui, "jmxprincipe__corse_thumb.png"));

        // new leather: the stock jacket's own maps with the wear taken out, and full seams
        n = 1024 * 1024; var seam = new float[n]; for (int i = 0; i < n; i++) seam[i] = Math.Abs(ma.C[1][i] - 128); seam = Pic.Blur(seam, 1024, 1024, 1.5);
        for (int i = 0; i < n; i++)
        {
            float s = Clip(seam[i] / 12, 0, 1), q = 0.55f + 0.45f * s; ma.C[0][i] = ma.C[0][i] * 0.2f + 4; ma.C[2][i] = 128 + (ma.C[2][i] - 128) * (0.45f + 0.55f * s);
            for (int k = 0; k < 2; k++) nm.C[k][i] = 128 + (nm.C[k][i] - 128) * q;
        }
        for (int i = 0; i < 512 * 512; i++) { float v = mb.C[1][i], metal = Clip((v - 215) / 20, 0, 1); mb.C[1][i] = metal * v + (1 - metal) * (174 + 0.3f * (v - 167)); }
        Dds.Save(Path.Combine(peds, "jmxjacket__leather_02_ma.dds"), ma, "bc7", 9); Dds.Save(Path.Combine(peds, "jmxjacket__leather_13_mb.dds"), mb, "bc7", 8); Dds.Save(Path.Combine(peds, "jmxjacket__leather_04_nm.dds"), nm, "bc5", 9);
    }
}
