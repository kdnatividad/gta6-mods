// Puts the add-ons by Kenny's Garage into copies of five lists of your own game, so that shops sell them and a Pay 'n' Spray can register the Multivia:
//   items (catalog_sp), prices (catalog_price_sp), starting unlocks (catalog_awards_sp), everything that can be unlocked (catalog_unlocks_sp), shop pages (catalog_shop_sp)
// It works on the XML text that vicerpf makes of them. Nothing of the game is in here: every new entry is a copy of one of your game's own, with another number in it.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

public class KennyLists
{
    // ---- the four things that can go in
    const uint Esskey = 0x0569912B, EsskeySlots = 0x6D094AE0, EsskeySpec = 0x6273C722; const string EsskeyLong = "a78e4a02c8a3153c";
    static readonly uint Bike = Jo("multivia_name"), BikeSlots = Jo("multivia_slots"), BikeSpec = Jo("multivia_kit"); const string BikeLong = "76895df69bae30bc";
    const uint StockJacket = 0xB0BAB3F2, StockBoots = 0xB4C7E277, LastBoots = 0xE0C83A77;
    static readonly uint Jacket = Jo("jmxprincipe_corse_jacket"); const string JacketLong = "a575929c5e5c6fb3";
    static readonly string[] BootColours = { "black", "white", "red", "black_red" };

    class Part { public string Name, Page, Model; public uint Spare, Category, Section; public int Dollars; }
    // Spare: an entry of the game's item list that nothing else uses, the part takes its place. Section: the kind of part the shop files it under.
    static readonly Part[] Parts = {
        new Part { Name = "mammoth_crash_bars",       Page = "brackets", Spare = 0x3FAAB4E1, Category = 0x63E5615D, Section = 0x731D1927, Dollars = 246, Model = "25e4f637a8c231af" },
        new Part { Name = "mammoth_top_bag_bracket",  Page = "brackets", Spare = 0x6B17F241, Category = 0x387F59C4, Section = 0x707A6C65, Dollars = 167, Model = "563047321a3344ef" },
        new Part { Name = "mammoth_pannier_brackets", Page = "brackets", Spare = 0x6418F782, Category = 0x41D7D4B0, Section = 0x6A3DB192, Dollars = 335, Model = "9f0e85e2ae18202d" },
        new Part { Name = "mammoth_guard_bags",       Page = "bags",     Spare = 0x506A2EF0, Category = 0x8CC1B59E, Section = 0x050257B2, Dollars = 199, Model = "cc43626eebb8db1a" },
        new Part { Name = "mammoth_tank_bag",         Page = "bags",     Spare = 0x81C7775A, Category = 0x5CDD495F, Section = 0xA44B452A, Dollars = 134, Model = "8ae37dbae3c5ee39" },
        new Part { Name = "mammoth_side_panniers",    Page = "bags",     Spare = 0x663F3A7D, Category = 0xB4968B29, Section = 0x11E06EAD, Dollars = 346, Model = "346c18fa67ab6820" },
        new Part { Name = "mammoth_top_bag",          Page = "bags",     Spare = 0x701A8DAD, Category = 0xE53E9017, Section = 0xBE7EF588, Dollars = 135, Model = "1bb2b037bd5cc776" },
        new Part { Name = "mammoth_driving_lights",   Page = null,       Spare = 0x43B2BEF4, Category = 0x38DF8E55, Section = 0,          Dollars = 25,  Model = "09a05b01ebefc022" } };
    static uint Slot(Part p) { return Jo("multivia_slot_" + p.Name); }
    static bool OwnSlot(Part p) { return p.Name != "mammoth_top_bag_bracket"; }   // roof accessories already have a slot on the Esskey
    static uint Page(string n) { return Jo("mammoth_shop_" + n); }
    static uint Boot(string c) { return Jo("jmxboots_shop_" + c); }
    static readonly Dictionary<string, string> BootLong = new Dictionary<string, string> { { "black", "9cc81e0c7b88e9a4" }, { "white", "18b6c16ed29ae903" }, { "red", "507d53f1a820042a" }, { "black_red", "35e43633df2991db" } };

    // ---- which add-ons go into which list. A list that already has one (from another folder) is left alone for that one.
    readonly List<string> L; readonly string kind; readonly HashSet<string> todo;
    KennyLists(string kind, List<string> lines, HashSet<string> todo) { this.kind = kind; L = lines; this.todo = todo; }
    static uint Mark(string kind, string mod) { return mod == "multivia" ? (kind == "shop" ? Page("brackets") : Bike) : mod == "principe-corse-jacket" ? Jacket : Boot("black"); }
    /// true when every add-on is in the finished list
    public static bool Check(string kind, string file, string[] mods) { string t = File.ReadAllText(file, Encoding.UTF8); foreach (string m in mods) if (t.IndexOf(H(Mark(kind, m)), StringComparison.Ordinal) < 0) return false; return true; }
    public static int Passes(string kind) { return kind == "awards" || kind == "unlocks" ? 1 : 2; }

    /// Edits one XML file. Gives back the add-ons it put in (pass 1), or takes that answer (pass 2).
    public static string[] Edit(string kind, string file, string[] mods, int pass)
    {
        var lines = new List<string>(File.ReadAllText(file, Encoding.UTF8).Split('\n')); var todo = new HashSet<string>(mods);
        if (pass == 1) foreach (string m in mods) { string k = H(Mark(kind, m)); if (lines.Exists(l => l.Contains(k))) todo.Remove(m); }
        var x = new KennyLists(kind, lines, todo);
        try { if (pass == 1) x.First(); else x.Second(); }
        catch (Exception e) { throw new InvalidDataException("LIST: " + kind + ", step " + pass + ": " + e.Message); }
        File.WriteAllText(file, string.Join("\n", lines), new UTF8Encoding(false));
        var done = new List<string>(); foreach (string m in mods) if (todo.Contains(m)) done.Add(m); return done.ToArray();
    }
    void First()
    {
        if (kind == "items") { if (Has("multivia")) { SpareItems(); BikeItem(); } if (Has("principe-corse-jacket")) Clothes(Jacket, StockJacket, JacketLong, 0x69F67514, "jmxprincipe_corse_title", 0x4F59160C, "jmxprincipe_corse_colour"); if (Has("jason-boots")) foreach (string c in BootColours) Clothes(Boot(c), StockBoots, BootLong[c], 0xE3428025, "jmxboots_title", 0xD50E4DC7, "jmxboots_colour_" + c); }
        if (kind == "prices") { if (Has("multivia")) { SparePrices(); BikePrices(); } if (Has("principe-corse-jacket")) ClothesPrice(Jacket, StockJacket, 106, 105); if (Has("jason-boots")) foreach (string c in BootColours) ClothesPrice(Boot(c), StockBoots, 137, 149); }
        if (kind == "awards") { if (Has("multivia")) Award(Bike, Esskey); if (Has("principe-corse-jacket")) Award(Jacket, StockJacket); if (Has("jason-boots")) foreach (string c in BootColours) Award(Boot(c), StockBoots); }
        if (kind == "unlocks") { if (Has("multivia")) Unlock(Bike); if (Has("principe-corse-jacket")) Unlock(Jacket); if (Has("jason-boots")) foreach (string c in BootColours) Unlock(Boot(c)); }
        if (kind == "shop") { if (Has("multivia")) BikePages(); if (Has("principe-corse-jacket")) ClothesPage(StockJacket, StockJacket, new[] { Jacket }); if (Has("jason-boots")) ClothesPage(LastBoots, StockBoots, Array.ConvertAll(BootColours, c => Boot(c))); }
    }
    void Second()       // what goes inside something that was new in the first step
    {
        if (!Has("multivia")) return;
        if (kind == "items") foreach (Part p in Parts) if (OwnSlot(p)) { int[] s = Inner(Cats, BikeSlots, "_0xE1B6DAA6"); Insert(s, Slot(p), new[] { "        <Item type=\"_0x282707AA\">", "          <kEY>" + H(Slot(p)) + "</kEY>", "          <_0xA0562F2C>1</_0xA0562F2C>", "          <_0x79520B8F>-1</_0x79520B8F>", "        </Item>" }); }
        if (kind == "prices") foreach (Part p in Parts) if (OwnSlot(p))
        {
            int[] s = Inner(Offers, Bike, "_0x55A6049B"); int[] r = Rows(s)[0].At; var e = L.GetRange(r[0], r[1] - r[0]); uint row = Jo("multivia_offer_" + p.Name);
            string first = Regex.Match(e[1], "<kEY>(\\w+)<").Groups[1].Value; var b = Regex.Matches(string.Join("\n", e), "<_0xAC2F285C>(\\w+)<"); Need(b.Count == 1, "offer of the Esskey");
            Insert(s, row, Swap(Swap(e, first, H(row), 1), b[0].Groups[1].Value, H(Slot(p)), 1));
        }
        if (kind == "shop") BikePages2();
    }
    bool Has(string mod) { return todo.Contains(mod); }

    // ---- items
    const string Cats = "  <_0x2DE9C089", Items = "    <_0xC53812FF", Texts = "  <_0x50B297C8";
    void SpareItems()
    {
        foreach (Part p in Parts)
        {
            int[] s = Section(Items); int[] r = Row(s, p.Spare); var e = L.GetRange(r[0], r[1] - r[0]); Need(e.FindAll(l => l.Contains(H(p.Spare))).Count >= 2, "spare entry " + H(p.Spare));
            Set(e, "_0x7A5C560D", H(p.Category)); Set(e, "Group", "0x7A5E4819"); Set(e, "_0x093520C7", "0x00000000"); Set(e, "flags hex=\"1\"", "0000000000000000"); Set(e, "_0xA56A5DFC hex=\"1\"", p.Model); Set(e, "_0x6C42F444", H(Jo(p.Name))); Set(e, "_0x324BFBB5", "0x00000000");
            // the game's entry has two tags, the part needs one
            int t = e.FindIndex(l => l.Contains("<_0xBB4D7354 n=\"2\">")); Need(t > 0, "tags of " + H(p.Spare)); string ind = Indent(e[t]) + "  "; int a = t + 1, b = e.IndexOf(ind + "</Item>", a) + 1; Need(b > a && e[a].StartsWith(ind + "<Item") && e[b].StartsWith(ind + "<Item"), "tags of " + H(p.Spare));
            for (int i = a; i < b; i++) { if (e[i].Contains("<_0x9EA8B8F4>")) e[i] = Value(e[i], "1"); if (e[i].Contains("<_0xAC2F285C>")) e[i] = Value(e[i], "0xD7E2D44A"); }
            e[t] = e[t].Replace("\"2\"", "\"1\""); e[b] = e[b].Replace("<Item", "<Item delete=\"1\"");
            L.RemoveRange(r[0], r[1] - r[0]); L.InsertRange(r[0], e);
            Insert(Section(Texts), p.Spare, NameRow(p.Spare, Jo(p.Name + "_label")));
        }
    }
    void BikeItem()
    {
        Insert(Section(Cats), BikeSlots, Swap(Entry(Cats, EsskeySlots), H(EsskeySlots), H(BikeSlots), 1));
        foreach (Part p in Parts) if (OwnSlot(p)) Insert(Inner(Cats, p.Category, "_0x8EA5D8A6"), Slot(p), new[] { "        <Item type=\"_0x722BDB27\">", "          <kEY>" + H(Slot(p)) + "</kEY>", "        </Item>" });
        Insert(Section(Items), Bike, Swap(Swap(Swap(Swap(Entry(Items, Esskey), H(Esskey), H(Bike), 2), H(EsskeySlots), H(BikeSlots), 1), H(EsskeySpec), H(BikeSpec), 1), EsskeyLong, BikeLong, 1));
        Insert(Section(Texts), Bike, NameRow(Bike, Bike));
    }
    static string[] NameRow(uint key, uint text)
    {
        var o = new List<string> { "    <Item type=\"_0x00000106\">", "      <_0x6098A50E>" + H(key) + "</_0x6098A50E>", "      <_0x063FA3F2 type=\"_0xBE8D71A3\">", "        <kEY>" + H(key) + "</kEY>", "        <_0xC9B8217D n=\"2\">" };
        foreach (string t in new[] { "0x73186832", "0x1E32A1BB" }) o.AddRange(new[] { "          <Item type=\"_0x102B3CF2\">", "            <type>" + t + "</type>", "            <_0x33429E55 n=\"1\">", "              <Item>" + H(text) + "</Item>", "            </_0x33429E55>", "          </Item>" });
        o.AddRange(new[] { "        </_0xC9B8217D>", "        <_0xA26A72DD n=\"0\" />", "      </_0x063FA3F2>", "    </Item>" }); return o.ToArray();
    }
    void Clothes(uint key, uint stock, string id, uint oldTitle, string title, uint oldColour, string colour)
    {
        var e = Entry(Items, stock); string was = e.Find(l => l.Contains("<_0xA56A5DFC")); Need(was != null, "long number of " + H(stock)); was = was.Split('>')[1].Split('<')[0];
        Insert(Section(Items), key, Swap(Swap(e, H(stock), H(key), 3), was, id, 1));
        Insert(Section(Texts), key, Swap(Swap(Swap(Entry(Texts, stock), H(stock), H(key), 2), H(oldTitle), H(Jo(title)), 2), H(oldColour), H(Jo(colour)), 1));
    }

    // ---- prices: whole dollars
    const string Offers = "  <_0x77378909", Costs = "  <_0x11F28028", Work = "  <_0x6778ED8B", Mods = "  <_0xE9FD34CE", Wear = "  <_0x83866ADB";
    void SparePrices()
    {
        foreach (Part p in Parts)
        {
            if (p.Dollars == 25) continue; int[] r = Row(Section(Costs), p.Spare); int b = Next("<kEY>0xC96FEC6B<", r[0], r[1]), m = Next("<_0x9EA8B8F4>25<", b, r[1]); Need(L[m - 1].Contains("0x7C407083"), "price of " + H(p.Spare)); L[m] = Value(L[m], p.Dollars.ToString());
        }
    }
    void BikePrices()   // the Esskey's: registering, value, workshop
    {
        foreach (var s in new[] { new KeyValuePair<string, int>(Offers, 3), new KeyValuePair<string, int>(Costs, 2), new KeyValuePair<string, int>(Work, 2), new KeyValuePair<string, int>(Mods, 2) }) Insert(Section(s.Key), Bike, Swap(Entry(s.Key, Esskey), H(Esskey), H(Bike), s.Value));
    }
    void ClothesPrice(uint key, uint stock, int old, int dollars)
    {
        Insert(Section(Offers), key, Swap(Entry(Offers, stock), H(stock), H(key), 3));
        Insert(Section(Costs), key, Swap(Swap(Entry(Costs, stock), H(stock), H(key), 2), "<_0x9EA8B8F4>" + old + "<", "<_0x9EA8B8F4>" + dollars + "<", 1));
        Insert(Section(Wear), key, Swap(Entry(Wear, stock), H(stock), H(key), 2));
    }

    // ---- unlocks
    void Award(uint key, uint stock)
    {
        int a = Only(H(stock)), p = a; while (p > 0 && !Regex.IsMatch(L[p], "^\\s*<_0xD7010B19 n=\"\\d+\">$")) p--;
        int[] s = { p, L.IndexOf(Indent(L[p]) + "</_0xD7010B19>", p) }; int[] r = Row(s, stock); Insert(s, key, Swap(L.GetRange(r[0], r[1] - r[0]), H(stock), H(key), 1));
    }
    void Unlock(uint key) { Insert(Section("    <_0xD7010B19"), key, new[] { "      <Item>" + H(key) + "</Item>" }); }

    // ---- shop pages
    const string Sec = "0xF797A3D8", Flat = "0x5AB69BD4", Group = "0xB9FDE434"; const uint BodyWork = 0xBB56EFE1;
    static uint SpareKey { get { return Page("spare"); } }
    static List<string> Node(uint key, string type, List<List<string>> kids, bool none, int ind)
    {
        string s = new string(' ', ind); var o = new List<string> { s + "<Item type=\"_0x89140876\">", s + "  <kEY>" + H(key) + "</kEY>", s + "  <_0xA302AB2E>" + type + "</_0xA302AB2E>", s + "  <flags hex=\"1\">00000000</flags>", s + "  <_0x058CD25B>0x00000000</_0x058CD25B>", s + "  <_0x2E67F00D>false</_0x2E67F00D>" };
        if (kids.Count > 0) { o.Add(s + "  <_0x60744126 n=\"" + kids.Count + "\">"); foreach (var k in kids) o.AddRange(k); o.Add(s + "  </_0x60744126>"); } else o.Add(s + "  <_0x60744126 n=\"0\" />");
        if (none) o.AddRange(new[] { s + "  <_0x4DF9D633 n=\"1\">", s + "    <Item type=\"_0x2A3854F6\">", s + "      <kEY>0x8B16FF0D</kEY>", s + "      <_0xF0DCC7BD>0xD3B360C4</_0xF0DCC7BD>", s + "      <flags hex=\"1\">00000000</flags>", s + "      <_0xFDBA6032>0x00000000</_0xFDBA6032>", s + "      <_0xFB0901FF>0x00000000</_0xFB0901FF>", s + "      <_0xCD965BAB>0x00000000</_0xCD965BAB>", s + "    </Item>", s + "  </_0x4DF9D633>" }); else o.Add(s + "  <_0x4DF9D633 n=\"0\" />");
        o.Add(s + "</Item>"); return o;
    }
    static List<List<string>> Kids(params List<string>[] k) { return new List<List<string>>(k); }
    static List<string> SectionNode(Part p, int ind) { return Node(p.Section, Sec, Kids(), false, ind); }
    static List<string> RemovePage(Part p, int ind) { return Node(Page("remove_" + p.Name), Flat, Kids(SectionNode(p, ind + 4)), true, ind); }
    static List<Part> On(string page) { return new List<Part>(Array.FindAll(Parts, p => page == null ? p.Page != null : p.Page == page)); }
    void Grow(uint key, List<List<string>> more, int after, int less)
    {
        int a = L.FindIndex(after, l => l.Trim() == "<kEY>" + H(key) + "</kEY>"); Need(a > 0, "page " + H(key)); string ind = Indent(L[a]); int i = Next("_0x60744126", a, a + 8); var m = Regex.Match(L[i], "n=\"(\\d+)\""); int n = int.Parse(m.Groups[1].Value); Need(n > 0, "page " + H(key));
        int z = L.IndexOf(ind + "</_0x60744126>", i); L[i] = L[i].Replace("\"" + n + "\"", "\"" + (n + more.Count - less) + "\""); var all = new List<string>(); foreach (var k in more) all.AddRange(k); L.InsertRange(z, all);
    }
    void BikePages()
    {
        int tree = Only("<_0x38E4FA9C>0x676BDEEC<"), body = L.FindIndex(tree, l => l.Trim() == "<kEY>" + H(BodyWork) + "</kEY>"); Need(body > 0, "the motorbike pages"); int ind = Indent(L[body]).Length; var all = On(null);
        Grow(BodyWork, Kids(Node(Page("brackets"), Flat, Kids(SectionNode(On("brackets")[0], ind + 6)), false, ind + 2), Node(Page("bags"), Flat, Kids(SectionNode(On("bags")[0], ind + 6)), false, ind + 2),
            Node(Page("remove"), Group, Kids(RemovePage(all[0], ind + 6), Node(SpareKey, Flat, Kids(SectionNode(all[1], ind + 10)), false, ind + 6)), false, ind + 2)), tree, 0);
    }
    void BikePages2()
    {
        foreach (string p in new[] { "brackets", "bags" }) { int ind = Indent(L[Only("<kEY>" + H(Page(p)) + "<")]).Length; var k = new List<List<string>>(); foreach (Part x in On(p).GetRange(1, On(p).Count - 1)) k.Add(SectionNode(x, ind + 2)); Grow(Page(p), k, 0, 0); }
        int d = Only("<kEY>" + H(Page("remove")) + "<"), i = Only(H(SpareKey)) - 1; L[i] = L[i].Replace("<Item ", "<Item delete=\"1\" "); var r = new List<List<string>>(); foreach (Part x in On(null).GetRange(1, 6)) r.Add(RemovePage(x, Indent(L[d]).Length + 2)); Grow(Page("remove"), r, 0, 1);
    }
    void ClothesPage(uint after, uint stock, uint[] keys)
    {
        int n = 0;      // in the shop and in the wardrobe
        for (int i = L.Count - 1; i > 0; i--)
        {
            if (L[i].Trim() != "<kEY>" + H(after) + "</kEY>") continue;
            int a = i - 1; string ind = Indent(L[a]); int z = L.IndexOf(ind + "</Item>", a) + 1, b = a; while (!L[b].StartsWith(ind.Substring(2) + "<_0x4DF9D633 n=")) b--;
            var m = Regex.Match(L[b], "n=\"(\\d+)\""); var e = L.GetRange(a, z - a); L[b] = L[b].Replace(m.Value, "n=\"" + (int.Parse(m.Groups[1].Value) + keys.Length) + "\""); var add = new List<string>();
            foreach (uint k in keys) foreach (string l in e) add.Add(l.Replace(H(after), H(k))); L.InsertRange(z, add); n++;
        }
        Need(n == 2, "the clothes page (found " + n + ")");
        foreach (string tag in new[] { "_0xE85AA04F", "_0x1C51E604" }) foreach (uint k in keys)     // which item is on which page
        {
            int[] s = Section("  <" + tag); int q = Next("          <_0xD3B360C4>" + H(stock) + "</_0xD3B360C4>", s[0], s[1]), p = q; while (!Regex.IsMatch(L[p], "^      <_0xA8A86A60 n=\"\\d+\">$")) p--;
            int[] t = { p, L.IndexOf("      </_0xA8A86A60>", p) }; int[] r = Row(t, stock); Insert(t, k, Swap(L.GetRange(r[0], r[1] - r[0]), H(stock), H(k), 1));
        }
    }

    // ---- tools
    struct Item { public uint Key; public int[] At; }
    public static uint Jo(string s) { uint h = 0; foreach (char c in s.ToLowerInvariant()) { h += c; h += h << 10; h ^= h >> 6; } h += h << 3; h ^= h >> 11; h += h << 15; return h; }
    static string H(uint v) { return "0x" + v.ToString("X8"); }
    static void Need(bool ok, string what) { if (!ok) throw new InvalidDataException("not as expected: " + what); }
    static string Indent(string l) { return l.Substring(0, l.Length - l.TrimStart(' ').Length); }
    static string Value(string line, string v) { int a = line.IndexOf('>') + 1, b = line.IndexOf('<', a); return line.Substring(0, a) + v + line.Substring(b); }
    static void Set(List<string> e, string tag, string v) { int i = e.FindIndex(l => l.TrimStart(' ').StartsWith("<" + tag + ">")); Need(i >= 0, tag); e[i] = Value(e[i], v); }
    int Next(string text, int from, int to) { for (int i = from; i < to && i < L.Count; i++) if (L[i].Contains(text)) return i; Need(false, text); return -1; }
    int Only(string text) { int i = L.FindIndex(l => l.Contains(text)); Need(i >= 0 && L.FindIndex(i + 1, l => l.Contains(text)) < 0, text); return i; }
    int[] Section(string start)
    {
        var rx = new Regex("^" + Regex.Escape(start) + " n=\"\\d+\">$"); int a = L.FindIndex(l => l.StartsWith(start) && rx.IsMatch(l)); Need(a >= 0 && L.FindIndex(a + 1, l => l.StartsWith(start) && rx.IsMatch(l)) < 0, "list " + start.Trim());
        return new[] { a, L.IndexOf(Indent(start) + "</" + start.Trim().Substring(1) + ">", a) };
    }
    /// the entries of a list: key, first line, line after the last
    List<Item> Rows(int[] s)
    {
        string ind = Indent(L[s[0] + 1]); var o = new List<Item>(); int i = s[0] + 1;
        while (i < s[1])
        {
            int j = L[i].Contains("/>") || L[i].Contains("</Item>") ? i : L.IndexOf(ind + "</Item>", i); string t = L[i] + (i + 1 < L.Count ? " " + L[i + 1] : ""); int q = t.IndexOf(">0x"); Need(q >= 0 && t[q + 11] == '<', "entry without a key, line " + i);
            o.Add(new Item { Key = Convert.ToUInt32(t.Substring(q + 3, 8), 16), At = new[] { i, j + 1 } }); i = j + 1;
        }
        return o;
    }
    int[] Row(int[] s, uint key) { var r = Rows(s).FindAll(x => x.Key == key); Need(r.Count == 1, "entry " + H(key)); return r[0].At; }
    List<string> Entry(string start, uint key) { int[] r = Row(Section(start), key); return L.GetRange(r[0], r[1] - r[0]); }
    /// a new entry at its place in a sorted list
    void Insert(int[] s, uint key, IList<string> lines)
    {
        var r = Rows(s); for (int i = 1; i < r.Count; i++) Need(r[i - 1].Key < r[i].Key, "order of " + L[s[0]].Trim()); Need(!r.Exists(x => x.Key == key), H(key) + " is already there"); Need(L[s[0]].Contains("n=\"" + r.Count + "\""), "count of " + L[s[0]].Trim());
        int n = r.FindIndex(x => x.Key > key), at = n < 0 ? s[1] : r[n].At[0]; var add = new List<string>(lines); int f = add[0].IndexOf("<Item"); add[0] = add[0].Substring(0, f) + "<Item new=\"1\"" + add[0].Substring(f + 5);
        L[s[0]] = L[s[0]].Replace("n=\"" + r.Count + "\"", "n=\"" + (r.Count + 1) + "\""); L.InsertRange(at, add);
    }
    static List<string> Swap(List<string> e, string old, string now, int times)
    {
        string t = string.Join("\n", e); int n = 0; for (int i = t.IndexOf(old); i >= 0; i = t.IndexOf(old, i + old.Length)) n++; Need(n == times, old + " " + n + " times, not " + times); return new List<string>(t.Replace(old, now).Split('\n'));
    }
    int[] Inner(string start, uint key, string tag)
    {
        int[] r = Row(Section(start), key); int p = -1; for (int i = r[0]; i < r[1]; i++) if (Regex.IsMatch(L[i], "^\\s*<" + tag + " n=\"\\d+\">$")) { Need(p < 0, tag); p = i; } Need(p > 0, tag + " in " + H(key)); return new[] { p, L.IndexOf(Indent(L[p]) + "</" + tag + ">", p) };
    }
}
